import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:encrypt/encrypt.dart' as enc;
import 'package:jsf/jsf.dart';
import 'package:uuid/uuid.dart';

import 'shortplay_js_shim.dart';

/// 短剧 JS 运行时异常（仅携带脱敏后的错误分类，不泄露签名/密钥/完整 URL）。
class ShortplayJsException implements Exception {
  const ShortplayJsException(this.code, [this.message]);

  final String code;
  final String? message;

  @override
  String toString() => message == null
      ? 'ShortplayJsException($code)'
      : 'ShortplayJsException($code: $message)';
}

/// 同步宿主 HTTP 桥回调签名（供单测或独立 Isolate 同步调用 JS 双入口使用）。
typedef ShortplaySyncHttpTransport =
    String Function(Map<String, dynamic> request);

/// 基于 `third_party/jsf`（QuickJS 1.1.0）的短剧双入口（分集列表 + 播放取流）JS 宿主运行时。
///
/// 采用「同步纯 JS 协议构建/解析 + Dart 宿主持有 HTTP/Crypto/Zlib/Random」架构：
/// - 宿主注册同步原语（MD5/SHA256/SHA512、AES-CBC、gzip/gunzip、安全随机、UUID）；
/// - 桥接层内置 64 位大整数转字符串保护（[preserveLargeJsonIntegers]），防止 JS `Number` 截断 19 位 ID；
/// - 内置内存上限、栈上限与单次同步执行超时保护；
/// - 非并发安全，由上层解析器通过租约引用计数安全调度并负责 [dispose]。
class ShortplayJsRuntime {
  ShortplayJsRuntime({
    Uint8List Function(int length)? randomBytesProvider,
    ShortplaySyncHttpTransport? syncHttpTransport,
    int memoryLimitBytes = 32 * 1024 * 1024,
    int maxStackSizeBytes = 512 * 1024,
    Duration evalTimeout = const Duration(seconds: 3),
  }) : _randomBytesProvider = randomBytesProvider,
       _syncHttpTransport = syncHttpTransport,
       _evalTimeout = evalTimeout {
    // 注意：third_party/jsf 的 options.timeout 设置的是自构造起的单次绝对墙钟截止时间；
    // 因此构造时不传静态 timeout，改为在每次 evalRaw 前后按单次同步求值刷新/清理 deadline。
    _runtime = JsRuntime(
      options: JsRuntimeOptions(
        memoryLimitBytes: memoryLimitBytes,
        maxStackSizeBytes: maxStackSizeBytes,
      ),
    );
    _registerHostFunctions();
    evalRaw(shortplayJsRuntimeShim, filename: 'shortplay_js_shim.js');
  }

  static final BigInt _maxSafeJsInteger = BigInt.parse('9007199254740991');

  late final JsRuntime _runtime;
  final Uint8List Function(int length)? _randomBytesProvider;
  ShortplaySyncHttpTransport? _syncHttpTransport;
  final Duration _evalTimeout;
  final Random _secureRandom = Random.secure();
  final Uuid _uuid = const Uuid();
  bool _disposed = false;
  bool _bundleLoaded = false;

  bool get isDisposed => _disposed;
  bool get isBundleLoaded => _bundleLoaded;

  /// 更新或清除可选的同步 HTTP 传输桥回调。
  void setSyncHttpTransport(ShortplaySyncHttpTransport? transport) {
    _syncHttpTransport = transport;
  }

