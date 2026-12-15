// 裁剪版 ShortplayResolverClient 合同解析、清晰度与编码选择、超时与脱敏测试。

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/services/shortplay/resolver/shortplay_resolver_client.dart';
import 'package:zhenhe/app/services/shortplay/resolver/shortplay_resolver_config.dart';

import 'resolver_test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  late TestResolverServer server;
  late Dio dio;

  setUp(() async {
    server = await TestResolverServer.start(
      (request, s) => s.respond(request, 200, resolverResponse()),
    );
    dio = Dio();
  });

  tearDown(() async {
    dio.close(force: true);
    await server.close();
  });

  ShortplayResolverConfig makeConfig({
    String? codecs,
    String? prefer,
    int timeoutMs = 15000,
  }) => ShortplayResolverConfig()
    ..applyRemoteConfig(<String, dynamic>{
      ShortplayResolverConfig.enabledField: true,
      ShortplayResolverConfig.baseUrlField: server.baseUrl,
      ShortplayResolverConfig.timeoutMsField: timeoutMs,
      if (codecs != null) ShortplayResolverConfig.codecsField: codecs,
      if (prefer != null) ShortplayResolverConfig.preferField: prefer,
    });

  ShortplayResolverClient makeClient({
    ShortplayResolverConfig? config,
    Duration budget = const Duration(seconds: 8),
  }) => ShortplayResolverClient(
    dio: dio,
    config: config ?? makeConfig(),
    budget: budget,
    anonKey: testFakeAnonKey,
  );

  group('POST /v1/shortplay/resolve 合同与清晰度选择', () {
    test('请求路径、请求体、鉴权头与默认 prefer=quality 选流排序', () async {
      final client = makeClient();
      final source = await client.resolve(
        testEpisode,
        cancelToken: CancelToken(),
      );

      final req = server.requests.single;
      expect(req.method, 'POST');
      expect(req.path, '/v1/shortplay/resolve');
      expect(req.body, <String, dynamic>{
        'series_id': testSeriesId,
        'episode_id': testVideoId,
        'prefer': '',
      });
      expect(req.headers['apikey'], testFakeAnonKey);
      expect(req.headers['authorization'], 'Bearer $testFakeAnonKey');

      // 默认 quality 策略：1080p hevc(h265) 优于 720p h264。
      expect(source.definition, '1080p');
      expect(source.codec, 'h265');
      expect(source.keyHex, testKeyHex);
      expect(source.url.path, '/1080.mp4');
      expect(source.definitions, const <String>['1080p', '720p', '480p']);
    });

    test('同清晰度内 prefer=quality 仍优先选 h264；prefer=compat 整体优先 h264', () async {
      server.handler = (request, s) => s.respond(
        request,
        200,
        resolverResponse(
          streams: <Map<String, dynamic>>[
            <String, dynamic>{
              'quality': '1080p',
              'codec': 'hevc',
              'url': 'https://cdn.example.com/1080_hevc.mp4',
              'key_hex': testKeyHex,
            },
            <String, dynamic>{
              'quality': '1080p',
              'codec': 'h264',
              'url': 'https://cdn.example.com/1080_h264.mp4',
              'key_hex': testKeyHex,
            },
            <String, dynamic>{
              'quality': '720p',
              'codec': 'h264',
              'url': 'https://cdn.example.com/720_h264.mp4',
              'key_hex': testKeyHex,
            },
          ],
        ),
      );

      final qualitySource = await makeClient().resolve(
        testEpisode,
        cancelToken: CancelToken(),
      );
      expect(qualitySource.definition, '1080p');
      expect(qualitySource.codec, 'h264');
      expect(qualitySource.url.path, '/1080_h264.mp4');

      // compat 模式下 h264 720p 优先于 hevc 1080p。
      server.handler = (request, s) => s.respond(
        request,
        200,
        resolverResponse(
          streams: <Map<String, dynamic>>[
            <String, dynamic>{
              'quality': '1080p',
              'codec': 'hevc',
              'url': 'https://cdn.example.com/1080_hevc.mp4',
              'key_hex': testKeyHex,
            },
            <String, dynamic>{
              'quality': '720p',
              'codec': 'h264',
              'url': 'https://cdn.example.com/720_h264.mp4',
              'key_hex': testKeyHex,
            },
          ],
        ),
      );

      final compatSource = await makeClient(
        config: makeConfig(prefer: 'compat'),
      ).resolve(testEpisode, cancelToken: CancelToken());
      expect(compatSource.definition, '720p');
      expect(compatSource.codec, 'h264');
    });

    test('指定 definition 时精确匹配，未命中回退白名单最优流', () async {
      final client = makeClient();

      final matched = await client.resolve(
        testEpisode,
        definition: '720P',
        cancelToken: CancelToken(),
      );
      expect(matched.definition, '720p');
      expect(matched.url.path, '/720.mp4');

      final fallback = await client.resolve(
        testEpisode,
        definition: '4K',
        cancelToken: CancelToken(),
      );
      expect(fallback.definition, '1080p');
    });

    test('编码白名单过滤 vvc/bytevc2；全部被过滤或空流抛异常', () async {
      server.handler = (request, s) => s.respond(
        request,
        200,
        resolverResponse(
          streams: <Map<String, dynamic>>[
            <String, dynamic>{
              'quality': '1080p',
              'codec': 'vvc',
              'url': 'https://cdn.example.com/vvc.mp4',
              'key_hex': testKeyHex,
            },
            <String, dynamic>{
              'quality': '720p',
              'codec': 'bytevc2',
              'url': 'https://cdn.example.com/bytevc2.mp4',
              'key_hex': testKeyHex,
            },
          ],
        ),
      );

      await expectLater(
        makeClient().resolve(testEpisode, cancelToken: CancelToken()),
        throwsA(
          isA<ShortplayResolverException>().having(
            (e) => e.message,
            'message',
            contains('无可用编码'),
          ),
        ),
      );

      // 空 streams 列表。
      server.handler = (request, s) =>
          s.respond(request, 200, resolverResponse(streams: const []));
      await expectLater(
        makeClient().resolve(testEpisode, cancelToken: CancelToken()),
        throwsA(
          isA<ShortplayResolverException>().having(
            (e) => e.message,
            'message',
            contains('没有可用播放地址'),
          ),
        ),
      );
    });
  });

  group('POST /v1/shortplay/episodes 合同解析', () {
    test('按返回顺序映射、1 基转 0 基、解析 series 标题、200 空列表返回空目录', () async {
      server.handler = (request, s) => s.respond(
        request,
        200,
        episodesJson(
          seriesId: testSeriesId,
          title: '短剧名',
          episodes: <Map<String, dynamic>>[
            episodeJson('9001', 1),
            episodeJson('9002', 2),
            episodeJson('9010', 10, title: '大结局'),
          ],
        ),
      );

      final dir = await makeClient().fetchEpisodeDirectory(
        testSeriesId,
        cancelToken: CancelToken(),
      );
      final req = server.requests.single;
      expect(req.path, '/v1/shortplay/episodes');
      expect(req.body, <String, dynamic>{'series_id': testSeriesId});
      expect(req.headers['apikey'], testFakeAnonKey);
      expect(req.headers['authorization'], 'Bearer $testFakeAnonKey');

      expect(dir.series?.title, '短剧名');
      expect(dir.series?.episodeCount, 3);
      expect(dir.episodes.map((e) => e.videoId), const <String>[
        '9001',
        '9002',
        '9010',
      ]);
      expect(dir.episodes.map((e) => e.index), const <int>[0, 1, 9]);
      expect(dir.episodes.map((e) => e.title), const <String>[
        '第1集',
        '第2集',
        '大结局',
      ]);

      // 200 + 空列表（total == 0）正常返回空。
      server.handler = (request, s) => s.respond(
        request,
        200,
        episodesJson(episodes: const <Map<String, dynamic>>[], total: 0),
      );
      final emptyDir = await makeClient().fetchEpisodeDirectory(
        testSeriesId,
        cancelToken: CancelToken(),
      );
      expect(emptyDir.episodes, isEmpty);
    });

    test('total 与 episodes 长度不一致或缺少 video_id 时抛解析异常', () async {
      server.handler = (request, s) => s.respond(
        request,
        200,
        episodesJson(
          episodes: <Map<String, dynamic>>[episodeJson('9001', 1)],
          total: 2,
        ),
      );
      await expectLater(
        makeClient().fetchEpisodes(testSeriesId, cancelToken: CancelToken()),
        throwsA(isA<ShortplayResolverException>()),
      );

      server.handler = (request, s) => s.respond(
        request,
        200,
        episodesJson(
          episodes: <Map<String, dynamic>>[episodeJson('', 1)],
          total: 1,
        ),
      );
      await expectLater(
        makeClient().fetchEpisodes(testSeriesId, cancelToken: CancelToken()),
        throwsA(isA<ShortplayResolverException>()),
      );
    });
  });

  group('超时预算与异常脱敏红线', () {
    test(
      'effectiveTimeout 取 min(config.timeoutMs, budget) 并在超时后抛脱敏异常',
      () async {
        final client = makeClient(
          config: makeConfig(timeoutMs: 15000),
          budget: const Duration(milliseconds: 250),
        );
        expect(client.effectiveTimeout, const Duration(milliseconds: 250));

        server.handler = (request, s) => s.respond(
          request,
          200,
          resolverResponse(),
          delay: const Duration(seconds: 3),
        );

        final watch = Stopwatch()..start();
        Object? caught;
        try {
          await client.resolve(testEpisode, cancelToken: CancelToken());
        } catch (error) {
          caught = error;
        }
        watch.stop();

        expect(caught, isA<ShortplayResolverException>());
        expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
        final text = caught.toString();
        expect(text, isNot(contains(server.baseUrl)));
        expect(text, isNot(contains(testFakeAnonKey)));
        expect(text, isNot(contains(testKeyHex)));
      },
    );

    test('异常消息绝不回显服务端夹带的播放 URL、key_hex、apikey 或 Authorization', () async {
      server
          .handler = (request, s) => s.respond(request, 502, <String, dynamic>{
        'error':
            'upstream https://cdn.example.com/1080.mp4?token=secret key_hex=$testKeyHex apikey=$testFakeAnonKey Authorization=Bearer',
      });

      Object? caught;
      try {
        await makeClient().resolve(testEpisode, cancelToken: CancelToken());
      } catch (error) {
        caught = error;
      }

      expect(caught, isA<ShortplayResolverException>());
      final text = caught.toString();
      expect(text, contains('502'));
      expect(text, isNot(contains('https://')));
      expect(text, isNot(contains('cdn.example.com')));
      expect(text, isNot(contains(testKeyHex)));
      expect(text, isNot(contains(testFakeAnonKey)));
      expect(text, isNot(contains('Authorization')));
      expect(text, isNot(contains('Bearer')));
    });

    test('网络断开错误也不暴露 base_url 或凭据', () async {
      final deadServer = await TestResolverServer.start();
      final deadUrl = deadServer.baseUrl;
      await deadServer.close();

      final cfg = ShortplayResolverConfig()
        ..applyRemoteConfig(<String, dynamic>{
          ShortplayResolverConfig.enabledField: true,
          ShortplayResolverConfig.baseUrlField: deadUrl,
          ShortplayResolverConfig.timeoutMsField: 1500,
        });
      final client = ShortplayResolverClient(
        dio: dio,
        config: cfg,
        anonKey: testFakeAnonKey,
      );

      Object? caught;
      try {
        await client.resolve(testEpisode, cancelToken: CancelToken());
      } catch (error) {
        caught = error;
      }

      expect(caught, isA<ShortplayResolverException>());
      final text = caught.toString();
      expect(text, isNot(contains(deadUrl)));
      expect(text, isNot(contains('127.0.0.1')));
      expect(text, isNot(contains(testFakeAnonKey)));
    });
  });
}
