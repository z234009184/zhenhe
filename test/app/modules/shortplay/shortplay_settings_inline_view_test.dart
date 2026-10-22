import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_player_route_controller.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_player_view.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_settings_panel.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'shortplay_episode_panel_test.dart' show PanelRoute;
import 'controllers/shortplay_playback_controller_test.dart' show FakePlayer;
import 'controllers/shortplay_interaction_controller_test.dart'
    show FakeEnvironment;

void main() {
  for (final size in [const Size(393, 852), const Size(844, 390)]) {
    testWidgets('$size 播放设置展开时等比缩小同一视频表面且不遮挡', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      const series = ShortplaySeries(id: 's', title: '剧');
      final c = Get.put<ShortplayPlayerRouteController>(
        PanelRoute(series, environment: FakeEnvironment()),
      );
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
      addTearDown(() async {
        await tester.runAsync(c.close);
        Get.reset();
        await native.stream.close();
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.view.resetViewInsets();
        debugDefaultTargetPlatformOverride = null;
      });
      await tester.pumpWidget(
        GetMaterialApp(
          home: const ShortplayPlayerView(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(padding: const EdgeInsets.only(top: 54, bottom: 24)),
            child: child!,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final texture = find.byType(Texture);
      final element = tester.element(texture),
          original = tester.getRect(texture);
      final calls = List<String>.of(native.calls);
      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('播放菜单'));
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pumpAndSettle();
      final video = tester.getRect(texture),
          panel = tester.getRect(find.byType(ShortplaySettingsPanel));
      expect(video.width / video.height, closeTo(9 / 16, .001));
      if (size.width > size.height) {
        expect(video.right, lessThanOrEqualTo(panel.left));
      } else {
        expect(video.bottom, lessThanOrEqualTo(panel.top));
      }
      expect(video.width, lessThan(original.width));
      expect(identical(element, tester.element(texture)), true);
      expect(native.calls, calls);
      expect(p.playing.value, true);
      if (size.width < size.height) {
        expect(panel.bottom, closeTo(size.height, .001));
      }
      await tester.tap(find.byTooltip('关闭播放设置'));
      await tester.pumpAndSettle();
      expect(find.byType(ShortplaySettingsPanel), findsNothing);
      expect(tester.getRect(texture).width, closeTo(original.width, .001));
      expect(native.calls, calls);

      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('播放菜单'));
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(texture));
      await tester.pumpAndSettle();
      expect(find.byType(ShortplaySettingsPanel), findsNothing);
      expect(identical(element, tester.element(texture)), true);
      expect(native.calls, calls);
      expect(p.playing.value, true);
      expect(tester.takeException(), isNull);
      await tester.runAsync(c.close);
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
