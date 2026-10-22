import 'dart:async';
import 'dart:io';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/data/shortplay/shortplay_playback_record.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_player_route_controller.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_cache_service.dart';
import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import '../../../services/shortplay/shortplay_cache_service_test.dart'
    show Reader;
import 'shortplay_playback_controller_test.dart' show FakePlayer;
import 'shortplay_interaction_controller_test.dart' show FakeEnvironment;
import 'shortplay_player_route_controller_test.dart' show Probe;

const series = ShortplaySeries(id: 's', title: '本地优先剧');
const episodes = [
  ShortplayEpisode(seriesId: 's', videoId: 'one', index: 0, title: '一'),
  ShortplayEpisode(seriesId: 's', videoId: 'two', index: 1, title: '二'),
];
ShortplayMediaSource media(String definition) => ShortplayMediaSource(
  url: Uri.parse('https://fixture.invalid/$definition'),
  keyHex: '0' * 32,
  codec: 'h264',
  definition: definition,
  definitions: const ['1080p', '720p', '540p'],
);

class CacheApi implements ShortplayApi, ShortplayQualityApi {
  List<ShortplayEpisode> items = episodes;
  final resolved = <String>[];
  int directories = 0;
  bool failDirectory = false;
  String? failQuality;
  Completer<ShortplayMediaSource>? pendingMetadata;
  @override
  Future<List<ShortplaySeries>> fetchSeries({
    required CancelToken cancelToken,
  }) async => [];
  @override
  Future<List<ShortplayEpisode>> fetchEpisodes(
    String id, {
    required CancelToken cancelToken,
  }) async {
    directories++;
    if (failDirectory) throw const ShortplayApiException('目录断网');
    return items;
  }

  @override
  Future<ShortplayMediaSource> resolve(
    ShortplayEpisode e, {
    required CancelToken cancelToken,
  }) async {
    resolved.add(e.videoId);
    return pendingMetadata?.future ?? media('720p');
  }

  @override
  Future<ShortplayMediaSource> resolveQuality(
    ShortplayEpisode e, {
    required String definition,
    required CancelToken cancelToken,
  }) async {
    resolved.add('${e.videoId}:$definition');
    if (failQuality == definition) throw const ShortplayApiException('档位失败');
    return media(definition);
  }

  @override
  void dispose() {}
}

class LocalPlayer extends FakePlayer implements ShortplayLocalPlayback {
  final paths = <String>[];
  @override
  Future<NativePlaybackHandle> createLocal({
    required String requestId,
    required int generation,
    required String path,
  }) async {
    paths.add(path);
    return super.create(
      requestId: requestId,
      generation: generation,
      url: 'file',
      keyHex: '',
    );
  }
}

class CachingRoute extends ShortplayPlayerRouteController {
  CachingRoute({
    required super.cache,
    required super.api,
    required super.native,
    super.request,
    ShortplaySeries selectedSeries = series,
  }) : super(series: selectedSeries, environment: FakeEnvironment());
  @override
  void onReady() {}
}

