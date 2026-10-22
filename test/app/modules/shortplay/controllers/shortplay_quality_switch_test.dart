import 'dart:async';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_player_route_controller.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'shortplay_interaction_controller_test.dart' show FakeEnvironment;
import 'shortplay_playback_controller_test.dart' show FakePlayer;

class QualityApi implements ShortplayApi, ShortplayQualityApi {
  bool fail = false;
  Completer<ShortplayMediaSource>? pending;
  ShortplayMediaSource media(String quality) => ShortplayMediaSource(
    url: Uri.parse('https://fixture.invalid/$quality'),
    keyHex: '0123456789abcdef0123456789abcdef',
    codec: 'h264',
    definition: quality,
    definitions: ['720p', '540p'],
  );
  @override
  Future<ShortplayMediaSource> resolve(
    ShortplayEpisode episode, {
    required CancelToken cancelToken,
  }) async => media('720p');
  @override
  Future<ShortplayMediaSource> resolveQuality(
    ShortplayEpisode episode, {
    required String definition,
    required CancelToken cancelToken,
  }) async {
    if (fail) throw const ShortplayApiException('测试档位解析失败');
    return pending?.future ?? Future.value(media(definition));
  }

  @override
  Future<List<ShortplaySeries>> fetchSeries({
    required CancelToken cancelToken,
  }) async => [];
  @override
  Future<List<ShortplayEpisode>> fetchEpisodes(
    String id, {
    required CancelToken cancelToken,
  }) async => List.generate(
    2,
    (i) => ShortplayEpisode(seriesId: id, videoId: 'v$i', index: i, title: '集'),
  );
  @override
  void dispose() {}
}

class QualityRoute extends ShortplayPlayerRouteController {
  QualityRoute(QualityApi api, {DateTime Function()? now})
    : super(
        sleepNow: now,
        series: const ShortplaySeries(id: 's', title: '剧'),
        api: api,
        environment: FakeEnvironment(),
      );
  @override
  void onReady() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  var now = DateTime(2026, 10, 14);
  late QualityApi api;
  late QualityRoute route;
  late FakePlayer native;
  late ShortplayPlaybackController player;
  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    api = QualityApi();
    route = QualityRoute(api, now: () => now);
    route.onInit();
    route.nativeReady.value = route.isVisible.value = true;
    native = FakePlayer();
    player = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    route.playback.value = player;
    await route.open();
  });
  tearDown(() async {
    await route.close();
    route.onClose();
    await native.stream.close();
    debugDefaultTargetPlatformOverride = null;
  });
  test('暂停切清晰度保留位置、暂停和单播放器，失败恢复原档位', () async {
    native.event('progress', {'positionMs': 25000, 'durationMs': 68000});
    await player.pause();
    await route.settings.changeQuality('540p');
    expect(player.source.value?.definition, '540p');
    expect(player.positionMs.value, 25000);
    expect(player.playing.value, false);
    api.fail = true;
    await route.settings.changeQuality('720p');
    expect(player.source.value?.definition, '540p');
    expect(player.positionMs.value, 25000);
    expect(player.playing.value, false);
    expect(route.settings.notice.value, isNotEmpty);
  });
  test('档位解析迟到与新切集冲突时最后剧集生效，不能恢复旧档位旧集', () async {
    api.pending = Completer<ShortplayMediaSource>();
    final changing = route.settings.changeQuality('540p');
    await Future<void>.delayed(Duration.zero);
    final switching = route.selectEpisode(1);
    api.pending!.complete(api.media('540p'));
    await changing;
    await switching;
    expect(route.selectedEpisodeIndex, 1);
    expect(player.renderEpisodeId.value, 'v1');
    expect(player.source.value?.definition, '720p');
  });
  test('后台超时返回前台不先恢复声音，直接释放资源', () async {
    route.settings.startDuration(const Duration(minutes: 1));
    route.didChangeAppLifecycleState(AppLifecycleState.paused);
    await Future<void>.delayed(Duration.zero);
    final plays = native.calls.where((c) => c == 'play').length;
    now = route.settings.sleepTimer.deadline!;
    route.didChangeAppLifecycleState(AppLifecycleState.resumed);
    for (var i = 0; i < 30; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(native.calls.where((c) => c == 'play').length, plays);
    expect(player.textureId.value, isNull);
  });
  test('本集结束定时由真实完成事件停止并阻止自动下一集', () async {
    route.settings.startEndOfEpisode();
    native.event('completed', true);
    for (var i = 0; i < 30; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(route.selectedEpisodeIndex, 0);
    expect(player.textureId.value, isNull);
    expect(route.settings.sleepStopped.value, true);
    await route.retrySelectedEpisode();
    expect(player.firstFrame.value, true);
  });
}