  /// 在 JSON 解码或传入 JS `JSON.parse` 之前，将超出 IEEE-754 53 位安全整数范围
  /// （`> 9007199254740991`，如 19 位 `seriesId`/`item_id`/`video_id`）的未加引号整数字面量
  /// 安全转换为 JSON 字符串，同时完整跳过字符串字面量内部字符。
  static String preserveLargeJsonIntegers(String raw, {Set<String>? fields}) {
    if (raw.isEmpty) return '';
    final hasFieldFilter = fields != null && fields.isNotEmpty;
    final len = raw.length;
    StringBuffer? out;
    var cursor = 0;
    var i = 0;
    String? pendingKey;

    while (i < len) {
      final ch = raw.codeUnitAt(i);

      // 1. 完整跳过 JSON 字符串字面量
      if (ch == 0x22 /* " */ ) {
        final strStart = i;
        i++;
        while (i < len) {
          final c = raw.codeUnitAt(i);
          if (c == 0x5c /* \ */ ) {
            i += 2;
            continue;
          }
          if (c == 0x22 /* " */ ) {
            i++;
            break;
          }
          i++;
        }
        final strEnd = i;
        var j = strEnd;
        while (j < len) {
          final ws = raw.codeUnitAt(j);
          if (ws == 0x20 || ws == 0x09 || ws == 0x0a || ws == 0x0d) {
            j++;
          } else {
            break;
          }
        }
        if (j < len && raw.codeUnitAt(j) == 0x3a /* : */ ) {
          if (hasFieldFilter) {
            pendingKey = _unescapeJsonString(raw.substring(strStart, strEnd));
          }
        } else {
          pendingKey = null;
        }
        continue;
      }

      // 2. 结构分隔符重置键上下文
      if (ch == 0x2c /* , */ ||
          ch == 0x7d /* } */ ||
          ch == 0x5d /* ] */ ||
          ch == 0x7b /* { */ ||
          ch == 0x5b /* [ */ ) {
        pendingKey = null;
        i++;
        continue;
      }

      // 3. 识别数字字面量（仅包裹纯十进制大整数，不动浮点数与科学计数法）
      if (ch == 0x2d /* - */ || (ch >= 0x30 && ch <= 0x39)) {
        final numStart = i;
        if (ch == 0x2d) i++;
        final digitStart = i;
        while (i < len) {
          final d = raw.codeUnitAt(i);
          if (d >= 0x30 && d <= 0x39) {
            i++;
          } else {
            break;
          }
        }
        var isFloat = false;
        if (i < len) {
          final next = raw.codeUnitAt(i);
          if (next == 0x2e /* . */ ||
              next == 0x65 /* e */ ||
              next == 0x45 /* E */ ) {
            isFloat = true;
            i++;
            while (i < len) {
              final fc = raw.codeUnitAt(i);
              if ((fc >= 0x30 && fc <= 0x39) ||
                  fc == 0x2b /* + */ ||
                  fc == 0x2d /* - */ ||
                  fc == 0x2e /* . */ ||
                  fc == 0x65 /* e */ ||
                  fc == 0x45 /* E */ ) {
                i++;
              } else {
                break;
              }
            }
          }
        }

        final digitCount = i - digitStart;
        if (!isFloat && digitCount >= 16) {
          final token = raw.substring(numStart, i);
          final keyAllowed =
              !hasFieldFilter ||
              (pendingKey != null && fields.contains(pendingKey));
          if (keyAllowed && _isUnsafeJsInteger(token)) {
            out ??= StringBuffer();
            out
              ..write(raw.substring(cursor, numStart))
              ..write('"')
              ..write(token)
              ..write('"');
            cursor = i;
          }
        }
        pendingKey = null;
        continue;
      }

      i++;
    }

    if (out == null) return raw;
    out.write(raw.substring(cursor));
    return out.toString();
  }

  static bool _isUnsafeJsInteger(String token) {
    final digits = token.startsWith('-') ? token.substring(1) : token;
    if (digits.length < 16) return false;
    if (digits.length > 16) return true;
    final parsed = BigInt.tryParse(digits);
    return parsed == null || parsed > _maxSafeJsInteger;
  }

  static String _unescapeJsonString(String rawQuoted) {
    try {
      final decoded = jsonDecode(rawQuoted);
      if (decoded is String) return decoded;
    } catch (_) {}
    return rawQuoted.length >= 2
        ? rawQuoted.substring(1, rawQuoted.length - 1)
        : rawQuoted;
  }

  void _ensureAlive() {
    if (_disposed) {
      throw const ShortplayJsException('runtime_disposed', 'JS 运行时已释放');
    }
  }

