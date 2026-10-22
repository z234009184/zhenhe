import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_player_route_controller.dart';
import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import '../shortplay_episode_panel_test.dart' show PanelRoute;
import 'shortplay_playback_controller_test.dart' show FakePlayer;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ShortplayPlayerRouteController c;
  late FakePlayer native;
  late ShortplayPlaybackController player;
  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    const series = ShortplaySeries(id: 's', title: '剧');
    c = Get.put<ShortplayPlayerRouteController>(PanelRoute(series));
    c.isVisible.value = c.nativeReady.value = true;
    c.selectedSeries.value = series;
    c.episodes.assignAll(
      List.generate(
        3,
        (i) => ShortplayEpisode(
          seriesId: 's',
          videoId: 'v$i',
          index: i,
          title: '第${i + 1}集',
        ),
      ),
    );
    native = FakePlayer();
    player = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    c.playback.value = player;
    await c.selectEpisode(0);
  });
  tearDown(() async {
    await c.close();
    Get.reset();
    await native.stream.close();
    debugDefaultTargetPlatformOverride = null;
  });
  Future<void> drain() async {
    await Future<void>.delayed(Duration.zero);
    for (var i = 0; i < 20 && c.isSwitchingEpisode.value; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  test('真正播完进入下一集，迟到完成与重复完成不跳集，末集结束可重播', () async {
    final old = NativePlaybackEvent(
      requestId: native.request!,
      generation: native.generation,
      playerId: 1,
      type: 'completed',
      value: true,
    );
    native.event('completed', true);
    native.event('completed', true);
    await drain();
    expect(c.selectedEpisodeIndex, 1);
    native.stream.add(old);
    await drain();
    expect(c.selectedEpisodeIndex, 1);
    native.event('completed', true);
    await drain();
    expect(c.selectedEpisodeIndex, 2);
    native.event('completed', true);
    await drain();
    expect(c.selectedEpisodeIndex, 2);
    expect(player.ended.value, true);
    await player.play();
    expect(native.seekPosition, 0);
    expect(player.playing.value, true);
  });
  test('播完事件后用户立即停止，排队的自动下一集不得重新创建', () async {
    native.event('completed', true);
    await c.stopPlayback();
    await drain();
    expect(native.calls.where((call) => call == 'create').length, 1);
    expect(player.hasSession, false);
  });
  test('手势中已播完再退后台，回前台处理有效完成，后台不创建', () async {
    c.interactions.setPaging(true);
    native.event('completed', true);
    c.didChangeAppLifecycleState(AppLifecycleState.paused);
    await drain();
    expect(c.selectedEpisodeIndex, 0);
    c.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await drain();
    expect(c.selectedEpisodeIndex, 1);
  });
  test('暂停或后台的完成事件不自动切集，翻页过程中完成只在手势结束后处理', () async {
    await player.pause();
    native.event('completed', true);
    await drain();
    expect(c.selectedEpisodeIndex, 0);
    await player.play();
    c.didChangeAppLifecycleState(AppLifecycleState.paused);
    native.event('completed', true);
    await drain();
    expect(c.selectedEpisodeIndex, 0);
    c.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await player.play();
    c.interactions.setPaging(true);
    native.event('completed', true);
    await drain();
    expect(c.selectedEpisodeIndex, 0);
    c.interactions.setPaging(false);
    await drain();
    expect(c.selectedEpisodeIndex, 1);
  });
}
