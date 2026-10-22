import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_player_route_controller.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_player_view.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_player_controls.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_episode_panel.dart';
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
    testWidgets('$size 竖屏底部常驻、横屏自动隐藏且单击只显示控件', (tester) async {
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
      final player = ShortplayPlaybackController(
        native: native,
        acquire: () async => true,
        release: () async {},
        awake: (_) async {},
      );
      c.playback.value = player;
      await tester.runAsync(() => c.selectEpisode(0));
      native.event('progress', {'positionMs': 10000, 'durationMs': 68000});
      addTearDown(() async {
        await tester.runAsync(c.close);
        Get.reset();
        await native.stream.close();
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        debugDefaultTargetPlatformOverride = null;
      });
      await tester.pumpWidget(
        GetMaterialApp(home: const ShortplayPlayerView()),
      );
      await tester.pumpAndSettle();
      c.interactions.showControls();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      final controls = find.byType(ShortplayPlayerControls);
      AnimatedOpacity opacity() => tester.widget<AnimatedOpacity>(
        find
            .ancestor(of: controls, matching: find.byType(AnimatedOpacity))
            .first,
      );
      final portrait = size.width < size.height;
      expect(opacity().opacity, portrait ? 1 : 0);
      final pointer = tester.widget<IgnorePointer>(
        find.ancestor(of: controls, matching: find.byType(IgnorePointer)).first,
      );
      expect(pointer.ignoring, !portrait);
      if (!portrait) {
        await tester.tapAt(
          tester.getCenter(
            find.byKey(const ValueKey('shortplay-video-gesture')),
          ),
        );
        await tester.pumpAndSettle();
        expect(opacity().opacity, 1);
        expect(player.playing.value, true);
        await tester.tapAt(
          tester.getCenter(
            find.byKey(const ValueKey('shortplay-video-gesture')),
          ),
        );
        await tester.pumpAndSettle();
        expect(opacity().opacity, 0);
        tester.view.physicalSize = const Size(393, 852);
        await tester.pumpAndSettle();
        expect(opacity().opacity, 1);
      }
      if (portrait) {
        // 原生意外暂停但仍想自动播放时，也应有可操作的播放按钮。
        native.event('playing', false);
        await tester.pumpAndSettle();
        expect(player.wantsToPlay, true);
        expect(player.playing.value, false);
        expect(find.byTooltip('继续播放'), findsOneWidget);
        await tester.tapAt(tester.getCenter(find.byTooltip('继续播放')));
        await tester.pumpAndSettle();
        expect(player.playing.value, true);
      }
      await tester.tap(find.byKey(const ValueKey('shortplay-open-episodes')));
      await tester.pumpAndSettle();
      expect(find.byType(ShortplayEpisodePanel), findsOneWidget);
      expect(player.playing.value, true);
      expect(tester.takeException(), isNull);
      await tester.runAsync(c.close);
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
