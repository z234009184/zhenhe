// M2 自动化单测：覆盖 ShortplayBundleManager 全部 6 大场景 + 远程配置覆写 + minHostVersion 门禁。
// 使用本地 dart:io HttpServer 与测试动态临时 Ed25519 密钥对，不依赖任何线上服务或真实私钥。

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ed25519_edwards/ed25519_edwards.dart' as ed;
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/services/shortplay/js/shortplay_bundle_manager.dart';
import 'package:zhenhe/app/services/shortplay/js/shortplay_js_runtime.dart';

String _bundleScript(String version) =>
    '''
  function getBundleVersion() { return ${jsonEncode(version)}; }
  getBundleVersion();
''';

String _evalBundleVersion(String sourceCode) {
  final runtime = ShortplayJsRuntime();
  try {
    return runtime.evalString(sourceCode, filename: 'test_bundle.js');
  } finally {
    runtime.dispose();
  }
}

Map<String, dynamic> _signedManifest({
  required ed.PrivateKey signingKey,
  required String version,
  required String bundleCode,
  required String bundleUrl,
  String minHostVersion = '1.0.0',
  String? overrideSha256,
  String? overrideSignature,
}) {
  final sha256 =
      overrideSha256 ?? ShortplayBundleManager.sha256OfString(bundleCode);
  final canonical = '$version|$sha256|$minHostVersion';
  final sig =
      overrideSignature ??
      base64.encode(
        ed.sign(signingKey, Uint8List.fromList(utf8.encode(canonical))),
      );
  return {
    'version': version,
    'bundleFile': '$version.bundle.js',
    'bundleUrl': bundleUrl,
    'sha256': sha256,
    'minHostVersion': minHostVersion,
    'signature': sig,
  };
}