  void _registerHostFunctions() {
    _runtime.registerFunction('__zhHostHash', (List<Object?> args) {
      final alg = (args[0] as String).toLowerCase();
      final bytes = _hexToBytes(args[1] as String);
      final digest = switch (alg) {
        'md5' => crypto.md5.convert(bytes).bytes,
        'sha256' => crypto.sha256.convert(bytes).bytes,
        'sha512' => crypto.sha512.convert(bytes).bytes,
        _ => throw UnsupportedError('Unsupported hash algorithm: $alg'),
      };
      return _bytesToHex(digest);
    });

    _runtime.registerFunction('__zhHostAesEncrypt', (List<Object?> args) {
      final key = _hexToBytes(args[1] as String);
      final iv = _hexToBytes(args[2] as String);
      final data = _hexToBytes(args[3] as String);
      final autoPadding = args.length > 4 ? (args[4] as bool? ?? true) : true;
      final encrypter = enc.Encrypter(
        enc.AES(
          enc.Key(key),
          mode: enc.AESMode.cbc,
          padding: autoPadding ? 'PKCS7' : null,
        ),
      );
      return _bytesToHex(encrypter.encryptBytes(data, iv: enc.IV(iv)).bytes);
    });

    _runtime.registerFunction('__zhHostAesDecrypt', (List<Object?> args) {
      final key = _hexToBytes(args[1] as String);
      final iv = _hexToBytes(args[2] as String);
      final data = _hexToBytes(args[3] as String);
      final autoPadding = args.length > 4 ? (args[4] as bool? ?? true) : true;
      final encrypter = enc.Encrypter(
        enc.AES(
          enc.Key(key),
          mode: enc.AESMode.cbc,
          padding: autoPadding ? 'PKCS7' : null,
        ),
      );
      return _bytesToHex(
        encrypter.decryptBytes(enc.Encrypted(data), iv: enc.IV(iv)),
      );
    });

    _runtime.registerFunction('__zhHostGzip', (List<Object?> args) {
      final bytes = _hexToBytes(args[0] as String);
      return _bytesToHex(gzip.encode(bytes));
    });

    _runtime.registerFunction('__zhHostGunzip', (List<Object?> args) {
      final bytes = _hexToBytes(args[0] as String);
      return _bytesToHex(gzip.decode(bytes));
    });

    _runtime.registerFunction('__zhHostRandomBytes', (List<Object?> args) {
      final n = (args[0] as num).toInt();
      if (n < 0 || n > 65536) {
        throw RangeError.range(n, 0, 65536, 'n');
      }
      final bytes = _randomBytesProvider != null
          ? _randomBytesProvider(n)
          : Uint8List.fromList(
              List<int>.generate(n, (_) => _secureRandom.nextInt(256)),
            );
      return _bytesToHex(bytes);
    });

    _runtime.registerFunction('__zhHostRandomUuid', (List<Object?> _) {
      return _uuid.v4();
    });

    _runtime.registerFunction('__zhHostHttpRequest', (List<Object?> args) {
      final handler = _syncHttpTransport;
      if (handler == null) {
        throw StateError('Sync HTTP transport is not configured');
      }
      final rawReq = args.isNotEmpty ? args[0] : null;
      final reqMap = rawReq is String
          ? Map<String, dynamic>.from(
              jsonDecode(preserveLargeJsonIntegers(rawReq)) as Map,
            )
          : rawReq is Map
          ? Map<String, dynamic>.from(rawReq)
          : const <String, dynamic>{};
      return preserveLargeJsonIntegers(handler(reqMap));
    });
  }

  /// 加载单文件双入口/单入口 Bundle（由 `build_bundle.dart` 生成）。
  void loadBundle(String bundleSource, {String filename = 'shortplay_bundle'}) {
    evalRaw(bundleSource, filename: filename);
    _bundleLoaded = true;
  }

  /// 当前已加载 Bundle 声明的合同版本号（旧版单入口包返回 `1`，双入口包返回 `2`）。
  int get bundleContractVersion {
    _ensureBundleLoaded();
    final raw = evalString(
      'String((globalThis.__shortplayBundle && globalThis.__shortplayBundle.contractVersion) || 1)',
      filename: 'bundleContractVersion',
    );
    return int.tryParse(raw.trim()) ?? 1;
  }

  /// 当前已加载 Bundle 是否支持 `fetchEpisodeList` 分集列表双入口能力。
  bool get supportsEpisodeList {
    _ensureBundleLoaded();
    final flag = evalString(
      'String(Boolean(globalThis.__shortplayBundle && '
      'globalThis.__shortplayBundle.resolver && '
      'typeof globalThis.__shortplayBundle.resolver.buildEpisodeListRoutes === "function" && '
      'typeof globalThis.__shortplayBundle.resolver.parseEpisodeListResponse === "function"))',
      filename: 'supportsEpisodeList',
    );
    return flag == 'true';
  }

