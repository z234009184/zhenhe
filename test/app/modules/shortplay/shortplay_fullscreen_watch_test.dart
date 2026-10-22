import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_player_route_controller.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_player_view.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'controllers/shortplay_interaction_controller_test.dart'
    show FakeEnvironment;
import 'controllers/shortplay_playback_controller_test.dart' show FakePlayer;
import 'shortplay_episode_panel_test.dart' show PanelRoute;

void main() {
  testWidgets('横屏短剧画面下方提供全屏观看，复用全屏切换且保留播放会话', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    const series = ShortplaySeries(id: 's', title: '横屏短剧');
    final environment = FakeEnvironment();
    final route = Get.put<ShortplayPlayerRouteController>(
      PanelRoute(series, environment: environment),
    );
    route.isVisible.value = route.nativeReady.value = true;
    route.selectedSeries.value = series;
    route.episodes.assignAll([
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
    route.playback.value = player;
    await tester.runAsync(() => route.selectEpisode(0));
    addTearDown(() async {
      await tester.runAsync(route.close);
      Get.reset();
      await native.stream.close();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      debugDefaultTargetPlatformOverride = null;
    });
    await tester.pumpWidget(GetMaterialApp(home: const ShortplayPlayerView()));
    await tester.pumpAndSettle();
    final watch = find.widgetWithText(OutlinedButton, '全屏观看');
    expect(watch, findsNothing);

    native.event('videoSize', {'width': 1920, 'height': 1080});
    await tester.pumpAndSettle();
    expect(watch, findsOneWidget);
    final video = tester.getRect(
      find.byKey(const ValueKey('shortplay-video-frame')),
    );
    final button = tester.getRect(watch);
    expect(button.top, greaterThan(video.bottom));
    expect(button.center.dx, closeTo(video.center.dx, .01));
    expect(button.height, greaterThanOrEqualTo(44));
    expect(button.bottom, lessThan(tester.getTopLeft(find.text('横屏短剧')).dy));

    await tester.tap(watch);
    await tester.pumpAndSettle();
    expect(environment.orientations, [true]);
    expect(route.interactions.isLandscape.value, true);
    expect(watch, findsNothing);
    expect(player.playing.value, true);
    expect(native.calls.where((call) => call == 'create').length, 1);

    await tester.tap(find.byKey(const ValueKey('shortplay-fullscreen')));
    await tester.pumpAndSettle();
    expect(environment.orientations, [true, false]);
    expect(watch, findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('shortplay-open-episodes')));
    await tester.pumpAndSettle();
    expect(watch, findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(watch, findsOneWidget);

    route.interactions.setPaging(true);
    await tester.pumpAndSettle();
    expect(watch, findsNothing);
    route.interactions.setPaging(false);
    await tester.pumpAndSettle();
    expect(watch, findsOneWidget);

    native.event('videoSize', {'width': 1080, 'height': 1080});
    await tester.pumpAndSettle();
    expect(watch, findsNothing);
    native.event('videoSize', {'width': 1080, 'height': 1920});
    await tester.pumpAndSettle();
    expect(watch, findsNothing);
    native.event('videoSize', {'width': 1920, 'height': 1080});
    tester.view.physicalSize = const Size(844, 390);
    await tester.pumpAndSettle();
    expect(watch, findsNothing);
    expect(tester.takeException(), isNull);
    await tester.runAsync(route.close);
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });
}
