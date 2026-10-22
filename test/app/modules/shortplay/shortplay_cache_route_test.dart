import 'dart:io';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/data/shortplay/shortplay_playback_record.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_player_route_controller.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_cache_service.dart';
import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

class NoNetwork implements ShortplayApi {
  int calls = 0;
  @override
  Future<List<ShortplaySeries>> fetchSeries({
    required CancelToken cancelToken,
  }) async {
    calls++;
    throw StateError('离线不得联网');
  }

  @override
  Future<List<ShortplayEpisode>> fetchEpisodes(
    String id, {
    required CancelToken cancelToken,
  }) async {
    calls++;
    throw StateError('离线不得联网');
  }

  @override
  Future<ShortplayMediaSource> resolve(
    ShortplayEpisode episode, {
    required CancelToken cancelToken,
  }) async {
    calls++;
    throw StateError('离线不得联网');
  }

  @override
  void dispose() {}
}

class NoNativeProbe extends MethodChannelShortplayNative {
  int calls = 0;
  @override
  Future<NativeCapabilities> probe() async {
    calls++;
    throw StateError('离线不检查解密库');
  }
}

class NoReader implements ShortplayDownloadReader {
  @override
  Future<int> open({
    required String requestId,
    required String url,
    required String keyHex,
  }) async => throw StateError('不得下载');
  @override
  Future<Uint8List> read({
    required String requestId,
    required int offset,
    required int length,
  }) async => throw StateError('不得下载');
  @override
  Future<void> close(String requestId) async {}
}

class OfflineRoute extends ShortplayPlayerRouteController {
  OfflineRoute({
    required super.series,
    required super.request,
    required super.cache,
    required super.api,
    required super.native,
  });
  int? selected;
  @override
  Future<void> selectEpisode(int index, {int initialPositionMs = 0}) async {
    selected = index;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('缓存路由保留完整真实目录且首次进入不调用目录解析自检', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final dir = await Directory.systemTemp.createTemp('zhenhe_offline_route_');
    final cache = ShortplayCacheService(
      directory: dir,
      reader: NoReader(),
      resolve: (e, d, c) => throw StateError('不得联网'),
    );
    await cache.initialize();
    const series = ShortplaySeries(id: 'series', title: '真实剧名');
    const episodes = [
      ShortplayEpisode(
        seriesId: 'series',
        videoId: 'first',
        index: 0,
        title: '一',
      ),
      ShortplayEpisode(
        seriesId: 'series',
        videoId: 'second',
        index: 1,
        title: '二',
      ),
    ];
    cache.jobs.add(
      ShortplayCacheJob(
        series: series,
        directory: episodes,
        episode: episodes.last,
        definition: '720p',
      )..state = ShortplayCacheState.complete,
    );
    final api = NoNetwork(), native = NoNativeProbe();
    final route = OfflineRoute(
      series: series,
      request: const ShortplayPlayerRequest(
        series: series,
        episodeId: 'second',
        offlineOnly: true,
      ),
      cache: cache,
      api: api,
      native: native,
    );
    try {
      await route.open();
      expect(route.episodes, episodes);
      expect(route.selected, 1);
      expect(route.canRequest, isTrue);
      expect(route.nativeReady.value, isFalse);
      expect(api.calls, 0);
      expect(native.calls, 0);
      expect(route.canPlayEpisode(0), isFalse);
      expect(route.canPlayEpisode(1), isTrue);
    } finally {
      await route.close();
      await cache.shutdown();
      await dir.delete(recursive: true);
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
