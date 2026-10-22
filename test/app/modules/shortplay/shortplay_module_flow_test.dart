import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'dart:io';
import 'package:zhenhe/app/data/shortplay/shortplay_playback_record.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_player_route_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_search_controller.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_cache_service.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_library_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'shortplay_storage_fixture.dart';
import 'controllers/shortplay_dual_player_route_test.dart' show MultiPlayer;
import 'controllers/shortplay_prewarm_route_test.dart' show settle;
import '../../services/shortplay/shortplay_prewarm_service_test.dart'
    show Bridge;
import 'shortplay_search_history_view_test.dart' show ImmediateSearch;
import 'controllers/shortplay_cache_first_test.dart'
    show CacheApi, LocalPlayer, series, episodes, media;
import 'controllers/shortplay_player_route_controller_test.dart' show Probe;
import 'controllers/shortplay_interaction_controller_test.dart'
    show FakeEnvironment;
import '../../services/shortplay/shortplay_cache_service_test.dart' show Reader;

class FlowRoute extends ShortplayPlayerRouteController {
  FlowRoute({
    required super.library,
    required super.cache,
    required super.api,
    super.request,
    super.prewarmNative,
  }) : super(series: series, native: Probe(), environment: FakeEnvironment());
  @override
  void onReady() {}
}

class LocalMultiPlayer extends MultiPlayer implements ShortplayLocalPlayback {
  @override
  Future<NativePlaybackHandle> createLocal({
    required String requestId,
    required int generation,
    required String path,
  }) => create(
    requestId: requestId,
    generation: generation,
    url: 'local',
    keyHex: '',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('本地当前集交接在线预备下一集后，删除旧缓存不能停止新集', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final storage = ShortplayStorageFixture();
    await storage.open();
    final cache = ShortplayCacheService(
      directory: Directory('${storage.root.path}/cache'),
      reader: Reader(),
      resolve: (e, d, c) async => media(d),
    );
    await cache.initialize();
    await cache.enqueue(series, episodes, [episodes.first], '720p');
    await cache.waitIdle();
    final native = LocalMultiPlayer(), bridge = Bridge();
    final route = FlowRoute(
      library: storage.library,
      cache: cache,
      api: CacheApi(),
      prewarmNative: bridge,
    );
    route.onInit();
    route.playback.value = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    bridge.changes.add(ShortplayNetwork.wifi);
    try {
      await route.open();
      await settle();
      expect(route.playback.value!.source.value!.isLocal, true);
      final prepared = route.prepared.preview.value;
      expect(prepared, isNotNull);
      await route.selectEpisode(1);
      expect(identical(route.playback.value, prepared), true);
      await cache.remove(cache.jobs.single.id);
      expect(route.playback.value!.playing.value, true);
      expect(route.playback.value!.renderEpisodeId.value, 'two');
    } finally {
      await route.close();
      route.onClose();
      await cache.shutdown();
      await native.stream.close();
      await bridge.changes.close();
      await storage.close();
      debugDefaultTargetPlatformOverride = null;
    }
  });
  test('搜索→播放→切集→缓存→重启→离线续播拖拽→删除，使用真实本地服务串通', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final storage = ShortplayStorageFixture();
    await storage.open();
    final dir = Directory('${storage.root.path}/downloads');
    final api = CacheApi();
    ShortplayCacheService makeCache() => ShortplayCacheService(
      directory: dir,
      reader: Reader(),
      resolve: (e, d, c) async => media(d),
    );
    var cache = makeCache();
    await cache.initialize();
    final search = ShortplaySearchController(
      library: storage.library,
      api: ImmediateSearch(),
    )..onInit();
    final native = LocalPlayer();
    var route = FlowRoute(library: storage.library, cache: cache, api: api);
    void init() {
      route.onInit();
      route.playback.value = ShortplayPlaybackController(
        native: native,
        acquire: () async => true,
        release: () async {},
        awake: (_) async {},
      );
    }

    init();
    try {
      await search.search('目标剧');
      expect(search.items.single.id, series.id);
      expect(storage.library.searchHistory, ['目标剧']);
      await route.open();
      expect(route.playback.value!.playing.value, true);
      await route.selectEpisode(1);
      native.event('progress', {'positionMs': 23000, 'durationMs': 68000});
      await route.flushPlaybackRecord();
      await cache.enqueue(series, episodes, episodes, '720p');
      // 播放优先级会暂停下载，离开页面后队列继续。
      await route.close();
      route.onClose();
      await cache.waitIdle();
      expect(
        cache.jobs.every((j) => j.state == ShortplayCacheState.complete),
        true,
      );
      await cache.shutdown();
      storage.library.onClose();
      storage.library = ShortplayLibraryService(
        storage: storage.box,
        identity: () => null,
        historyEnabled: () => true,
      );
      cache = makeCache();
      await cache.initialize();
      expect(cache.jobs, hasLength(2));
      final record = storage.library.records.single;
      expect(record.episodeId, 'two');
      expect(record.positionMs, 23000);
      final networkCalls = api.resolved.length;
      final directoryCalls = api.directories;
      api.failDirectory = true;
      route = FlowRoute(
        library: storage.library,
        cache: cache,
        api: api,
        request: ShortplayPlayerRequest(
          series: series,
          resumeRecord: record,
          offlineOnly: true,
        ),
      );
      init();
      await route.open();
      expect(route.playback.value!.source.value!.isLocal, true);
      expect(native.seekPosition, 23000);
      await route.selectEpisode(0);
      await route.playback.value!.seek(const Duration(seconds: 12));
      expect(native.seekPosition, 12000);
      expect(api.resolved.length, networkCalls);
      expect(api.directories, directoryCalls);
      await storage.library.deleteRecord('s');
      final current = cache.jobs.firstWhere((j) => j.episode.videoId == 'one');
      await cache.remove(current.id);
      expect(route.playback.value!.hasSession, false);
      await route.close();
      expect(storage.library.records, isEmpty);
    } finally {
      await route.close();
      route.onClose();
      search.onClose();
      await cache.shutdown();
      await native.stream.close();
      await storage.close();
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