class DelayedCache extends ShortplayCacheService {
  DelayedCache(Directory dir)
    : super(
        directory: dir,
        reader: Reader(),
        resolve: (e, d, c) async => media(d),
      );
  Completer<void>? gate;
  final started = Completer<void>();
  @override
  Future<ShortplayMediaSource> localSource(
    String seriesId,
    String episodeId, {
    String? definition,
  }) async {
    final source = await super.localSource(
      seriesId,
      episodeId,
      definition: definition,
    );
    if (gate != null) {
      if (!started.isCompleted) started.complete();
      await gate!.future;
    }
    return source;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late DelayedCache cache;
  late CacheApi api;
  late Probe probe;
  late LocalPlayer native;
  late ShortplayPlaybackController player;
  late CachingRoute route;
  Future<void> store(int index, String definition) async {
    await cache.enqueue(series, episodes, [episodes[index]], definition);
    await cache.waitIdle();
  }

  void seed() {
    route.isVisible.value = route.nativeReady.value = true;
    route.selectedSeries.value = series;
    route.episodes.assignAll(episodes);
  }

  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    dir = await Directory.systemTemp.createTemp('shortplay_local_first_');
    cache = DelayedCache(dir);
    await cache.initialize();
    api = CacheApi();
    probe = Probe();
    native = LocalPlayer();
    route = CachingRoute(cache: cache, api: api, native: probe);
    route.onInit();
    player = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    route.playback.value = player;
  });
  tearDown(() async {
    if (cache.gate != null && !cache.gate!.isCompleted) cache.gate!.complete();
    await route.close();
    route.onClose();
    await cache.shutdown();
    await native.stream.close();
    await dir.delete(recursive: true);
    debugDefaultTargetPlatformOverride = null;
  });
  test('普通入口命中首集缓存时不等待目录或原生自检，直接创建本地播放器', () async {
    await store(0, '720p');
    api.failDirectory = true;
    await route.open();
    expect(player.source.value?.isLocal, isTrue);
    expect(player.firstFrame.value, isTrue);
    expect(api.directories, 0);
    expect(api.resolved, isEmpty);
    expect(probe.calls, 0);
    expect(native.paths.length, 1);
  });
  test('普通切集优先已有其他档位缓存，没有缓存的下一集才解析网络', () async {
    await store(0, '540p');
    seed();
    await route.selectEpisode(0);
    expect(player.source.value?.isLocal, isTrue);
    expect(player.source.value?.definition, '540p');
    expect(api.resolved, isEmpty);
    await route.selectEpisode(1);
    expect(player.source.value?.isLocal, isFalse);
    expect(api.resolved, ['two']);
  });
  test('按指定清晰度匹配本地，缺少指定档位时走网络且保留暂停位置', () async {
    await store(0, '720p');
    await store(0, '540p');
    seed();
    await route.selectEpisode(0);
    native.event('progress', {'positionMs': 25000, 'durationMs': 68000});
    await player.pause();
    await route.changeCurrentQuality('540p');
    expect(player.source.value?.isLocal, isTrue);
    expect(player.source.value?.definition, '540p');
    expect(api.resolved, isEmpty);
    await route.changeCurrentQuality('1080p');
    expect(player.source.value?.isLocal, isFalse);
    expect(api.resolved, ['one:1080p']);
    expect(player.positionMs.value, 25000);
    expect(player.playing.value, isFalse);
  });
  test('本地文件损坏后标记重新缓存并回退网络', () async {
    await store(0, '720p');
    final source = await cache.localSource('s', 'one');
    final bytes = await File.fromUri(source.url).readAsBytes();
    bytes[bytes.length - 1] ^= 1;
    await File.fromUri(source.url).writeAsBytes(bytes);
    seed();
    await route.selectEpisode(0);
    expect(cache.jobs.single.state, ShortplayCacheState.invalid);
    expect(player.source.value?.isLocal, isFalse);
    expect(api.resolved, ['one']);
  });
  test('默认档位缓存损坏但其他档位有效时继续用本地，不请求网络', () async {
    await store(0, '720p');
    await store(0, '540p');
    final source = await cache.localSource('s', 'one', definition: '720p');
    await File.fromUri(source.url).delete();
    seed();
    await route.selectEpisode(0);
    expect(player.source.value?.isLocal, isTrue);
    expect(player.source.value?.definition, '540p');
    expect(api.resolved, isEmpty);
  });
  test('普通页面本地播放删除缓存前必须停止对应播放器', () async {
    await store(0, '720p');
    seed();
    await route.selectEpisode(0);
    final path = native.paths.single;
    await cache.remove(cache.jobs.single.id);
    expect(player.hasSession, isFalse);
    expect(await File(path).exists(), isFalse);
  });
  test('切集取消后迟到本地校验不得覆盖新剧集或绑定旧资源', () async {
    await store(0, '720p');
    seed();
    cache.gate = Completer();
    final first = route.selectEpisode(0);
    await cache.started.future.timeout(const Duration(seconds: 2));
    final next = route.selectEpisode(1);
    await next;
    cache.gate!.complete();
    await first;
    await Future<void>.delayed(Duration.zero);
    expect(player.renderEpisodeId.value, 'two');
    expect(native.paths, isEmpty);
    expect(api.resolved, ['two']);
    await cache.remove(cache.jobs.single.id);
    expect(player.hasSession, isTrue);
  });
  test('清晰度网络切换失败恢复本地档位后，删除仍先停止播放', () async {
    await store(0, '720p');
    seed();
    await route.selectEpisode(0);
    api.failQuality = '540p';
    await route.changeCurrentQuality('540p');
    expect(player.source.value?.isLocal, isTrue);
    expect(player.firstFrame.value, isTrue);
    await cache.remove(cache.jobs.single.id);
    expect(player.hasSession, isFalse);
  });
  test('缓存专用路由保持严格离线，缺集不回退网络', () async {
    await store(0, '720p');
    await route.close();
    route.onClose();
    route = CachingRoute(
      cache: cache,
      api: api,
      native: probe,
      request: const ShortplayPlayerRequest(series: series, offlineOnly: true),
    );
    route.isVisible.value = true;
    await expectLater(
      route.resolveEpisodeSource(episodes.last, CancelToken()),
      throwsA(isA<ShortplayApiException>()),
    );
    expect(api.resolved, isEmpty);
  });
  test('删除已开始但等待旧播放停止时，不再将该文件用于新播放', () async {
    await store(0, '720p');
    seed();
    final started = Completer<void>(), release = Completer<void>();
    cache.bindPlayback(Object(), 's', 'one', () async {
      started.complete();
      await release.future;
    });
    final deleting = cache.remove(cache.jobs.single.id);
    await started.future;
    try {
      final source = await route.resolveEpisodeSource(
        episodes.first,
        CancelToken(),
      );
      expect(source.isLocal, isFalse);
      expect(api.resolved, ['one']);
    } finally {
      release.complete();
      await deleting;
    }
  });

  test('显式选中的新集不在保存目录时必须加载新目录，不能误播缓存首集', () async {
    await store(0, '720p');
    await route.close();
    route.onClose();
    await native.stream.close();
    native = LocalPlayer();
    player = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    const third = ShortplayEpisode(
      seriesId: 's',
      videoId: 'three',
      index: 2,
      title: '三',
    );
    api.items = [...episodes, third];
    route = CachingRoute(
      cache: cache,
      api: api,
      native: probe,
      request: const ShortplayPlayerRequest(series: series, episodeId: 'three'),
    );
    route.onInit();
    route.playback.value = player;
    await route.open();
    expect(player.renderEpisodeId.value, 'three');
    expect(api.directories, 1);
    expect(api.resolved, ['three']);
  });

  test('本地首帧不解析网络，打开设置按需补真实档位且不重建播放器', () async {
    await store(0, '720p');
    seed();
    await route.selectEpisode(0);
    final before = List.of(native.calls);
    expect(api.resolved, isEmpty);
    await route.refreshAvailableQualities();
    expect(player.source.value?.isLocal, isTrue);
    expect(route.settings.definitions, ['1080p', '720p', '540p']);
    expect(native.calls, before);
    await route.settings.changeQuality('1080p');
    expect(player.source.value?.isLocal, isFalse);
    expect(player.source.value?.definition, '1080p');
  });
  test('设置档位查询迟到后不得覆盖新集来源', () async {
    await store(0, '720p');
    seed();
    await route.selectEpisode(0);
    final metadata = api.pendingMetadata = Completer<ShortplayMediaSource>();
    final pending = route.refreshAvailableQualities();
    await Future<void>.delayed(Duration.zero);
    api.pendingMetadata = null;
    await route.selectEpisode(1);
    final current = player.source.value;
    // 旧查询被取消，不等待不响应取消的上游 Future。
    await pending;
    metadata.complete(media('720p'));
    await Future<void>.delayed(Duration.zero);
    expect(identical(player.source.value, current), isTrue);
    expect(player.renderEpisodeId.value, 'two');
  });
  for (final completed in [false, true]) {
    for (final failDirectory in [false, true]) {
      test(
        '目录增长 completed=$completed failDirectory=$failDirectory 先更新目录且不误播已完成旧末集',
        () async {
          await store(completed ? 1 : 0, '720p');
          await route.close();
          route.onClose();
          await native.stream.close();
          native = LocalPlayer();
          player = ShortplayPlaybackController(
            native: native,
            acquire: () async => true,
            release: () async {},
            awake: (_) async {},
          );
          const updated = ShortplaySeries(
            id: 's',
            title: '本地优先剧',
            episodeCount: 3,
          );
          const third = ShortplayEpisode(
            seriesId: 's',
            videoId: 'three',
            index: 2,
            title: '三',
          );
          api.items = [...episodes, third];
          api.failDirectory = failDirectory;
          final request = ShortplayPlayerRequest(
            series: updated,
            resumeRecord: completed
                ? const ShortplayPlaybackRecord(
                    series: series,
                    episodeId: 'two',
                    episodeIndex: 1,
                    episodeCount: 2,
                    positionMs: 68000,
                    durationMs: 68000,
                    updatedAtMs: 1,
                  )
                : null,
          );
          route = CachingRoute(
            cache: cache,
            api: api,
            native: probe,
            selectedSeries: updated,
            request: request,
          );
          route.onInit();
          route.playback.value = player;
          await route.open();
          expect(api.directories, 1);
          if (completed && failDirectory) {
            expect(player.firstFrame.value, isFalse);
            expect(route.openError.value, isNotEmpty);
            expect(api.resolved, isEmpty);
          } else {
            expect(player.renderEpisodeId.value, completed ? 'three' : 'one');
            expect(player.source.value?.isLocal, !completed);
            expect(route.episodes.length, failDirectory ? 2 : 3);
          }
        },
      );
    }
  }
}
