import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/data/shortplay/shortplay_playback_record.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_player_route_controller.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_library_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import '../shortplay_storage_fixture.dart';
import 'shortplay_interaction_controller_test.dart' show FakeEnvironment;
import 'shortplay_playback_controller_test.dart' show FakePlayer, source;

class JournalApi implements ShortplayApi {
  @override
  Future<List<ShortplaySeries>> fetchSeries({
    required CancelToken cancelToken,
  }) async => [];
  @override
  Future<List<ShortplayEpisode>> fetchEpisodes(
    String id, {
    required CancelToken cancelToken,
  }) async => List.generate(
    4,
    (i) =>
        ShortplayEpisode(seriesId: id, videoId: 'v$i', index: i, title: '剧集'),
  );
  @override
  Future<ShortplayMediaSource> resolve(
    ShortplayEpisode episode, {
    required CancelToken cancelToken,
  }) => source(cancelToken);
  @override
  void dispose() {}
}

class JournalRoute extends ShortplayPlayerRouteController {
  JournalRoute({required ShortplayLibraryService library, super.request})
    : super(
        series: const ShortplaySeries(id: 's', title: '剧'),
        api: JournalApi(),
        environment: FakeEnvironment(),
        library: library,
      );
  @override
  void onReady() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ShortplayStorageFixture fixture;
  late FakePlayer native;
  late ShortplayPlaybackController player;
  late JournalRoute c;
  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    fixture = ShortplayStorageFixture();
    await fixture.open();
    native = FakePlayer();
    player = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
  });
  tearDown(() async {
    await c.close();
    c.onClose();
    await native.stream.close();
    await fixture.close();
    debugDefaultTargetPlatformOverride = null;
  });
  Future<void> open({ShortplayPlayerRequest? request}) async {
    c = JournalRoute(library: fixture.library, request: request);
    c.onInit();
    c.nativeReady.value = true;
    c.isVisible.value = true;
    c.playback.value = player;
    await c.open();
  }

  test('首次进入恢复稳定剧集身份与位置，暂停和退出前立即保存', () async {
    const series = ShortplaySeries(id: 's', title: '剧');
    await fixture.library.saveProgress(
      fixture.library.beginWatching('s'),
      const ShortplayPlaybackRecord(
        series: series,
        episodeId: 'v2',
        episodeIndex: 2,
        episodeCount: 4,
        positionMs: 18000,
        durationMs: 68000,
        updatedAtMs: 1,
      ),
    );
    await open();
    expect(c.selectedEpisodeIndex, 2);
    expect(native.seekPosition, 18000);
    native.event('progress', {'positionMs': 25000, 'durationMs': 68000});
    await player.pause();
    await c.flushPlaybackRecord();
    expect(fixture.library.records.single.positionMs, 25000);
    native.event('progress', {'positionMs': 31000, 'durationMs': 68000});
    await c.close();
    expect(fixture.library.records.single.positionMs, 31000);
    expect(player.textureId.value, isNull);
  });
  test('明确指定集优先于记录且从头；选集目标改变时不把旧进度写给新集', () async {
    const series = ShortplaySeries(id: 's', title: '剧');
    await fixture.library.saveProgress(
      fixture.library.beginWatching('s'),
      const ShortplayPlaybackRecord(
        series: series,
        episodeId: 'v2',
        episodeIndex: 2,
        episodeCount: 4,
        positionMs: 18000,
        durationMs: 68000,
        updatedAtMs: 1,
      ),
    );
    await open(
      request: const ShortplayPlayerRequest(series: series, episodeIndex: 1),
    );
    expect(c.selectedEpisodeIndex, 1);
    expect(native.seekPosition, isNull);
    native.event('progress', {'positionMs': 29000, 'durationMs': 68000});
    await c.selectEpisode(3);
    expect(fixture.library.records.single.episodeId, 'v1');
    native.event('progress', {'positionMs': 5000, 'durationMs': 68000});
    await c.flushPlaybackRecord();
    expect(fixture.library.records.single.episodeId, 'v3');
    expect(fixture.library.records.single.positionMs, 5000);
  });
  test('当前播放记录被删除或账号切换后，退出不能恢复已删除记录或污染新账号', () async {
    await open();
    native.event('progress', {'positionMs': 11000, 'durationMs': 68000});
    await c.flushPlaybackRecord();
    await fixture.library.deleteRecord('s');
    native.event('progress', {'positionMs': 22000, 'durationMs': 68000});
    await c.flushPlaybackRecord();
    expect(fixture.library.records, isEmpty);
    fixture.user = 'new';
    fixture.library.refreshIdentity();
    await c.close();
    expect(fixture.library.records, isEmpty);
  });
  test('历史页明确续播可在记录关闭时恢复，但不写新进度', () async {
    const record = ShortplayPlaybackRecord(
      series: ShortplaySeries(id: 's', title: '剧'),
      episodeId: 'v2',
      episodeIndex: 2,
      episodeCount: 4,
      positionMs: 18000,
      durationMs: 68000,
      updatedAtMs: 1,
    );
    fixture.enabled = false;
    fixture.library.refreshIdentity();
    await open(
      request: const ShortplayPlayerRequest(
        series: ShortplaySeries(id: 's', title: '剧'),
        resumeRecord: record,
      ),
    );
    expect(c.selectedEpisodeIndex, 2);
    expect(native.seekPosition, 18000);
    native.event('progress', {'positionMs': 22000, 'durationMs': 68000});
    await c.flushPlaybackRecord();
    expect(fixture.library.records, isEmpty);
  });

  test('本地记录版本异常仍能从首集播放，不清空原数据', () async {
    await fixture.library.addSearch('保留数据');
    final key = fixture.box.getKeys<Iterable<String>>().single;
    await fixture.box.write(key, {
      'schemaVersion': 99,
      'search': ['保留数据'],
      'records': {},
    });
    await open();
    expect(c.selectedEpisodeIndex, 0);
    expect(player.playing.value, true);
    expect(fixture.box.read(key)['schemaVersion'], 99);
  });
  test('已准备首帧但进度为零时，已知时长仍可保存播放记录', () async {
    await open();
    native.event('progress', {'positionMs': 0, 'durationMs': 68000});
    await c.flushPlaybackRecord();
    expect(fixture.library.records.single.episodeId, 'v0');
    expect(fixture.library.records.single.positionMs, 0);
  });
  test('切集首帧先于进度事件，立即退出不继承旧集时间轴', () async {
    await open();
    native.event('progress', {
      'positionMs': 55000,
      'durationMs': 68000,
      'bufferedMs': 60000,
    });
    await c.selectEpisode(1);
    await c.close();
    final record = fixture.library.records.single;
    expect(record.episodeId, 'v1');
    expect(record.positionMs, 0);
    expect(record.durationMs, 0);
    expect(player.bufferedMs.value, 0);
  });
}