  /// 注册单个 CommonJS 模块源码（供测试或按模块加载使用）。
  void registerModuleSource(
    String moduleId,
    String source, {
    String? filename,
  }) {
    final wrapped =
        '__registerModule(${jsonEncode(moduleId)}, function(require, module, exports) {\n$source\n});';
    evalRaw(wrapped, filename: filename ?? moduleId);
  }

  /// 执行一段 JS 并返回字符串结果。
  String evalString(String code, {String filename = '<eval>'}) {
    final res = evalRaw(code, filename: filename);
    if (res == null) return '';
    if (res is String) return res;
    if (res is num || res is bool) return res.toString();
    return jsonEncode(res);
  }

  /// 执行一段 JS 并返回原始 Dart 值（按单次求值刷新同步超时预算，支持长生命周期复用）。
  Object? evalRaw(String code, {String filename = '<eval>'}) {
    _ensureAlive();
    _runtime.setTimeout(_evalTimeout);
    try {
      return _runtime.eval(code, filename: filename);
    } on JsException catch (e) {
      throw ShortplayJsException('js_eval_failed', _sanitizeError(e.message));
    } catch (e) {
      throw ShortplayJsException('js_eval_error', e.runtimeType.toString());
    } finally {
      if (!_disposed) {
        _runtime.clearTimeout();
      }
    }
  }

  /// 构建匿名设备注册请求描述（URL / headers / bodyHex / cdid）。
  Map<String, dynamic> buildRegisterRequest() {
    _ensureBundleLoaded();
    final jsonText = evalString(
      'JSON.stringify(globalThis.__shortplayBundle.resolver.buildRegisterRequest())',
      filename: 'buildRegisterRequest',
    );
    return _decodeJsonMap(jsonText);
  }

  /// 解析匿名设备注册响应（自动做 64 位整数防截断保护）。
  Map<String, dynamic> parseRegisterResponse(String bodyText, String cdid) {
    _ensureBundleLoaded();
    final safeBody = preserveLargeJsonIntegers(bodyText);
    final jsonText = evalString(
      'JSON.stringify(globalThis.__shortplayBundle.resolver.parseRegisterResponse('
      '${jsonEncode(safeBody)}, ${jsonEncode(cdid)}))',
      filename: 'parseRegisterResponse',
    );
    return _decodeJsonMap(jsonText);
  }

  /// 构建多路由分集列表签名请求列表（双入口之入口 1）。
  List<Map<String, dynamic>> buildEpisodeListRoutes(
    Map<String, dynamic> identity,
    String seriesId,
  ) {
    _ensureEpisodeListSupported();
    final jsonText = evalString(
      'JSON.stringify(globalThis.__shortplayBundle.resolver.buildEpisodeListRoutes('
      '${jsonEncode(identity)}, ${jsonEncode(seriesId)}))',
      filename: 'buildEpisodeListRoutes',
    );
    final decoded = jsonDecode(preserveLargeJsonIntegers(jsonText)) as List;
    return decoded
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList(growable: false);
  }

  /// 解析分集列表响应（返回 `ok` / `empty` / `error`，双重 64 位整数防截断保护）。
  Map<String, dynamic> parseEpisodeListResponse(
    String bodyText,
    String seriesId,
  ) {
    _ensureEpisodeListSupported();
    final safeBody = preserveLargeJsonIntegers(bodyText);
    final jsonText = evalString(
      'JSON.stringify(globalThis.__shortplayBundle.resolver.parseEpisodeListResponse('
      '${jsonEncode(safeBody)}, ${jsonEncode(seriesId)}))',
      filename: 'parseEpisodeListResponse',
    );
    return _decodeJsonMap(jsonText);
  }

  /// 构建多路由播放取流请求列表（含 36 字段 Medusa v5 与 551 兜底，双入口之入口 2）。
  List<Map<String, dynamic>> buildPlaybackRoutes(
    Map<String, dynamic> identity,
    String vid, {
    String contentType = '1004',
  }) {
    _ensureBundleLoaded();
    final jsonText = evalString(
      'JSON.stringify(globalThis.__shortplayBundle.resolver.buildPlaybackRoutes('
      '${jsonEncode(identity)}, ${jsonEncode(vid)}, ${jsonEncode(contentType)}))',
      filename: 'buildPlaybackRoutes',
    );
    final decoded = jsonDecode(preserveLargeJsonIntegers(jsonText)) as List;
    return decoded
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList(growable: false);
  }

