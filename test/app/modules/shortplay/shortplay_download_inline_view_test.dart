import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_player_route_controller.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_player_view.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_download_panel.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'shortplay_episode_panel_test.dart' show PanelApi;
import 'shortplay_cache_management_test.dart' show CacheMemory;
import 'controllers/shortplay_playback_controller_test.dart' show FakePlayer;
import 'controllers/shortplay_interaction_controller_test.dart'
    show FakeEnvironment;

class PanelCache extends CacheMemory {
  @override
  Future<void> setPlaybackPriority(Object owner, bool value) async {}
}

class DownloadRoute extends ShortplayPlayerRouteController {
  DownloadRoute(ShortplaySeries series)
    : super(
        series: series,
        api: PanelApi(),
        cache: PanelCache(),
        environment: FakeEnvironment(),
      );
  @override
  void onReady() {}
}

void main() {
  testWidgets('缓存面板等比缩小原纹理，后续解析清空播放源仍保留真实目录快照', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    const series = ShortplaySeries(id: 's', title: '剧');
    final c = Get.put<ShortplayPlayerRouteController>(DownloadRoute(series));
    c.isVisible.value = c.nativeReady.value = true;
    c.selectedSeries.value = series;
    c.episodes.assignAll([
      const ShortplayEpisode(
        seriesId: 's',
        videoId: 'v0',
        index: 0,
        title: '第一集',
      ),
    ]);
    final native = FakePlayer();
    final p = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    c.playback.value = p;
    await tester.runAsync(() => c.selectEpisode(0));
    p.source.value = ShortplayMediaSource(
      url: Uri.parse('https://example.com/test'),
      keyHex: '0' * 32,
      codec: 'h264',
      definition: '720p',
      definitions: const ['720p', '540p'],
    );
    addTearDown(() async {
      await tester.runAsync(c.close);
      Get.reset();
      await native.stream.close();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      debugDefaultTargetPlatformOverride = null;
    });
    await tester.pumpWidget(const GetMaterialApp(home: ShortplayPlayerView()));
    await tester.pumpAndSettle();
    final texture = find.byType(Texture),
        element = tester.element(find.byType(Texture));
    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('播放菜单'));
    });
    await tester.pumpAndSettle();
    await tester.tap(find.text('选择集数'));
    await tester.pumpAndSettle();
    final panel = find.byType(ShortplayDownloadPanel);
    expect(panel, findsOneWidget);
    expect(
      tester.getRect(texture).bottom,
      lessThanOrEqualTo(tester.getRect(panel).top),
    );
    expect(identical(element, tester.element(texture)), isTrue);
    p.source.value = null;
    p.isBusy.value = true;
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(tester.widget<ShortplayDownloadPanel>(panel).definitions, [
      '720p',
      '540p',
    ]);
    await tester.runAsync(c.close);
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });
}
