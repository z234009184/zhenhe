// M3b 公网静态文件柜端到端线上联调测试（默认 skip，opt-in 执行）。
// 运行方式：
//   fvm flutter test --dart-define=RUN_ONLINE_BUNDLE_E2E=true \
//     test/app/services/shortplay/shortplay_online_bundle_e2e_test.dart
//
// 严格脱敏：禁止输出完整带签 URL、query、明文 keyHex、签名头、设备 ID、token 或 cookie。

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_js_playback_resolver.dart';
import 'package:zhenhe/app/services/shortplay/js/shortplay_bundle_manager.dart';

const _runOnlineE2e = bool.fromEnvironment(
  'RUN_ONLINE_BUNDLE_E2E',
  defaultValue: false,
);
const _sampleVideoId = '7679385057957514264';
const _expectedBundleVersion = '1.0.0';
const _rangeProbeMaxBytes = 65536;

/// 媒体 URL 脱敏：仅保留 scheme + host + `<hash>/<ts>` 粒度，绝不打印完整路径或 query。
String _redactMediaUrl(Uri uri) {
  final segs = uri.pathSegments;
  final tail = segs.length >= 2
      ? '/.../<hash>/<ts>'
      : (segs.isEmpty ? '/' : '/<redacted>');
  return '${uri.scheme}://${uri.host}$tail (hasQuery=${uri.hasQuery})';
}

/// 发起 HTTP Range GET 实测媒体流首段字节，拿到有效首段后立即取消流并关闭连接。
Future<({int statusCode, String contentType, int bytesRead})>
_probeMediaStreamFirstChunk(Uri mediaUri) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
  try {
    final request = await client
        .getUrl(mediaUri)
        .timeout(const Duration(seconds: 12));
    request.followRedirects = true;
    request.maxRedirects = 3;
    request.headers.set(
      HttpHeaders.rangeHeader,
      'bytes=0-${_rangeProbeMaxBytes - 1}',
    );
    final response = await request.close().timeout(const Duration(seconds: 15));
    final statusCode = response.statusCode;
    final contentType = response.headers.contentType?.mimeType ?? '';

    var bytesRead = 0;
    final completer = Completer<void>();
    late final StreamSubscription<List<int>> sub;
    sub = response.listen(
      (chunk) {
        bytesRead += chunk.length;
        if (bytesRead > 0 && !completer.isCompleted) {
          unawaited(sub.cancel());
          completer.complete();
        }
      },
      onError: (Object err, StackTrace st) {
        if (!completer.isCompleted) {
          completer.completeError(err, st);
        }
      },
      onDone: () {
        if (!completer.isCompleted) {
          completer.complete();
        }
      },
      cancelOnError: true,
    );

    await completer.future.timeout(const Duration(seconds: 15));
    return (
      statusCode: statusCode,
      contentType: contentType,
      bytesRead: bytesRead,
    );
  } finally {
    client.close(force: true);
  }
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('shortplay-online-e2e-');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'M3b 公网静态文件柜 E2E：拉取 manifest -> Ed25519 验签 -> SHA256 落盘 -> QuickJS 取流 -> Range 实测媒体首字节',
    () async {
      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 12),
          receiveTimeout: const Duration(seconds: 15),
          sendTimeout: const Duration(seconds: 12),
          followRedirects: false,
          validateStatus: (_) => true,
        ),
      );
      final bundleManager = ShortplayBundleManager(
        cacheDir: tempDir,
        remoteManifestUrlLoader: () async => null,
        builtinSourceLoader: () async =>
            throw StateError('E2E 联调禁止回退内置 bundle'),
        dio: dio,
      );
      final resolver = HongguoJsPlaybackResolver(
        dio: dio,
        bundleManager: bundleManager,
        totalTimeout: const Duration(seconds: 30),
      );
      addTearDown(() {
        resolver.dispose();
        dio.close(force: true);
      });

      // 1 & 2. 从公网默认源拉取 manifest -> Ed25519 验签 -> 下载 bundle -> SHA256 校验 -> 原子落盘
      final loaded = await bundleManager.load();
      expect(loaded.source, BundleLoadSource.remoteDownloaded);
      expect(loaded.version, _expectedBundleVersion);
      expect(loaded.isBuiltin, isFalse);
      expect(loaded.sourceCode, isNotEmpty);

      final activeManifestFile = File('${tempDir.path}/active_manifest.json');
      final landedBundleFile = File(
        '${tempDir.path}/bundles/${loaded.version}.js',
      );
      expect(activeManifestFile.existsSync(), isTrue);
      expect(landedBundleFile.existsSync(), isTrue);

      final manifestJson =
          jsonDecode(activeManifestFile.readAsStringSync())
              as Map<String, dynamic>;
      final landedSha256 = ShortplayBundleManager.sha256OfString(
        landedBundleFile.readAsStringSync(),
      );
      expect(landedSha256, manifestJson['sha256']);

      // ignore: avoid_print
      print(
        'ONLINE_E2E_BUNDLE_OK manifestUrl=${ShortplayBundleManager.defaultManifestUrl} '
        'source=${loaded.source.name} version=${loaded.version} '
        'isBuiltin=${loaded.isBuiltin} bundleBytes=${loaded.sourceCode.length} '
        'sha256Prefix=${landedSha256.substring(0, 12)}',
      );

      // 3 & 4. 注入 ShortplayBundleManager，加载远端落盘 bundle 进 QuickJS 真实解析样本 vid
      final mediaSource = await resolver.resolve(
        _sampleVideoId,
        cancelToken: CancelToken(),
      );
      final keyHexValid = RegExp(
        r'^[0-9a-f]{32}$',
      ).hasMatch(mediaSource.keyHex);

      // ignore: avoid_print
      print(
        'ONLINE_E2E_RESOLVE_OK vid=$_sampleVideoId '
        'url=${_redactMediaUrl(mediaSource.url)} '
        'keyHexPresent=${mediaSource.keyHex.isNotEmpty} '
        'keyHexLen=${mediaSource.keyHex.length} keyHexValid=$keyHexValid '
        'codec=${mediaSource.codec} definition=${mediaSource.definition} '
        'definitions=${mediaSource.definitions}',
      );

      expect(mediaSource.url.scheme, 'https');
      expect(mediaSource.keyHex.isNotEmpty, isTrue);
      expect(mediaSource.keyHex.length, 32);
      expect(keyHexValid, isTrue);
      expect(mediaSource.codec, isNotEmpty);
      expect(mediaSource.definitions, isNotEmpty);

      // 5. 对返回播放 URL 发起实测 HTTP Range GET，验证媒体首段可读且及时中断流
      final streamProbe = await _probeMediaStreamFirstChunk(mediaSource.url);

      // ignore: avoid_print
      print(
        'ONLINE_E2E_MEDIA_PROBE_OK url=${_redactMediaUrl(mediaSource.url)} '
        'httpStatus=${streamProbe.statusCode} '
        'contentType=${streamProbe.contentType.isEmpty ? '<none>' : streamProbe.contentType} '
        'bytesRead=${streamProbe.bytesRead}',
      );

      expect(streamProbe.statusCode, anyOf(200, 206));
      expect(streamProbe.bytesRead, greaterThan(0));
    },
    skip: !_runOnlineE2e
        ? '需传 --dart-define=RUN_ONLINE_BUNDLE_E2E=true 显式运行公网静态文件柜 E2E 联调'
        : false,
    timeout: const Timeout(Duration(seconds: 90)),
  );
}
