import 'dart:async';
import 'dart:io';

import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_shortplay_api.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_cache_service.dart';
import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

/// 真机探针：验证官网目录 → 分集 → 锁定集签名取流 → 原生首帧 → 预热 → 缓存。
///
/// 运行方式：
/// `fvm flutter test integration_test/hongguo_data_probe_test.dart -d <device>`
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('目录、锁定集解析、首帧、预热与缓存在真机可用', (tester) async {
    final api = HongguoShortplayApi(
      dio: Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 30),
        ),
      ),
    );
    addTearDown(api.dispose);

    final page = await api.fetchCatalog(
      category: ShortplayCategory.recommend,
      audience: ShortplayAudience.all,
      cancelToken: CancelToken(),
    );
    expect(page.items, isNotEmpty, reason: '推荐目录为空');
    final series = page.items.first;

    final directory = await api.fetchEpisodeDirectory(
      series.id,
      cancelToken: CancelToken(),
    );
    expect(directory.episodes, isNotEmpty, reason: '分集为空');
    // 最后一集通常超出官网免费预览范围，用来验证签名取流不受锁集限制。
    final locked = directory.episodes.last;
    debugPrint(
      '短剧探针：${series.title}（${series.id}）共 ${directory.episodes.length} 集，'
      '锁定集 ${locked.videoId}',
    );

    final source = await api.resolve(locked, cancelToken: CancelToken());
    expect(source.url.scheme, 'https');
    expect(source.keyHex, matches(r'^[0-9a-fA-F]{32}$'));
    expect(source.definition, isNotEmpty);
    expect(source.definitions, isNotEmpty);
    debugPrint(
      '短剧探针：锁定集解析成功 codec=${source.codec} '
      'definition=${source.definition} definitions=${source.definitions}',
    );

    final playback = MethodChannelShortplayPlayback();
    final events = <String>[];
    final firstFrame = Completer<String>();
    final requestId = 'probe-${DateTime.now().microsecondsSinceEpoch}';
    final subscription = playback.events.listen((event) {
      if (event.requestId != requestId) return;
      events.add(event.type);
      if (event.type == 'firstFrame' || event.type == 'error') {
        if (!firstFrame.isCompleted) firstFrame.complete(event.type);
      }
    });
    addTearDown(subscription.cancel);

    final handle = await playback.create(
      requestId: requestId,
      generation: 1,
      url: source.url.toString(),
      keyHex: source.keyHex,
    );
    addTearDown(() => playback.dispose(handle.playerId).catchError((_) {}));
    await playback.play(handle.playerId);
    final result = await firstFrame.future.timeout(
      const Duration(seconds: 45),
      onTimeout: () => 'timeout',
    );
    expect(result, 'firstFrame', reason: '原生播放事件：$events');

    if (directory.episodes.length > 1) {
      final next =
          directory.episodes[(locked.index + 1) % directory.episodes.length];
      final nextSource = await api.resolve(next, cancelToken: CancelToken());
      // 与 ShortplayPrewarmService 一致：预热必须使用隔离别名，避免共用 URL 所有者。
      final alias = nextSource.url.replace(
        fragment:
            'danbo-prewarm-probe-${DateTime.now().microsecondsSinceEpoch}',
      );
      final warm = await MethodChannelShortplayPrewarm().warm(
        requestId: 'warm-${DateTime.now().microsecondsSinceEpoch}',
        url: alias.toString(),
        keyHex: nextSource.keyHex,
        mode: 'data',
      );
      expect(warm, isTrue, reason: '下一集预热失败');
    }

    // 弹幕入口已关闭：数据源必须明确拒绝，不能用空页冒充可用。
    await expectLater(
      api.fetchDanmaku(
        episodeId: locked.videoId,
        seriesId: series.id,
        durationMs: 90000,
        cancelToken: CancelToken(),
      ),
      throwsA(isA<ShortplayApiException>()),
    );

    final share = await api.fetchShareInfo(
      '${series.title} ${series.id}',
      cancelToken: CancelToken(),
    );
    expect(share.videoId, series.id);

    // 缓存一集最小清晰度，验证真实下载、校验与离线地址。
    final root = await getApplicationSupportDirectory();
    final cache = ShortplayCacheService(
      directory: Directory(
        '${root.path}/hongguo_probe_cache_${DateTime.now().microsecondsSinceEpoch}',
      ),
      reader: MethodChannelShortplayDownloadReader(),
      resolve: (episode, definition, token) => api.resolveQuality(
        episode,
        definition: definition,
        cancelToken: token,
      ),
    );
    await cache.initialize();
    final cacheDefinition = source.definitions.contains('360p')
        ? '360p'
        : source.definitions.last;
    await cache.cacheEpisode(
      series,
      directory.episodes,
      locked,
      cacheDefinition,
    );
    final deadline = DateTime.now().add(const Duration(minutes: 6));
    ShortplayCacheJob? job;
    while (DateTime.now().isBefore(deadline)) {
      for (final candidate in cache.jobs) {
        if (candidate.episode.videoId == locked.videoId) {
          job = candidate;
          break;
        }
      }
      if (job?.state == ShortplayCacheState.complete ||
          job?.state == ShortplayCacheState.failed ||
          job?.state == ShortplayCacheState.invalid) {
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    expect(
      job?.state,
      ShortplayCacheState.complete,
      reason: '缓存状态：${job?.state} ${job?.message}',
    );
    final local = await cache.localSource(
      series.id,
      locked.videoId,
      definition: cacheDefinition,
    );
    expect(local.isLocal, isTrue);
    expect(local.url.scheme, 'file');
    debugPrint('短剧探针：缓存完成 ${local.url.path}');
  }, timeout: const Timeout(Duration(minutes: 12)));
}
