import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:dio/dio.dart';
import 'package:ed25519_edwards/ed25519_edwards.dart' as ed;
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../app_session.dart';

/// 短剧热更新脚本包清单（`manifest.json`）。
///
/// 保持 Ed25519 `canonicalPayload` 为 `version|sha256|minHostVersion`，
/// 确保与存量 `1.0.0+26112701` 客户端 100% 互相兼容，同时可选携带
/// `contractVersion` 与 `capabilities` 供双入口能力探测。
class ShortplayBundleManifest {
  const ShortplayBundleManifest({
    required this.version,
    required this.bundleFile,
    required this.bundleUrl,
    required this.sha256,
    required this.minHostVersion,
    required this.signature,
    this.contractVersion = 1,
    this.capabilities = const <String>['resolve'],
  });

  factory ShortplayBundleManifest.fromJson(Map<String, dynamic> json) {
    final version = (json['version'] as String? ?? '').trim();
    final bundleFile = (json['bundleFile'] as String? ?? '').trim();
    final bundleUrl =
        (json['bundleUrl'] as String? ?? json['url'] as String? ?? '').trim();
    final sha256 = (json['sha256'] as String? ?? '').trim().toLowerCase();
    final minHostVersion = (json['minHostVersion'] as String? ?? '1.0.0')
        .trim();
    final signature = (json['signature'] as String? ?? '').trim();
    final rawContract = json['contractVersion'];
    final contractVersion = rawContract is int
        ? rawContract
        : int.tryParse('${rawContract ?? ''}') ?? 1;
    final capabilities = (json['capabilities'] is List)
        ? (json['capabilities'] as List)
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList(growable: false)
        : const <String>['resolve'];

    if (version.isEmpty ||
        bundleUrl.isEmpty ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(sha256) ||
        minHostVersion.isEmpty ||
        signature.isEmpty) {
      throw const FormatException('无效的播放取流脚本清单');
    }
    return ShortplayBundleManifest(
      version: version,
      bundleFile: bundleFile.isEmpty ? '$version.bundle.js' : bundleFile,
      bundleUrl: bundleUrl,
      sha256: sha256,
      minHostVersion: minHostVersion,
      signature: signature,
      contractVersion: contractVersion,
      capabilities: capabilities.isEmpty
          ? const <String>['resolve']
          : List.unmodifiable(capabilities),
    );
  }

  final String version;
  final String bundleFile;
  final String bundleUrl;
  final String sha256;
  final String minHostVersion;
  final String signature;
  final int contractVersion;
  final List<String> capabilities;

  bool hasCapability(String capability) => capabilities.contains(capability);

  /// Ed25519 签名覆盖的规范化载荷：`version|sha256|minHostVersion`。
  String get canonicalPayload => '$version|$sha256|$minHostVersion';

  Map<String, dynamic> toJson() => {
    'version': version,
    if (contractVersion > 1) 'contractVersion': contractVersion,
    if (contractVersion > 1 || capabilities.length > 1)
      'capabilities': capabilities,
    'bundleFile': bundleFile,
    'bundleUrl': bundleUrl,
    'sha256': sha256,
    'minHostVersion': minHostVersion,
    'signature': signature,
  };
}

/// 生效脚本包来源。
enum BundleLoadSource {
  remoteDownloaded,
  localCacheHit,
  fallbackCache,
  fallbackBuiltin,
  circuitBreakerBuiltin,
}

/// 一次脚本包加载结果。
class BundleLoadResult {
  const BundleLoadResult({
    required this.version,
    required this.sourceCode,
    required this.source,
    this.fallbackReason,
  });

  final String version;
  final String sourceCode;
  final BundleLoadSource source;
  final String? fallbackReason;

  bool get isBuiltin =>
      source == BundleLoadSource.fallbackBuiltin ||
      source == BundleLoadSource.circuitBreakerBuiltin;
}

typedef RemoteManifestUrlLoader = Future<String?> Function();
typedef BuiltinSourceLoader = Future<String> Function();

