// 公网静态文件柜 & 双入口 v2 暂存签名包端到端线上联调测试（默认 skip，opt-in 执行）。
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
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_shortplay_api.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_signed_media.dart';
import 'package:zhenhe/app/services/shortplay/js/shortplay_bundle_manager.dart';

const _runOnlineE2e = bool.fromEnvironment(
  'RUN_ONLINE_BUNDLE_E2E',
  defaultValue: false,
);
const _sampleVideoId = '7679385057957514264';
const _target71SeriesId = '7706908220253555737';
const _expectedEpisodeCount = 71;
const _stageDir = '/tmp/zhenhe-bundle-v2-stage';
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
    'M3b 公网静态文件柜 E2E：拉取现网 manifest -> Ed25519 验签 -> SHA256 落盘 -> QuickJS 取流 -> Range 实测媒体首字节',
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

      final loaded = await bundleManager.load();
      expect(loaded.source, BundleLoadSource.remoteDownloaded);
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

  test(
    '方案 B 双入口在线实测 E2E：加载签名 2.0.0 包 -> 7706908220253555737 拉全 71 集数字 ID -> 第 1 集与第 10 集 resolve + HTTP 206 首字节可读',
    () async {
      // 优先使用 /tmp/zhenhe-bundle-v2-stage 已签名产物验证完整 Ed25519 + SHA-256 链路；
      // 若本地暂存目录不存在则直接使用内置 2.0.0 bundle。
      final stageManifest = File('$_stageDir/manifest.json');
      final stageBundle = File('$_stageDir/2.0.0.bundle.js');
      HttpServer? localStageServer;
      Uri manifestUri;
      var useSignedStage = false;

      if (stageManifest.existsSync() && stageBundle.existsSync()) {
        useSignedStage = true;
        final rawManifest =
            jsonDecode(stageManifest.readAsStringSync())
                as Map<String, dynamic>;
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        localStageServer = server;
        final localManifest = <String, dynamic>{
          ...rawManifest,
          // 注意：bundleUrl 不在 canonicalPayload 签名范围内，可安全指向本地 loopback 测试端口
          'bundleUrl':
              'http://127.0.0.1:${server.port}/shortplay-bundles/hongguo/2.0.0.bundle.js',
        };
        final bundleText = stageBundle.readAsStringSync();
        server.listen((req) async {
          if (req.uri.path.endsWith('/manifest.json')) {
            req.response
              ..statusCode = HttpStatus.ok
              ..headers.contentType = ContentType.json
              ..write(jsonEncode(localManifest));
            await req.response.close();
            return;
          }
          if (req.uri.path.endsWith('/2.0.0.bundle.js')) {
            req.response
              ..statusCode = HttpStatus.ok
              ..write(bundleText);
            await req.response.close();
            return;
          }
          req.response.statusCode = HttpStatus.notFound;
          await req.response.close();
        });
        manifestUri = Uri.parse(
          'http://127.0.0.1:${server.port}/shortplay-bundles/hongguo/manifest.json',
        );
      } else {
        manifestUri = Uri.parse('http://127.0.0.1:1/manifest.json');
      }

      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 12),
          receiveTimeout: const Duration(seconds: 15),
          sendTimeout: const Duration(seconds: 12),
          followRedirects: false,
          validateStatus: (_) => true,
        ),
      );
      final builtinText = File(
        'assets/shortplay_bundles/hongguo_playback_builtin.bundle.js',
      ).readAsStringSync();
      final bundleManager = ShortplayBundleManager(
        cacheDir: tempDir,
        manifestUri: manifestUri,
        remoteManifestUrlLoader: () async => null,
        builtinSourceLoader: useSignedStage
            ? () async => throw StateError('暂存签名包 E2E 禁止回退内置包')
            : () async => builtinText,
        dio: dio,
      );
      final sharedResolver = HongguoJsPlaybackResolver(
        dio: dio,
        bundleManager: bundleManager,
        totalTimeout: const Duration(seconds: 30),
      );
      final api = HongguoShortplayApi(
        dio: dio,
        jsResolver: sharedResolver,
        fallbackToWebOnJsError: false,
        signedMedia: HongguoSignedMedia(
          dio: dio,
          jsResolver: sharedResolver,
          fallbackToDartOnJsError: false,
        ),
      );
      addTearDown(() async {
        api.dispose();
        await localStageServer?.close(force: true);
      });

      if (useSignedStage) {
        final loaded = await bundleManager.load();
        expect(loaded.source, BundleLoadSource.remoteDownloaded);
        expect(loaded.version, '2.0.0');
        expect(loaded.isBuiltin, isFalse);
        // ignore: avoid_print
        print(
          'DUAL_ENTRY_STAGE_VERIFY_OK version=${loaded.version} '
          'source=${loaded.source.name} bytes=${loaded.sourceCode.length}',
        );
      }

      // 1. JS fetchEpisodeList 一次性拉全 71 集真实数字 ID
      final directory = await api.fetchEpisodeDirectory(
        _target71SeriesId,
        cancelToken: CancelToken(),
      );
      final episodes = directory.episodes;
      final numericIdRe = RegExp(r'^[0-9]{15,20}$');
      final allNumeric = episodes.every(
        (ep) => numericIdRe.hasMatch(ep.videoId),
      );
      final uniqueCount = episodes.map((e) => e.videoId).toSet().length;

      // ignore: avoid_print
      print(
        'DUAL_ENTRY_EPISODE_LIST_OK seriesId=$_target71SeriesId '
        'titlePresent=${(directory.series?.title ?? '').isNotEmpty} '
        'coverPresent=${directory.series?.cover != null} '
        'episodeCount=${episodes.length} uniqueIds=$uniqueCount '
        'allNumeric15To20=$allNumeric '
        'ep1Vid=${episodes.first.videoId} '
        'ep10Vid=${episodes.length >= 10 ? episodes[9].videoId : "N/A"} '
        'ep71Vid=${episodes.last.videoId}',
      );

      expect(episodes.length, _expectedEpisodeCount);
      expect(uniqueCount, _expectedEpisodeCount);
      expect(allNumeric, isTrue);
      expect(directory.series?.id, _target71SeriesId);
      expect(directory.series?.title, isNotEmpty);
      expect(directory.series?.cover, isNotNull);

      // 2. 对第 1 集（index 0）与第 10 集（index 9，突破旧 5 集预览上限）调 JS resolve + HTTP 206 实测首段字节
      for (final targetIndex in const <int>[0, 9]) {
        final ep = episodes[targetIndex];
        final mediaSource = await api.resolve(ep, cancelToken: CancelToken());
        final keyValid = RegExp(r'^[0-9a-f]{32}$').hasMatch(mediaSource.keyHex);

        expect(mediaSource.url.scheme, 'https');
        expect(mediaSource.keyHex.length, 32);
        expect(keyValid, isTrue);
        expect(mediaSource.codec, isNotEmpty);
        expect(mediaSource.definitions, isNotEmpty);

        final probe = await _probeMediaStreamFirstChunk(mediaSource.url);

        // ignore: avoid_print
        print(
          'DUAL_ENTRY_EPISODE_RESOLVE_OK episode=${targetIndex + 1} '
          'vid=${ep.videoId} url=${_redactMediaUrl(mediaSource.url)} '
          'keyHexLen=${mediaSource.keyHex.length} keyHexValid=$keyValid '
          'codec=${mediaSource.codec} definition=${mediaSource.definition} '
          'definitions=${mediaSource.definitions} '
          'httpStatus=${probe.statusCode} contentType=${probe.contentType} '
          'bytesRead=${probe.bytesRead}',
        );

        expect(probe.statusCode, 206);
        expect(probe.bytesRead, greaterThan(0));
      }
    },
    skip: !_runOnlineE2e
        ? '需传 --dart-define=RUN_ONLINE_BUNDLE_E2E=true 显式运行双入口在线实测'
        : false,
    timeout: const Timeout(Duration(seconds: 120)),
  );
}