  /// 解析主接口播放响应（返回 `ok` / `need_fallback` / `empty` / `error`）。
  Map<String, dynamic> parsePlaybackResponse(
    String bodyText,
    String vid, {
    String contentType = '1004',
    String? definition,
  }) {
    _ensureBundleLoaded();
    final safeBody = preserveLargeJsonIntegers(bodyText);
    final jsonText = evalString(
      'JSON.stringify(globalThis.__shortplayBundle.resolver.parsePlaybackResponse('
      '${jsonEncode(safeBody)}, ${jsonEncode(vid)}, ${jsonEncode(contentType)}, '
      '${jsonEncode(definition ?? '')}))',
      filename: 'parsePlaybackResponse',
    );
    return _decodeJsonMap(jsonText);
  }

  /// 解析 `fallback_api` 响应。
  Map<String, dynamic> parseFallbackResponse(
    String bodyText, {
    String? definition,
  }) {
    _ensureBundleLoaded();
    final safeBody = preserveLargeJsonIntegers(bodyText);
    final jsonText = evalString(
      'JSON.stringify(globalThis.__shortplayBundle.resolver.parseFallbackResponse('
      '${jsonEncode(safeBody)}, ${jsonEncode(definition ?? '')}))',
      filename: 'parseFallbackResponse',
    );
    return _decodeJsonMap(jsonText);
  }

  /// 直接调用 JS 顶层双入口 `fetchEpisodeList(seriesId)`（需先配置 [setSyncHttpTransport]）。
  Map<String, dynamic> invokeFetchEpisodeList(String seriesId) {
    _ensureEpisodeListSupported();
    final jsonText = evalString(
      'JSON.stringify(globalThis.__shortplayBundle.fetchEpisodeList('
      '${jsonEncode(seriesId)}, function(req) { return globalThis.__zhHostHttpRequest(JSON.stringify(req)); }))',
      filename: 'invokeFetchEpisodeList',
    );
    return _decodeJsonMap(jsonText);
  }

  /// 直接调用 JS 顶层双入口 `resolve(vid, definition)`（需先配置 [setSyncHttpTransport]）。
  Map<String, dynamic> invokeResolve(String vid, {String? definition}) {
    _ensureBundleLoaded();
    final jsonText = evalString(
      'JSON.stringify(globalThis.__shortplayBundle.resolve('
      '${jsonEncode(vid)}, ${jsonEncode(definition ?? '')}, '
      'function(req) { return globalThis.__zhHostHttpRequest(JSON.stringify(req)); }))',
      filename: 'invokeResolve',
    );
    return _decodeJsonMap(jsonText);
  }

  static Map<String, dynamic> _decodeJsonMap(String jsonText) {
    final safe = preserveLargeJsonIntegers(jsonText);
    return Map<String, dynamic>.from(jsonDecode(safe) as Map);
  }

  void _ensureBundleLoaded() {
    _ensureAlive();
    if (!_bundleLoaded) {
      throw const ShortplayJsException('bundle_not_loaded', '尚未加载短剧 JS 包');
    }
  }

  void _ensureEpisodeListSupported() {
    _ensureBundleLoaded();
    if (!supportsEpisodeList) {
      throw const ShortplayJsException(
        'capability_missing',
        '当前 JS 包未导出 fetchEpisodeList 入口',
      );
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _syncHttpTransport = null;
    _runtime.dispose();
  }

  /// 对错误文案做脱敏，避免泄露潜在的长 token/签名/URL。
  static String _sanitizeError(String raw) {
    final lines = raw
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .take(2)
        .join(' | ');
    final redacted = lines.replaceAll(
      RegExp(r'https?://[^\s]+'),
      '<redacted-url>',
    );
    if (redacted.length > 200) {
      return '${redacted.substring(0, 200)}...';
    }
    return redacted;
  }

  static Uint8List _hexToBytes(String hex) {
    final clean = hex.trim();
    final out = Uint8List(clean.length ~/ 2);
    for (var i = 0; i < out.length; i++) {
      out[i] = int.parse(clean.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return out;
  }

  static String _bytesToHex(List<int> bytes) {
    final sb = StringBuffer();
    for (final b in bytes) {
      sb.write((b & 0xff).toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }
}