/// 红果短剧双入口（分集列表 + 播放取流）JS 热更新分发与安全校验管理器。
///
/// 安全链：
/// 1. 拉取 `manifest.json`（默认 `zhenhewenyin.top`，支持 Supabase 远程配置覆写）；
/// 2. 校验 `minHostVersion`；
/// 3. **先验 Ed25519 签名**（用内置公钥验 `version|sha256|minHostVersion`）；
/// 4. 命中已校验本地缓存或拉取远端 bundle；
/// 5. **再验 SHA256**；
/// 6. 临时文件原子 rename 落盘并切换 `active_manifest.json`；
/// 7. 远端包运行时连续失败达到阈值自动熔断降级回内置双入口包。
class ShortplayBundleManager {
  ShortplayBundleManager({
    Future<Directory> Function()? cacheDirProvider,
    Directory? cacheDir,
    Uri? manifestUri,
    RemoteManifestUrlLoader? remoteManifestUrlLoader,
    String? publicKeyBase64,
    String hostVersion = defaultHostVersion,
    this.builtinVersion = defaultBuiltinVersion,
    BuiltinSourceLoader? builtinSourceLoader,
    String? builtinSource,
    this.circuitBreakerThreshold = 3,
    Dio? dio,
  }) : _cacheDirProvider =
           cacheDirProvider ??
           (cacheDir != null ? () async => cacheDir : _defaultCacheDir),
       _defaultManifestUri = manifestUri ?? Uri.parse(defaultManifestUrl),
       _remoteManifestUrlLoader =
           remoteManifestUrlLoader ?? _defaultSupabaseManifestUrlLoader,
       _publicKeyBase64 = publicKeyBase64 ?? builtinPublicKeyBase64,
       _hostVersion = hostVersion,
       _builtinSourceLoader =
           builtinSourceLoader ??
           (builtinSource != null
               ? () async => builtinSource
               : _defaultBuiltinSourceLoader),
       _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 6),
               receiveTimeout: const Duration(seconds: 10),
               sendTimeout: const Duration(seconds: 6),
               responseType: ResponseType.plain,
               extra: const {'sensitive': true},
             ),
           );

  static const String defaultManifestUrl =
      'https://zhenhewenyin.top/shortplay-bundles/hongguo/manifest.json';

  /// 内置 Ed25519 公钥（仅公钥，私钥离线存放于仓库外）。
  static const String builtinPublicKeyBase64 =
      'Cj/0+S0+c2h2f+dmm3lOdNykQMU7z7zzQ8lDTDnh3EA=';

  static const String defaultBuiltinVersion = '2.0.0-builtin';
  static const String defaultHostVersion = '1.0.0';
  static const String builtinAssetPath =
      'assets/shortplay_bundles/hongguo_playback_builtin.bundle.js';

  final Future<Directory> Function() _cacheDirProvider;
  final Uri _defaultManifestUri;
  final RemoteManifestUrlLoader _remoteManifestUrlLoader;
  final String _publicKeyBase64;
  final String _hostVersion;
  final String builtinVersion;
  final BuiltinSourceLoader _builtinSourceLoader;
  final int circuitBreakerThreshold;
  final Dio _dio;

  final Map<String, int> _consecutiveFailures = <String, int>{};
  final Set<String> _trippedVersions = <String>{};
  String? _cachedBuiltinSource;

  static Future<Directory> _defaultCacheDir() async {
    final base = await getApplicationSupportDirectory();
    return Directory('${base.path}/shortplay_bundles/hongguo');
  }

  static Future<String> _defaultBuiltinSourceLoader() =>
      rootBundle.loadString(builtinAssetPath);

  /// 从 Supabase `config` 表读取可选的远程清单地址覆写；缺失/异常时静默回退默认地址。
  static Future<String?> _defaultSupabaseManifestUrlLoader() async {
    try {
      final response = await app.supabase.client
          .from('config')
          .select('shortplay_manifest_url')
          .maybeSingle()
          .timeout(const Duration(seconds: 3));
      if (response == null) return null;
      final value = (response['shortplay_manifest_url'] as String? ?? '')
          .trim();
      if (value.isEmpty) return null;
      final uri = Uri.tryParse(value);
      if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
        return null;
      }
      return value;
    } catch (_) {
      return null;
    }
  }

  static String sha256OfString(String text) =>
      crypto.sha256.convert(utf8.encode(text)).toString();

  static String sha256OfBytes(List<int> bytes) =>
      crypto.sha256.convert(bytes).toString();

  /// 校验 [manifest] 的 Ed25519 签名（针对 `version|sha256|minHostVersion`）。
  bool verifyManifestSignature(ShortplayBundleManifest manifest) {
    try {
      final pubKeyBytes = base64.decode(_publicKeyBase64.trim());
      if (pubKeyBytes.length != ed.PublicKeySize) return false;
      final sigBytes = base64.decode(manifest.signature.trim());
      if (sigBytes.length != ed.SignatureSize) return false;
      final pubKey = ed.PublicKey(pubKeyBytes);
      final payloadBytes = Uint8List.fromList(
        utf8.encode(manifest.canonicalPayload),
      );
      return ed.verify(pubKey, payloadBytes, Uint8List.fromList(sigBytes));
    } catch (_) {
      return false;
    }
  }

  /// 比较语义化版本号：若 `current >= minimum` 返回 true。
  static bool isHostVersionCompatible(String current, String minimum) {
    List<int> parse(String raw) {
      final core = raw.split('+').first.split('-').first.trim();
      final parts = core
          .split('.')
          .map((e) => int.tryParse(e.trim()) ?? 0)
          .toList();
      while (parts.length < 3) {
        parts.add(0);
      }
      return parts.take(3).toList();
    }

    final cur = parse(current);
    final min = parse(minimum);
    for (var i = 0; i < 3; i++) {
      if (cur[i] > min[i]) return true;
      if (cur[i] < min[i]) return false;
    }
    return true;
  }

  /// 记录某版本运行时解析成功，清零连续失败计数。
  void recordRuntimeSuccess(String version) {
    _consecutiveFailures.remove(version);
  }

  /// 记录某版本运行时解析失败；若远端版本连续失败达到阈值则触发熔断降级。
  bool recordRuntimeFailure(String version) {
    if (version == builtinVersion) return false;
    final count = (_consecutiveFailures[version] ?? 0) + 1;
    _consecutiveFailures[version] = count;
    if (count >= circuitBreakerThreshold) {
      _trippedVersions.add(version);
      return true;
    }
    return false;
  }

  bool isVersionTripped(String version) => _trippedVersions.contains(version);

  /// 仅加载内置兜底包（用于熔断或离线兜底）。
  Future<BundleLoadResult> loadBuiltin({
    BundleLoadSource source = BundleLoadSource.fallbackBuiltin,
    String? reason,
  }) async {
    final code = await _readBuiltinSource();
    return BundleLoadResult(
      version: builtinVersion,
      sourceCode: code,
      source: source,
      fallbackReason: reason,
    );
  }

  /// 拉取并校验可用脚本包，完整覆盖网络失败、验签失败、SHA256 篡改、版本回退与运行时熔断。
  Future<BundleLoadResult> load({CancelToken? cancelToken}) async {
    final dir = await _cacheDirProvider();
    final manifestUri = await _resolveManifestUri();

    try {
      final manifestResp = await _dio.get<String>(
        manifestUri.toString(),
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
        ),
      );
      if (manifestResp.statusCode != 200 ||
          (manifestResp.data ?? '').trim().isEmpty) {
        return _fallback(dir, 'manifest_http_${manifestResp.statusCode}');
      }

      final decoded = jsonDecode(manifestResp.data!);
      if (decoded is! Map) {
        return _fallback(dir, 'manifest_invalid_json');
      }
      final manifest = ShortplayBundleManifest.fromJson(
        Map<String, dynamic>.from(decoded),
      );

      // 1. 校验宿主最低版本
      if (!isHostVersionCompatible(_hostVersion, manifest.minHostVersion)) {
        return _fallback(dir, 'min_host_version_unsatisfied');
      }

      // 2. 先验 Ed25519 签名（严禁在验签通过前拉取或写入缓存）
      if (!verifyManifestSignature(manifest)) {
        return _fallback(dir, 'ed25519_signature_invalid');
      }

      // 3. 若该远端版本已触发运行时熔断，直接降级内置包
      if (isVersionTripped(manifest.version)) {
        return loadBuiltin(
          source: BundleLoadSource.circuitBreakerBuiltin,
          reason: 'runtime_circuit_open:${manifest.version}',
        );
      }

      // 4. 命中本地已校验缓存（含服务端版本号回退到旧版本场景）
      final targetFile = _bundleFile(dir, manifest.version);
      if (await targetFile.exists()) {
        final existing = await targetFile.readAsString();
        if (sha256OfString(existing) == manifest.sha256) {
          await _writeActiveManifestAtomic(dir, manifest);
          return BundleLoadResult(
            version: manifest.version,
            sourceCode: existing,
            source: BundleLoadSource.localCacheHit,
          );
        }
      }

      // 5. 拉取远端 bundle
      final bundleUri = manifestUri.resolve(manifest.bundleUrl);
      final bundleResp = await _dio.get<String>(
        bundleUri.toString(),
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
        ),
      );
      if (bundleResp.statusCode != 200 || bundleResp.data == null) {
        return _fallback(dir, 'bundle_http_${bundleResp.statusCode}');
      }
      final code = bundleResp.data!;

      // 6. 再验 SHA256（校验失败绝不落盘，避免污染本地缓存）
      if (sha256OfString(code) != manifest.sha256) {
        return _fallback(dir, 'sha256_mismatch');
      }

      // 7. 临时文件原子 rename 落盘并切换 active 指针
      await _writeFileAtomic(targetFile, code);
      await _writeActiveManifestAtomic(dir, manifest);
      return BundleLoadResult(
        version: manifest.version,
        sourceCode: code,
        source: BundleLoadSource.remoteDownloaded,
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      return _fallback(dir, 'network_error:${e.type.name}');
    } catch (e) {
      return _fallback(dir, 'load_error:${e.runtimeType}');
    }
  }

  Future<Uri> _resolveManifestUri() async {
    try {
      final override = await _remoteManifestUrlLoader();
      if (override != null && override.trim().isNotEmpty) {
        final parsed = Uri.tryParse(override.trim());
        if (parsed != null &&
            (parsed.scheme == 'https' || parsed.scheme == 'http') &&
            parsed.host.isNotEmpty) {
          return parsed;
        }
      }
    } catch (_) {
      // 远程配置读取失败时静默回退默认地址。
    }
    return _defaultManifestUri;
  }

  Future<BundleLoadResult> _fallback(Directory dir, String reason) async {
    final cached = await _readVerifiedActiveCache(dir);
    if (cached != null) {
      if (isVersionTripped(cached.$1)) {
        return loadBuiltin(
          source: BundleLoadSource.circuitBreakerBuiltin,
          reason: 'runtime_circuit_open:${cached.$1}',
        );
      }
      return BundleLoadResult(
        version: cached.$1,
        sourceCode: cached.$2,
        source: BundleLoadSource.fallbackCache,
        fallbackReason: reason,
      );
    }
    return loadBuiltin(
      source: BundleLoadSource.fallbackBuiltin,
      reason: reason,
    );
  }

  Future<(String, String)?> _readVerifiedActiveCache(Directory dir) async {
    try {
      final activeFile = _activeManifestFile(dir);
      if (!await activeFile.exists()) return null;
      final manifest = ShortplayBundleManifest.fromJson(
        Map<String, dynamic>.from(
          jsonDecode(await activeFile.readAsString()) as Map,
        ),
      );
      if (!verifyManifestSignature(manifest)) return null;
      if (!isHostVersionCompatible(_hostVersion, manifest.minHostVersion)) {
        return null;
      }
      final file = _bundleFile(dir, manifest.version);
      if (!await file.exists()) return null;
      final code = await file.readAsString();
      if (sha256OfString(code) != manifest.sha256) return null;
      return (manifest.version, code);
    } catch (_) {
      return null;
    }
  }

  Future<String> _readBuiltinSource() async =>
      _cachedBuiltinSource ??= await _builtinSourceLoader();

  File _activeManifestFile(Directory dir) =>
      File('${dir.path}/active_manifest.json');

  File _bundleFile(Directory dir, String version) {
    final safe = version.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    return File('${dir.path}/bundles/$safe.js');
  }

  Future<void> _writeActiveManifestAtomic(
    Directory dir,
    ShortplayBundleManifest manifest,
  ) =>
      _writeFileAtomic(_activeManifestFile(dir), jsonEncode(manifest.toJson()));

  Future<void> _writeFileAtomic(File target, String content) async {
    await target.parent.create(recursive: true);
    final tmp = File(
      '${target.path}.tmp.${DateTime.now().microsecondsSinceEpoch}',
    );
    await tmp.writeAsString(content, flush: true);
    await tmp.rename(target.path);
  }
}
