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

/// 基于 `third_party/jsf`（QuickJS 1.1.0）的短剧播放取流 JS 宿主运行时。
///
/// 采用「同步纯 JS 协议构建/解析 + Dart 宿主持有 HTTP/Crypto/Zlib/Random」架构：
/// - 宿主注册同步原语（MD5/SHA256/SHA512、AES-CBC、gzip/gunzip、安全随机、UUID）；
/// - 内置内存上限、栈上限与单次同步执行超时保护；
/// - 非并发安全，由上层解析器按请求/实例串行调度并负责 [dispose]。
class ShortplayJsRuntime {
  ShortplayJsRuntime({
    Uint8List Function(int length)? randomBytesProvider,
    int memoryLimitBytes = 32 * 1024 * 1024,
    int maxStackSizeBytes = 512 * 1024,
    Duration evalTimeout = const Duration(seconds: 3),
  }) : _randomBytesProvider = randomBytesProvider {
    _runtime = JsRuntime(
      options: JsRuntimeOptions(
        memoryLimitBytes: memoryLimitBytes,
        maxStackSizeBytes: maxStackSizeBytes,
        timeout: evalTimeout,
      ),
    );
    _registerHostFunctions();
    evalRaw(shortplayJsRuntimeShim, filename: 'shortplay_js_shim.js');
  }

  late final JsRuntime _runtime;
  final Uint8List Function(int length)? _randomBytesProvider;
  final Random _secureRandom = Random.secure();
  final Uuid _uuid = const Uuid();
  bool _disposed = false;
  bool _bundleLoaded = false;

  bool get isDisposed => _disposed;
  bool get isBundleLoaded => _bundleLoaded;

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
  }

  /// 加载单文件播放取流 Bundle（由 `build_bundle.dart` 生成）。
  void loadBundle(String bundleSource, {String filename = 'shortplay_bundle'}) {
    evalRaw(bundleSource, filename: filename);
    _bundleLoaded = true;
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

  /// 执行一段 JS 并返回原始 Dart 值。
  Object? evalRaw(String code, {String filename = '<eval>'}) {
    _ensureAlive();
    try {
      return _runtime.eval(code, filename: filename);
    } on JsException catch (e) {
      throw ShortplayJsException('js_eval_failed', _sanitizeError(e.message));
    } catch (e) {
      throw ShortplayJsException('js_eval_error', e.runtimeType.toString());
    }
  }

  /// 构建匿名设备注册请求描述（URL / headers / bodyHex / cdid）。
  Map<String, dynamic> buildRegisterRequest() {
    _ensureBundleLoaded();
    final jsonText = evalString(
      'JSON.stringify(globalThis.__shortplayBundle.resolver.buildRegisterRequest())',
      filename: 'buildRegisterRequest',
    );
    return Map<String, dynamic>.from(jsonDecode(jsonText) as Map);
  }

  /// 解析匿名设备注册响应。
  Map<String, dynamic> parseRegisterResponse(String bodyText, String cdid) {
    _ensureBundleLoaded();
    final jsonText = evalString(
      'JSON.stringify(globalThis.__shortplayBundle.resolver.parseRegisterResponse('
      '${jsonEncode(bodyText)}, ${jsonEncode(cdid)}))',
      filename: 'parseRegisterResponse',
    );
    return Map<String, dynamic>.from(jsonDecode(jsonText) as Map);
  }

  /// 构建多路由播放取流请求列表（含 36 字段 Medusa v5 与 551 兜底）。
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
    return (jsonDecode(jsonText) as List)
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
    final jsonText = evalString(
      'JSON.stringify(globalThis.__shortplayBundle.resolver.parsePlaybackResponse('
      '${jsonEncode(bodyText)}, ${jsonEncode(vid)}, ${jsonEncode(contentType)}, '
      '${jsonEncode(definition ?? '')}))',
      filename: 'parsePlaybackResponse',
    );
    return Map<String, dynamic>.from(jsonDecode(jsonText) as Map);
  }

  /// 解析 `fallback_api` 响应。
  Map<String, dynamic> parseFallbackResponse(
    String bodyText, {
    String? definition,
  }) {
    _ensureBundleLoaded();
    final jsonText = evalString(
      'JSON.stringify(globalThis.__shortplayBundle.resolver.parseFallbackResponse('
      '${jsonEncode(bodyText)}, ${jsonEncode(definition ?? '')}))',
      filename: 'parseFallbackResponse',
    );
    return Map<String, dynamic>.from(jsonDecode(jsonText) as Map);
  }

  void _ensureBundleLoaded() {
    _ensureAlive();
    if (!_bundleLoaded) {
      throw const ShortplayJsException('bundle_not_loaded', '尚未加载播放取流 JS 包');
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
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
