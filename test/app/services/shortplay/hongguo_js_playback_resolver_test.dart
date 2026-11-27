// M2 红果 JS 播放取流接入测试 + 可选在线取流脱敏探针。
// 严格脱敏：任何测试输出均不打印签名头、设备 ID、cookie、token、完整带签 URL 或明文 keyHex。

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_js_playback_resolver.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_signed_media.dart';
import 'package:zhenhe/app/services/shortplay/js/shortplay_bundle_manager.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api.dart';

const _builtinBundlePath =
    'assets/shortplay_bundles/hongguo_playback_builtin.bundle.js';
const _sampleVideoId = '7679385057957514264';
const _spade = 'orwsx1e/KvBRix/HUrwv93+NAsN7uQLEebwE83mOMsNhuymjow==';
const _runLive = bool.fromEnvironment(
  'RUN_SHORTPLAY_JS_LIVE_PROBE',
  defaultValue: false,
);

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);
  final FutureOr<ResponseBody> Function(RequestOptions options) handler;
  final calls = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add(options);
    return await handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResp(Object data) => ResponseBody.fromString(
  jsonEncode(data),
  200,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

/// URL 脱敏：仅保留 scheme + host + `<hash>/<ts>` 粒度，绝不输出完整带签 URL 或 query。
String _redactMediaUrl(Uri uri) {
  final segs = uri.pathSegments;
  final tail = segs.length >= 2
      ? '/.../<hash>/<ts>'
      : (segs.isEmpty ? '/' : '/<redacted>');
  return '${uri.scheme}://${uri.host}$tail (hasQuery=${uri.hasQuery})';
}

void main() {
  late Directory tempDir;
  late String builtinBundleSource;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('shortplay-js-resolver-');
    builtinBundleSource = File(_builtinBundlePath).readAsStringSync();
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  ShortplayBundleManager createOfflineBundleManager({String? builtinSource}) =>
      ShortplayBundleManager(
        cacheDir: tempDir,
        manifestUri: Uri.parse('http://127.0.0.1:1/manifest.json'),
        remoteManifestUrlLoader: () async => null,
        builtinVersion: '1.0.0-builtin',
        builtinSource: builtinSource ?? builtinBundleSource,
      );

  test('通过 third_party/jsf + 内置 bundle 完成设备注册与内联片源解析（支持指定清晰度）', () async {
    final adapter = _FakeAdapter((options) {
      final path = options.uri.path;
      if (path.contains('device_register')) {
        return _jsonResp({
          'code': 0,
          'device_id_str': '1234567890123456789',
          'install_id_str': '2234567890123456789',
        });
      }
      if (path.contains('preload/v1')) {
        return _jsonResp({
          'code': 0,
          'data': {
            '1004': {
              _sampleVideoId: {
                'video_model': jsonEncode({
                  'video_id': _sampleVideoId,
                  'video_list': {
                    'video_1': {
                      'codec_type': 'h264',
                      'definition': '1080p',
                      'vwidth': 1080,
                      'vheight': 1920,
                      'spade_a': _spade,
                      'main_url': 'https://v3.fqnovelvod.com/sample/1080p.mp4',
                    },
                    'video_2': {
                      'codec_type': 'h264',
                      'definition': '720p',
                      'vwidth': 720,
                      'vheight': 1280,
                      'spade_a': _spade,
                      'main_url': 'https://v3.fqnovelvod.com/sample/720p.mp4',
                    },
                  },
                }),
              },
            },
          },
        });
      }
      return ResponseBody.fromString('', 404);
    });
    final dio = Dio()..httpClientAdapter = adapter;
    final resolver = HongguoJsPlaybackResolver(
      dio: dio,
      bundleManager: createOfflineBundleManager(),
    );
    addTearDown(resolver.dispose);

    final autoSource = await resolver.resolve(
      _sampleVideoId,
      cancelToken: CancelToken(),
    );
    expect(autoSource.definition, '1080p');
    expect(autoSource.definitions, ['1080p', '720p']);
    expect(autoSource.codec, 'h264');
    expect(autoSource.keyHex.length, 32);
    expect(autoSource.url.host, 'v3.fqnovelvod.com');

    final hdSource = await resolver.resolve(
      _sampleVideoId,
      definition: '720p',
      cancelToken: CancelToken(),
    );
    expect(hdSource.definition, '720p');
    expect(hdSource.url.path, '/sample/720p.mp4');
  });

  test('主接口返回 fallback_api 时自动跟进并拒绝非白名单媒体域名', () async {
    var returnEvilMedia = false;
    final adapter = _FakeAdapter((options) {
      final path = options.uri.path;
      if (path.contains('device_register')) {
        return _jsonResp({
          'code': 0,
          'device_id_str': '1234567890123456789',
          'install_id_str': '2234567890123456789',
        });
      }
      if (path.contains('preload/v1')) {
        return _jsonResp({
          'code': 0,
          'data': {
            '1004': {
              _sampleVideoId: {
                'video_model': jsonEncode({
                  'video_id': _sampleVideoId,
                  'fallback_api':
                      'https://api5-normal-sinfonlineb.fqnovel.com/fallback/item',
                }),
              },
            },
          },
        });
      }
      if (path.contains('/fallback/item')) {
        return _jsonResp({
          'code': 0,
          'video_info': {
            'code': 0,
            'data': {
              'video_list': {
                'v1': {
                  'codec_type': 'hevc',
                  'definition': '1080p',
                  'vwidth': 1080,
                  'vheight': 1920,
                  'main_url': returnEvilMedia
                      ? 'https://evil.example.com/bad.mp4'
                      : 'https://v6.qznovelvod.com/fallback/1080p.mp4',
                },
              },
            },
          },
        });
      }
      return ResponseBody.fromString('', 404);
    });
    final dio = Dio()..httpClientAdapter = adapter;
    final resolver = HongguoJsPlaybackResolver(
      dio: dio,
      bundleManager: createOfflineBundleManager(),
    );
    addTearDown(resolver.dispose);

    final ok = await resolver.resolve(
      _sampleVideoId,
      cancelToken: CancelToken(),
    );
    expect(ok.url.host, 'v6.qznovelvod.com');
    expect(ok.codec, 'hevc');
    expect(ok.definition, '1080p');

    returnEvilMedia = true;
    await expectLater(
      resolver.resolve(_sampleVideoId, cancelToken: CancelToken()),
      throwsA(isA<ShortplayApiException>()),
    );
  });

  test('HongguoSignedMedia 优先走 JS 解析器，JS 异常且允许回退时切回 Dart 链路', () async {
    final adapter = _FakeAdapter((options) {
      final path = options.uri.path;
      if (path.contains('device_register')) {
        return _jsonResp({
          'code': 0,
          'device_id_str': '1234567890123456789',
          'install_id_str': '2234567890123456789',
        });
      }
      if (path.contains('multi_video_model/v1')) {
        return _jsonResp({
          'code': 0,
          'data': {
            'video_model_data': {
              _sampleVideoId: {
                'video_model': jsonEncode({
                  'video_id': _sampleVideoId,
                  'video_list': {
                    'video_1': {
                      'codec_type': 'h264',
                      'definition': '720p',
                      'vwidth': 720,
                      'vheight': 1280,
                      'encrypt': false,
                      'main_url': 'https://v3.fqnovelvod.com/dart-fallback.mp4',
                    },
                  },
                }),
              },
            },
          },
        });
      }
      return ResponseBody.fromString('', 404);
    });
    final dio = Dio()..httpClientAdapter = adapter;
    final brokenJsResolver = HongguoJsPlaybackResolver(
      dio: dio,
      bundleManager: createOfflineBundleManager(
        builtinSource: 'throw new Error("broken_bundle");',
      ),
    );
    final signedMedia = HongguoSignedMedia(
      dio: dio,
      jsResolver: brokenJsResolver,
      fallbackToDartOnJsError: true,
    );
    addTearDown(signedMedia.dispose);

    final res = await signedMedia.fetchAppPlayUrl(
      _sampleVideoId,
      cancelToken: CancelToken(),
    );
    expect(res.url.path, '/dart-fallback.mp4');
    expect(res.definition, '720p');
  });

  test(
    'M2 在线取流脱敏探针：third_party/jsf + 打包产物真实 resolve 1080p',
    () async {
      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 12),
          receiveTimeout: const Duration(seconds: 12),
          sendTimeout: const Duration(seconds: 12),
          followRedirects: false,
          validateStatus: (_) => true,
        ),
      );
      final resolver = HongguoJsPlaybackResolver(
        dio: dio,
        bundleManager: createOfflineBundleManager(),
        totalTimeout: const Duration(seconds: 30),
      );
      addTearDown(() {
        resolver.dispose();
        dio.close(force: true);
      });

      final source = await resolver.resolve(
        _sampleVideoId,
        cancelToken: CancelToken(),
      );
      final keyFormatValid =
          source.keyHex.isEmpty ||
          RegExp(r'^[0-9a-f]{32}$').hasMatch(source.keyHex);

      // 严格脱敏输出：仅 host + <hash>/<ts> 粒度，keyHex 仅长度与布尔格式校验
      // ignore: avoid_print
      print(
        'LIVE_PROBE_OK url=${_redactMediaUrl(source.url)} '
        'keyHexPresent=${source.keyHex.isNotEmpty} '
        'keyHexLen=${source.keyHex.length} keyHexValid=$keyFormatValid '
        'codec=${source.codec} definition=${source.definition} '
        'definitions=${source.definitions}',
      );

      expect(source.url.scheme, 'https');
      expect(keyFormatValid, isTrue);
      expect(source.codec, isNotEmpty);
      expect(source.definitions, isNotEmpty);
    },
    skip: !_runLive
        ? '需传 --dart-define=RUN_SHORTPLAY_JS_LIVE_PROBE=true 显式运行在线探针'
        : false,
    timeout: const Timeout(Duration(seconds: 60)),
  );
}
