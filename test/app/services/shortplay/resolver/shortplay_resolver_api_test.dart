// 裁剪版 ResolverShortplayApi 完整行为测试：
// - 开关关/base_url 缺失零请求；
// - resolve/resolveQuality 回落、503 busy 退避重试、分级熔断冷却与恢复；
// - episodes/fetchEpisodeDirectory 独立开关、200 空列表不回落、404/503/超时回落；
// - 非数字 ID 守卫（resolve 与 episodes 零请求且不计熔断）；
// - 弹幕/目录/搜索/分享透传 inner（弹幕保留 zhenhe 暂不可用桩）；
// - 全链路日志脱敏。

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/services/shortplay/resolver/shortplay_resolver_api.dart';
import 'package:zhenhe/app/services/shortplay/resolver/shortplay_resolver_client.dart';
import 'package:zhenhe/app/services/shortplay/resolver/shortplay_resolver_config.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api.dart';

import 'resolver_test_support.dart';

typedef _LogEntry = (ShortplayResolverFailureLevel, String);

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

  ({
    ResolverShortplayApi api,
    FakeShortplayInner inner,
    ShortplayResolverConfig config,
    List<_LogEntry> logs,
    List<String> configLogs,
  })
  buildHarness({
    bool enabled = true,
    bool episodesEnabled = false,
    String? baseUrl,
    bool omitBaseUrl = false,
    int timeoutMs = 15000,
    Duration budget = const Duration(seconds: 8),
    Duration cooldown = const Duration(minutes: 5),
    DateTime Function()? now,
  }) {
    final logs = <_LogEntry>[];
    final configLogs = <String>[];
    final inner = FakeShortplayInner();
    final config = ShortplayResolverConfig(log: configLogs.add)
      ..applyRemoteConfig(<String, dynamic>{
        ShortplayResolverConfig.enabledField: enabled,
        if (!omitBaseUrl)
          ShortplayResolverConfig.baseUrlField: baseUrl ?? server.baseUrl,
        ShortplayResolverConfig.timeoutMsField: timeoutMs,
        ShortplayResolverConfig.episodesEnabledField: episodesEnabled,
      });
    final api = ResolverShortplayApi(
      inner: inner,
      config: config,
      client: ShortplayResolverClient(
        dio: dio,
        config: config,
        budget: budget,
        anonKey: testFakeAnonKey,
      ),
      cooldown: cooldown,
      now: now,
      log: (level, message) => logs.add((level, message)),
    );
    return (
      api: api,
      inner: inner,
      config: config,
      logs: logs,
      configLogs: configLogs,
    );
  }

  void assertLogsSanitized(List<_LogEntry> logs) {
    for (final entry in logs) {
      final msg = entry.$2;
      expect(msg, isNot(contains('http://')), reason: msg);
      expect(msg, isNot(contains('https://')), reason: msg);
      expect(msg, isNot(contains(testKeyHex)), reason: msg);
      expect(msg, isNot(contains(testFakeAnonKey)), reason: msg);
      expect(msg, isNot(contains('Bearer')), reason: msg);
      expect(msg, isNot(contains('service_secret')), reason: msg);
      expect(msg, isNot(contains('inner_secret')), reason: msg);
    }
  }

  group('开关关闭与配置缺失守卫', () {
    test('开关关闭时 resolve 零请求、零连接；打开后正向对照收到请求', () async {
      final h = buildHarness(enabled: false);

      final offSource = await h.api.resolve(
        testEpisode,
        cancelToken: CancelToken(),
      );
      expect(offSource.url, h.inner.source.url);
      expect(h.inner.calls, const <String>['resolve:$testVideoId']);
      expect(server.requestCount, 0);
      expect(server.connectionCount, 0);

      h.config.applyRemoteConfig(<String, dynamic>{
        ShortplayResolverConfig.enabledField: true,
        ShortplayResolverConfig.baseUrlField: server.baseUrl,
      });
      final onSource = await h.api.resolve(
        testEpisode,
        cancelToken: CancelToken(),
      );
      expect(server.requestCount, 1);
      expect(onSource.url.path, '/1080.mp4');
      assertLogsSanitized(h.logs);
    });

    test('开启但 base_url 缺失：零请求、只记一次 warn、回落 inner', () async {
      final h = buildHarness(enabled: true, omitBaseUrl: true);

      final first = await h.api.resolve(
        testEpisode,
        cancelToken: CancelToken(),
      );
      final second = await h.api.resolve(
        testEpisode,
        cancelToken: CancelToken(),
      );

      expect(first.url, h.inner.source.url);
      expect(second.url, h.inner.source.url);
      expect(server.requestCount, 0);
      expect(server.connectionCount, 0);
      expect(h.configLogs, hasLength(1));
      expect(h.configLogs.single, contains('base_url'));
    });
  });

  group('非数字 ID 守卫', () {
    test(
      'resolve / resolveQuality 遇到非纯数字 series_id 或 episode_id 时零请求且不计熔断',
      () async {
        final badEpisodes = <ShortplayEpisode>[
          const ShortplayEpisode(
            seriesId: 'abc',
            videoId: testVideoId,
            index: 0,
            title: '第1集',
          ),
          const ShortplayEpisode(
            seriesId: '123',
            videoId: testVideoId,
            index: 0,
            title: '第1集',
          ),
          const ShortplayEpisode(
            seriesId: testSeriesId,
            videoId: 'vid_999',
            index: 0,
            title: '第1集',
          ),
          const ShortplayEpisode(
            seriesId: testSeriesId,
            videoId: '',
            index: 0,
            title: '第1集',
          ),
        ];

        final h = buildHarness();
        for (final bad in badEpisodes) {
          final s1 = await h.api.resolve(bad, cancelToken: CancelToken());
          final s2 = await h.api.resolveQuality(
            bad,
            definition: '720p',
            cancelToken: CancelToken(),
          );
          expect(s1.url, h.inner.source.url);
          expect(s2.url, h.inner.source.url);
        }

        expect(server.requestCount, 0);
        expect(server.connectionCount, 0);
        for (final entry in h.logs) {
          expect(entry.$2, isNot(contains('abc')));
          expect(entry.$2, isNot(contains('vid_999')));
        }

        // 连续 8 次非数字 ID 不应触发熔断：合法纯数字 ID 仍正常走 resolver。
        final valid = await h.api.resolve(
          testEpisode,
          cancelToken: CancelToken(),
        );
        expect(server.requestCount, 1);
        expect(valid.url.path, '/1080.mp4');
        assertLogsSanitized(h.logs);
      },
    );

    test(
      'episodes / fetchEpisodeDirectory 遇到非纯数字 series_id 时零请求且日志不含具体 id',
      () async {
        final h = buildHarness(episodesEnabled: true);
        for (final badId in const <String>['abc', '123', '1234abc', '']) {
          final list = await h.api.fetchEpisodes(
            badId,
            cancelToken: CancelToken(),
          );
          final dir = await h.api.fetchEpisodeDirectory(
            badId,
            cancelToken: CancelToken(),
          );
          expect(list.single.videoId, testVideoId);
          expect(dir.episodes.single.videoId, testVideoId);
        }
        expect(server.requestCount, 0);
        expect(server.connectionCount, 0);
        for (final entry in h.logs) {
          expect(entry.$2, contains('格式不符'));
          expect(entry.$2, isNot(contains('abc')));
          expect(entry.$2, isNot(contains('1234abc')));
        }
        assertLogsSanitized(h.logs);
      },
    );
  });

  group('resolve 回落、503 busy 退避重试与熔断冷却', () {
    test('400/401 记 error 回落，404/502/503/空流/超时记 warn 回落', () async {
      for (final status in const <int>[400, 401]) {
        server.handler = (req, s) =>
            s.respond(req, status, const <String, dynamic>{'error': 'bad'});
        final h = buildHarness();
        final src = await h.api.resolve(
          testEpisode,
          cancelToken: CancelToken(),
        );
        expect(src.url, h.inner.source.url, reason: 'status=$status');
        expect(
          h.logs.where((e) => e.$1 == ShortplayResolverFailureLevel.error),
          hasLength(1),
        );
        assertLogsSanitized(h.logs);
      }

      for (final status in const <int>[404, 502, 503]) {
        server.handler = (req, s) => s.respond(
          req,
          status,
          const <String, dynamic>{'error': 'upstream_failed'},
        );
        final h = buildHarness();
        final src = await h.api.resolve(
          testEpisode,
          cancelToken: CancelToken(),
        );
        expect(src.url, h.inner.source.url, reason: 'status=$status');
        expect(
          h.logs.where((e) => e.$1 == ShortplayResolverFailureLevel.warn),
          hasLength(1),
        );
        assertLogsSanitized(h.logs);
      }

      // 空流回落。
      server.handler = (req, s) =>
          s.respond(req, 200, resolverResponse(streams: const []));
      final emptyH = buildHarness();
      final emptySrc = await emptyH.api.resolve(
        testEpisode,
        cancelToken: CancelToken(),
      );
      expect(emptySrc.url, emptyH.inner.source.url);
      assertLogsSanitized(emptyH.logs);

      // 超时回落。
      server.handler = (req, s) => s.respond(
        req,
        200,
        resolverResponse(),
        delay: const Duration(seconds: 3),
      );
      final timeoutH = buildHarness(timeoutMs: 200);
      final watch = Stopwatch()..start();
      final timeoutSrc = await timeoutH.api.resolve(
        testEpisode,
        cancelToken: CancelToken(),
      );
      watch.stop();
      expect(timeoutSrc.url, timeoutH.inner.source.url);
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
      assertLogsSanitized(timeoutH.logs);
    });

    test('503 busy 退避 200ms 重试一次：第二次成功则返回服务端结果；两次都忙只计 1 次失败', () async {
      var attempt = 0;
      server.handler = (req, s) {
        attempt++;
        if (attempt == 1) {
          return s.respond(req, 503, const <String, dynamic>{'error': 'busy'});
        }
        return s.respond(req, 200, resolverResponse());
      };

      final h = buildHarness();
      final ok = await h.api.resolve(testEpisode, cancelToken: CancelToken());
      expect(ok.url.path, '/1080.mp4');
      expect(server.requestCount, 2);
      expect(h.inner.calls, isEmpty);

      // 连续两次都返回 503 busy：每次 resolve 会打 2 个请求，但只算 1 次失败；
      // 因此第 1、2 次 resolve 不会进入冷却，第 3 次才进入冷却，第 4 次零请求。
      server.requests.clear();
      server.handler = (req, s) =>
          s.respond(req, 503, const <String, dynamic>{'error': 'busy'});

      final h2 = buildHarness();
      await h2.api.resolve(testEpisode, cancelToken: CancelToken());
      await h2.api.resolve(testEpisode, cancelToken: CancelToken());
      expect(server.requestCount, 4, reason: '前 2 次各重试一次，尚未触发 3 次阈值');
      await h2.api.resolve(testEpisode, cancelToken: CancelToken());
      expect(server.requestCount, 6, reason: '第 3 次触发冷却');
      await h2.api.resolve(testEpisode, cancelToken: CancelToken());
      expect(server.requestCount, 6, reason: '冷却中第 4 次必须零请求');
      assertLogsSanitized(h2.logs);
    });

    test('503 busy 但总预算不足 200ms 时不重试，直接回落', () async {
      server.handler = (req, s) =>
          s.respond(req, 503, const <String, dynamic>{'error': 'busy'});
      final h = buildHarness(budget: const Duration(milliseconds: 180));

      final src = await h.api.resolve(testEpisode, cancelToken: CancelToken());
      expect(src.url, h.inner.source.url);
      expect(server.requestCount, 1);
    });

    test('400/401 连续 2 次冷却、其余连续 3 次冷却、两类独立计数，到期后半开恢复', () async {
      var clock = DateTime.utc(2026, 12, 15, 10, 0, 0);
      final h = buildHarness(
        now: () => clock,
        cooldown: const Duration(minutes: 5),
      );

      // 1 次 401 + 2 次 502：两类独立计数，均未到阈值。
      server.handler = (req, s) =>
          s.respond(req, 401, const <String, dynamic>{'error': 'unauthorized'});
      await h.api.resolve(testEpisode, cancelToken: CancelToken());
      server.handler = (req, s) =>
          s.respond(req, 502, const <String, dynamic>{'error': 'upstream'});
      await h.api.resolve(testEpisode, cancelToken: CancelToken());
      await h.api.resolve(testEpisode, cancelToken: CancelToken());
      expect(server.requestCount, 3);

      // 第 2 次 401 触发严重错误冷却。
      server.handler = (req, s) =>
          s.respond(req, 401, const <String, dynamic>{'error': 'unauthorized'});
      await h.api.resolve(testEpisode, cancelToken: CancelToken());
      expect(server.requestCount, 4);

      // 冷却期内零请求。
      clock = clock.add(const Duration(minutes: 4, seconds: 59));
      await h.api.resolve(testEpisode, cancelToken: CancelToken());
      expect(server.requestCount, 4, reason: '冷却期内不应再打服务端');

      // 冷却到期：半开重试，若首次仍失败从 1 重新计（不立刻再次冷却）。
      clock = clock.add(const Duration(seconds: 2));
      server.handler = (req, s) =>
          s.respond(req, 502, const <String, dynamic>{'error': 'upstream'});
      await h.api.resolve(testEpisode, cancelToken: CancelToken());
      expect(server.requestCount, 5);

      // 服务端恢复 200：半开探测成功并清零。
      server.handler = (req, s) => s.respond(req, 200, resolverResponse());
      final recovered = await h.api.resolve(
        testEpisode,
        cancelToken: CancelToken(),
      );
      expect(server.requestCount, 6);
      expect(recovered.url.path, '/1080.mp4');
      assertLogsSanitized(h.logs);
    });

    test('resolveQuality 指定清晰度走服务端并在失败时回落 inner.resolveQuality', () async {
      final h = buildHarness();
      final ok = await h.api.resolveQuality(
        testEpisode,
        definition: '720p',
        cancelToken: CancelToken(),
      );
      expect(ok.definition, '720p');
      expect(ok.url.path, '/720.mp4');

      server.handler = (req, s) =>
          s.respond(req, 502, const <String, dynamic>{'error': 'fail'});
      final fb = await h.api.resolveQuality(
        testEpisode,
        definition: '480p',
        cancelToken: CancelToken(),
      );
      expect(fb.url, h.inner.source.url);
      expect(h.inner.calls, const <String>['resolveQuality:$testVideoId:480p']);
    });

    test('调用方 CancelToken 取消时直接上抛且不回落', () async {
      final h = buildHarness();
      final token = CancelToken()..cancel('user_cancelled');
      await expectLater(
        h.api.resolve(testEpisode, cancelToken: token),
        throwsA(isA<DioException>()),
      );
      expect(server.requestCount, 0);
      expect(h.inner.calls, isEmpty);
    });
  });

  group('episodes / fetchEpisodeDirectory 独立开关与回落语义', () {
    test('默认关闭或总开关关闭时零请求直通 inner', () async {
      final hOff = buildHarness(enabled: true, episodesEnabled: false);
      await hOff.api.fetchEpisodes(testSeriesId, cancelToken: CancelToken());
      await hOff.api.fetchEpisodeDirectory(
        testSeriesId,
        cancelToken: CancelToken(),
      );
      expect(server.requestCount, 0);
      expect(hOff.inner.calls, const <String>[
        'fetchEpisodes:$testSeriesId',
        'fetchEpisodeDirectory:$testSeriesId',
      ]);

      final hMasterOff = buildHarness(enabled: false, episodesEnabled: true);
      await hMasterOff.api.fetchEpisodes(
        testSeriesId,
        cancelToken: CancelToken(),
      );
      expect(server.requestCount, 0);
      expect(hMasterOff.inner.calls, const <String>[
        'fetchEpisodes:$testSeriesId',
      ]);
    });

    test(
      '200 空列表（total==0）不回落 inner，fetchEpisodes 与 fetchEpisodeDirectory 一致',
      () async {
        server.handler = (req, s) => s.respond(
          req,
          200,
          episodesJson(episodes: const <Map<String, dynamic>>[], total: 0),
        );
        final h = buildHarness(episodesEnabled: true);

        final list = await h.api.fetchEpisodes(
          testSeriesId,
          cancelToken: CancelToken(),
        );
        final dir = await h.api.fetchEpisodeDirectory(
          testSeriesId,
          cancelToken: CancelToken(),
        );

        expect(list, isEmpty);
        expect(dir.episodes, isEmpty);
        expect(h.inner.calls, isEmpty, reason: 'HTTP 200 空列表禁止回落 inner');
        expect(server.requestCount, 2);
        assertLogsSanitized(h.logs);
      },
    );

    test('404 / 503 / 超时 / total 不一致均回落 inner', () async {
      for (final status in const <int>[404, 503, 502, 400, 401]) {
        server.requests.clear();
        server.handler = (req, s) =>
            s.respond(req, status, const <String, dynamic>{'error': 'err'});
        final h = buildHarness(episodesEnabled: true);
        final list = await h.api.fetchEpisodes(
          testSeriesId,
          cancelToken: CancelToken(),
        );
        expect(list.single.videoId, testVideoId, reason: 'status=$status');
        expect(h.inner.calls, const <String>['fetchEpisodes:$testSeriesId']);
        expect(server.requestCount, 1);
        assertLogsSanitized(h.logs);
      }

      // 超时回落。
      server.requests.clear();
      server.handler = (req, s) => s.respond(
        req,
        200,
        episodesJson(episodes: <Map<String, dynamic>>[episodeJson('9001', 1)]),
        delay: const Duration(seconds: 3),
      );
      final hTimeout = buildHarness(episodesEnabled: true, timeoutMs: 200);
      final watch = Stopwatch()..start();
      final timeoutList = await hTimeout.api.fetchEpisodes(
        testSeriesId,
        cancelToken: CancelToken(),
      );
      watch.stop();
      expect(timeoutList.single.videoId, testVideoId);
      expect(hTimeout.inner.calls, const <String>[
        'fetchEpisodes:$testSeriesId',
      ]);
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
      assertLogsSanitized(hTimeout.logs);

      // total 不一致回落，且 warn 带 seriesId、不含标题。
      server.requests.clear();
      server.handler = (req, s) => s.respond(
        req,
        200,
        episodesJson(
          seriesId: testSeriesId,
          title: '机密标题不应进日志',
          episodes: <Map<String, dynamic>>[episodeJson('9001', 1)],
          total: 5,
        ),
      );
      final hMismatch = buildHarness(episodesEnabled: true);
      final mismatchDir = await hMismatch.api.fetchEpisodeDirectory(
        testSeriesId,
        cancelToken: CancelToken(),
      );
      expect(mismatchDir.episodes.single.videoId, testVideoId);
      expect(hMismatch.inner.calls, const <String>[
        'fetchEpisodeDirectory:$testSeriesId',
      ]);
      final warns = hMismatch.logs
          .where((e) => e.$1 == ShortplayResolverFailureLevel.warn)
          .toList();
      expect(warns, hasLength(1));
      expect(warns.single.$2, contains(testSeriesId));
      expect(warns.single.$2, isNot(contains('机密标题不应进日志')));
      assertLogsSanitized(hMismatch.logs);
    });
  });

  group('非一期能力直通 inner 与资源释放', () {
    test('目录、搜索、分享及弹幕（保留暂不可用桩）均直通 inner 且对 resolver 零请求', () async {
      final h = buildHarness(episodesEnabled: true);

      await h.api.fetchSeries(cancelToken: CancelToken());
      await h.api.fetchCatalog(
        category: ShortplayCategory.recommend,
        audience: ShortplayAudience.all,
        cancelToken: CancelToken(),
      );
      await h.api.searchSeries('甜宠', offset: 10, cancelToken: CancelToken());
      await h.api.fetchShareInfo('分享文本', cancelToken: CancelToken());
      await expectLater(
        h.api.fetchDanmaku(
          episodeId: testVideoId,
          seriesId: testSeriesId,
          durationMs: 60000,
          cancelToken: CancelToken(),
        ),
        throwsA(
          isA<ShortplayApiException>().having(
            (e) => e.message,
            'message',
            '弹幕暂不可用',
          ),
        ),
      );

      expect(server.requestCount, 0);
      expect(server.connectionCount, 0);
      expect(h.inner.calls, const <String>[
        'fetchSeries',
        'fetchCatalog',
        'searchSeries:甜宠:10',
        'fetchShareInfo',
        'fetchDanmaku:$testVideoId',
      ]);
    });

    test('dispose 幂等并同时释放 inner，销毁后调用抛异常', () async {
      final h = buildHarness();
      h.api.dispose();
      h.api.dispose();
      expect(h.inner.disposed, isTrue);

      await expectLater(
        h.api.resolve(testEpisode, cancelToken: CancelToken()),
        throwsA(isA<ShortplayApiException>()),
      );
    });
  });
}