void main() {
  late HttpServer server;
  late Directory tempDir;
  late ed.KeyPair keyPair;
  late String pubKeyBase64;
  late Map<String, dynamic> manifestPayload;
  late Map<String, String> bundleFiles;
  var failManifestWith503 = false;
  var bundleFetchCount = 0;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('shortplay-bundle-mgr-');
    keyPair = ed.generateKey();
    pubKeyBase64 = base64.encode(keyPair.publicKey.bytes);
    failManifestWith503 = false;
    bundleFetchCount = 0;
    bundleFiles = {};
    manifestPayload = {};

    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((HttpRequest req) async {
      if (req.uri.path == '/manifest.json' ||
          req.uri.path == '/custom/manifest.json') {
        if (failManifestWith503) {
          req.response
            ..statusCode = HttpStatus.serviceUnavailable
            ..write('service unavailable');
          await req.response.close();
          return;
        }
        req.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.json
          ..write(jsonEncode(manifestPayload));
        await req.response.close();
        return;
      }
      final body = bundleFiles[req.uri.path];
      if (body != null) {
        bundleFetchCount++;
        req.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.text
          ..write(body);
        await req.response.close();
        return;
      }
      req.response.statusCode = HttpStatus.notFound;
      await req.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  ShortplayBundleManager createManager({
    Uri? manifestUri,
    RemoteManifestUrlLoader? remoteUrlLoader,
    String hostVersion = '1.0.0',
    int circuitBreakerThreshold = 3,
  }) => ShortplayBundleManager(
    cacheDir: tempDir,
    manifestUri:
        manifestUri ??
        Uri.parse('http://127.0.0.1:${server.port}/manifest.json'),
    remoteManifestUrlLoader: remoteUrlLoader ?? () async => null,
    publicKeyBase64: pubKeyBase64,
    hostVersion: hostVersion,
    builtinVersion: '1.0.0-builtin',
    builtinSource: _bundleScript('1.0.0-builtin'),
    circuitBreakerThreshold: circuitBreakerThreshold,
  );

  test('场景 1：正常拉取 -> Ed25519 验签 -> SHA256 校验 -> 原子落盘并生效', () async {
    final code120 = _bundleScript('1.2.0');
    bundleFiles['/bundles/1.2.0.bundle.js'] = code120;
    manifestPayload = _signedManifest(
      signingKey: keyPair.privateKey,
      version: '1.2.0',
      bundleCode: code120,
      bundleUrl: '/bundles/1.2.0.bundle.js',
    );

    final manager = createManager();
    final res = await manager.load();
    expect(res.source, BundleLoadSource.remoteDownloaded);
    expect(res.version, '1.2.0');
    expect(_evalBundleVersion(res.sourceCode), '1.2.0');

    // 二次加载命中本地已校验缓存，不重复下载
    final res2 = await manager.load();
    expect(res2.source, BundleLoadSource.localCacheHit);
    expect(res2.version, '1.2.0');
    expect(bundleFetchCount, 1);
  });

  test('场景 2：网络 / HTTP 失败 -> 回退本地已校验缓存或内置 bundle', () async {
    // 2a. 无缓存 + HTTP 503 -> 回退内置 bundle
    failManifestWith503 = true;
    final manager = createManager();
    final fallbackBuiltin = await manager.load();
    expect(fallbackBuiltin.source, BundleLoadSource.fallbackBuiltin);
    expect(fallbackBuiltin.fallbackReason, 'manifest_http_503');
    expect(fallbackBuiltin.version, '1.0.0-builtin');
    expect(_evalBundleVersion(fallbackBuiltin.sourceCode), '1.0.0-builtin');

    // 2b. 先缓存 1.2.0，随后断网 -> 回退本地已校验缓存 1.2.0
    failManifestWith503 = false;
    final code120 = _bundleScript('1.2.0');
    bundleFiles['/bundles/1.2.0.bundle.js'] = code120;
    manifestPayload = _signedManifest(
      signingKey: keyPair.privateKey,
      version: '1.2.0',
      bundleCode: code120,
      bundleUrl: '/bundles/1.2.0.bundle.js',
    );
    expect((await manager.load()).version, '1.2.0');

    await server.close(force: true);
    final fallbackCache = await manager.load();
    expect(fallbackCache.source, BundleLoadSource.fallbackCache);
    expect(fallbackCache.version, '1.2.0');
    expect(_evalBundleVersion(fallbackCache.sourceCode), '1.2.0');
  });

  test('场景 3：Ed25519 伪造签名 -> 拒绝拉取与落盘（不污染缓存）并回退', () async {
    final manager = createManager();
    final attackerKey = ed.generateKey();

    // 3a. 无缓存时下发伪造签名 -> 直接拒绝，甚至不下载 bundle
    final evilCode = _bundleScript('9.9.9-evil');
    bundleFiles['/bundles/9.9.9.bundle.js'] = evilCode;
    manifestPayload = _signedManifest(
      signingKey: attackerKey.privateKey,
      version: '9.9.9',
      bundleCode: evilCode,
      bundleUrl: '/bundles/9.9.9.bundle.js',
    );
    final resBuiltin = await manager.load();
    expect(resBuiltin.source, BundleLoadSource.fallbackBuiltin);
    expect(resBuiltin.fallbackReason, 'ed25519_signature_invalid');
    expect(resBuiltin.version, '1.0.0-builtin');
    expect(bundleFetchCount, 0);
    expect(File('${tempDir.path}/bundles/9.9.9.js').existsSync(), isFalse);

    // 3b. 先缓存合法 1.2.0，再下发篡改签名 1.3.0 -> 拒绝污染并回退 1.2.0
    final clean120 = _bundleScript('1.2.0');
    bundleFiles['/bundles/1.2.0.bundle.js'] = clean120;
    manifestPayload = _signedManifest(
      signingKey: keyPair.privateKey,
      version: '1.2.0',
      bundleCode: clean120,
      bundleUrl: '/bundles/1.2.0.bundle.js',
    );
    expect((await manager.load()).version, '1.2.0');

    final clean130 = _bundleScript('1.3.0');
    bundleFiles['/bundles/1.3.0.bundle.js'] = clean130;
    manifestPayload = _signedManifest(
      signingKey: attackerKey.privateKey,
      version: '1.3.0',
      bundleCode: clean130,
      bundleUrl: '/bundles/1.3.0.bundle.js',
    );
    final resCache = await manager.load();
    expect(resCache.source, BundleLoadSource.fallbackCache);
    expect(resCache.fallbackReason, 'ed25519_signature_invalid');
    expect(resCache.version, '1.2.0');
    expect(File('${tempDir.path}/bundles/1.3.0.js').existsSync(), isFalse);
  });

  test('场景 4：SHA256 篡改 -> 拒绝落盘（不污染缓存）并回退', () async {
    final manager = createManager();

    // 4a. 先缓存合法 1.2.0
    final clean120 = _bundleScript('1.2.0');
    bundleFiles['/bundles/1.2.0.bundle.js'] = clean120;
    manifestPayload = _signedManifest(
      signingKey: keyPair.privateKey,
      version: '1.2.0',
      bundleCode: clean120,
      bundleUrl: '/bundles/1.2.0.bundle.js',
    );
    expect((await manager.load()).version, '1.2.0');

    // 4b. manifest 签名合法（签的是 clean130 的 sha256），但传输下来的 bundle 内容被篡改
    final clean130 = _bundleScript('1.3.0');
    bundleFiles['/bundles/1.3.0.bundle.js'] = '$clean130\n// tampered';
    manifestPayload = _signedManifest(
      signingKey: keyPair.privateKey,
      version: '1.3.0',
      bundleCode: clean130,
      bundleUrl: '/bundles/1.3.0.bundle.js',
    );
    final res = await manager.load();
    expect(res.source, BundleLoadSource.fallbackCache);
    expect(res.fallbackReason, 'sha256_mismatch');
    expect(res.version, '1.2.0');
    expect(_evalBundleVersion(res.sourceCode), '1.2.0');
    expect(File('${tempDir.path}/bundles/1.3.0.js').existsSync(), isFalse);
  });

  test('场景 5：服务端版本号精确比对支持回退（1.2.0 -> 1.1.0）', () async {
    final manager = createManager();

    final code120 = _bundleScript('1.2.0');
    bundleFiles['/bundles/1.2.0.bundle.js'] = code120;
    manifestPayload = _signedManifest(
      signingKey: keyPair.privateKey,
      version: '1.2.0',
      bundleCode: code120,
      bundleUrl: '/bundles/1.2.0.bundle.js',
    );
    final up = await manager.load();
    expect(up.source, BundleLoadSource.remoteDownloaded);
    expect(up.version, '1.2.0');

    // 服务端回退到 1.1.0（版本号不同且验签通过即切换）
    final code110 = _bundleScript('1.1.0');
    bundleFiles['/bundles/1.1.0.bundle.js'] = code110;
    manifestPayload = _signedManifest(
      signingKey: keyPair.privateKey,
      version: '1.1.0',
      bundleCode: code110,
      bundleUrl: '/bundles/1.1.0.bundle.js',
    );
    final rolledBack = await manager.load();
    expect(rolledBack.source, BundleLoadSource.remoteDownloaded);
    expect(rolledBack.version, '1.1.0');
    expect(_evalBundleVersion(rolledBack.sourceCode), '1.1.0');

    // 断网后仍保持回退后的 1.1.0
    await server.close(force: true);
    final offline = await manager.load();
    expect(offline.source, BundleLoadSource.fallbackCache);
    expect(offline.version, '1.1.0');
  });

  test('场景 6：远端 bundle 运行时连续失败触发熔断 -> 自动降级内置 bundle，新版可恢复', () async {
    final manager = createManager(circuitBreakerThreshold: 2);

    final bad120 = _bundleScript('1.2.0-bad');
    bundleFiles['/bundles/1.2.0-bad.bundle.js'] = bad120;
    manifestPayload = _signedManifest(
      signingKey: keyPair.privateKey,
      version: '1.2.0-bad',
      bundleCode: bad120,
      bundleUrl: '/bundles/1.2.0-bad.bundle.js',
    );
    final loaded = await manager.load();
    expect(loaded.version, '1.2.0-bad');

    // 连续失败 2 次触发熔断
    expect(manager.recordRuntimeFailure('1.2.0-bad'), isFalse);
    expect(manager.recordRuntimeFailure('1.2.0-bad'), isTrue);
    expect(manager.isVersionTripped('1.2.0-bad'), isTrue);

    // 再次加载自动降级到内置包
    final degraded = await manager.load();
    expect(degraded.source, BundleLoadSource.circuitBreakerBuiltin);
    expect(degraded.version, '1.0.0-builtin');
    expect(_evalBundleVersion(degraded.sourceCode), '1.0.0-builtin');

    // 服务端发布修复版本 1.2.1 后自动恢复
    final good121 = _bundleScript('1.2.1');
    bundleFiles['/bundles/1.2.1.bundle.js'] = good121;
    manifestPayload = _signedManifest(
      signingKey: keyPair.privateKey,
      version: '1.2.1',
      bundleCode: good121,
      bundleUrl: '/bundles/1.2.1.bundle.js',
    );
    final recovered = await manager.load();
    expect(recovered.source, BundleLoadSource.remoteDownloaded);
    expect(recovered.version, '1.2.1');
  });

  test('远程配置覆写 manifestUrl 与 minHostVersion 门禁生效', () async {
    final code120 = _bundleScript('1.2.0');
    bundleFiles['/bundles/1.2.0.bundle.js'] = code120;
    manifestPayload = _signedManifest(
      signingKey: keyPair.privateKey,
      version: '1.2.0',
      bundleCode: code120,
      bundleUrl: '/bundles/1.2.0.bundle.js',
      minHostVersion: '2.0.0',
    );

    // 宿主 1.0.0 < minHostVersion 2.0.0 -> 拒绝并回退内置
    final lowHost = createManager(
      hostVersion: '1.0.0',
      remoteUrlLoader: () async =>
          'http://127.0.0.1:${server.port}/custom/manifest.json',
    );
    final blocked = await lowHost.load();
    expect(blocked.source, BundleLoadSource.fallbackBuiltin);
    expect(blocked.fallbackReason, 'min_host_version_unsatisfied');

    // 宿主 2.1.0 >= minHostVersion 2.0.0 且远程覆写地址生效
    final highHost = createManager(
      hostVersion: '2.1.0',
      remoteUrlLoader: () async =>
          'http://127.0.0.1:${server.port}/custom/manifest.json',
    );
    final ok = await highHost.load();
    expect(ok.source, BundleLoadSource.remoteDownloaded);
    expect(ok.version, '1.2.0');
  });
}
