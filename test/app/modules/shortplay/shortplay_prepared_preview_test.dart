import 'dart:async';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_episode_pager.dart';
import 'package:zhenhe/app/modules/shortplay/models/shortplay_player_layout.dart';
import 'package:flutter/material.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_player_view.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_loading_indicator.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_player_route_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'shortplay_episode_panel_test.dart' show PanelRoute;
import 'controllers/shortplay_interaction_controller_test.dart'
    show FakeEnvironment;
import 'controllers/shortplay_dual_player_route_test.dart' show MultiPlayer;
import 'controllers/shortplay_playback_controller_test.dart' show source;

void main() {
  testWidgets('预备首帧跨越旧播放器释放与接管全过程，不闪封面或加载器', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    final native = MultiPlayer();
    final series = ShortplaySeries(
      id: 's',
      title: '测试',
      cover: Uri.parse('https://fixture.invalid/cover.jpg'),
    );
    final route = Get.put<ShortplayPlayerRouteController>(
      PanelRoute(series, environment: FakeEnvironment()),
    );
    route.isVisible.value = route.nativeReady.value = true;
    route.selectedSeries.value = series;
    route.episodes.assignAll(
      List.generate(
        2,
        (i) => ShortplayEpisode(
          seriesId: 's',
          videoId: 'v$i',
          index: i,
          title: '第${i + 1}集',
        ),
      ),
    );
    Completer<void>? releaseGate;
    route.playback.value = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {
        await releaseGate?.future;
      },
      awake: (_) async {},
    );
    await tester.runAsync(() => route.selectEpisode(0));
    await tester.runAsync(
      () async => route.prepared.prepare('v1', await source(null)),
    );
    final texture = route.prepared.preview.value!.textureId.value;
    late Completer<void> gate, activate;
    await tester.runAsync(() async {
      gate = native.disposeGate = Completer<void>();
      activate = native.unmuteGate = Completer<void>();
      releaseGate = Completer<void>();
    });
    addTearDown(() async {
      await tester.runAsync(() async {
        if (!gate.isCompleted) gate.complete();
        if (!activate.isCompleted) activate.complete();
        if (!releaseGate!.isCompleted) releaseGate!.complete();
        native.disposeGate = native.unmuteGate = null;
        await route.close();
      });
      Get.reset();
      await native.stream.close();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      debugDefaultTargetPlatformOverride = null;
    });
    await tester.pumpWidget(GetMaterialApp(home: const ShortplayPlayerView()));
    late Future<void> switching;
    await tester.runAsync(() async {
      switching = route.selectEpisode(1);
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(route.isSwitchingEpisode.value, true);
    expect(find.byType(ShortplayLoadingIndicator), findsNothing);
    expect(
      tester
          .widget<Texture>(
            find.byKey(const ValueKey('shortplay-prepared-frame')),
          )
          .textureId,
      texture,
    );
    await tester.runAsync(() async {
      gate.complete();
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pump();
    expect(route.playback.value!.textureId.value, isNull);
    expect(
      find.byKey(const ValueKey('shortplay-prepared-frame')),
      findsOneWidget,
    );
    expect(find.byType(ShortplayLoadingIndicator), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Image && widget.image is NetworkImage,
      ),
      findsNothing,
    );
    await tester.runAsync(() async {
      releaseGate!.complete();
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pump();
    expect(route.playback.value!.textureId.value, texture);
    expect(find.byType(ShortplayLoadingIndicator), findsNothing);
    await tester.runAsync(() async {
      activate.complete();
      await switching;
    });
    await tester.pump();
    expect(route.playback.value!.playing.value, true);
    expect(find.byType(ShortplayLoadingIndicator), findsNothing);
    native.event(texture!, 'buffering', true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(ShortplayLoadingIndicator), findsNothing);
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byType(ShortplayLoadingIndicator), findsOneWidget);
    native.event(texture, 'buffering', false);
    await tester.pump();
    expect(find.byType(ShortplayLoadingIndicator), findsNothing);
    native.disposeGate = native.unmuteGate = null;
    await tester.runAsync(route.close);
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });
  testWidgets('滑动露出下一集真实预备首帧，取消滑动不会交接声音', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    tester.view.physicalSize = const Size(390, 700);
    tester.view.devicePixelRatio = 1;
    final native = MultiPlayer();
    const series = ShortplaySeries(id: 's', title: '测试');
    final route = PanelRoute(series, environment: FakeEnvironment());
    route.onInit();
    route.isVisible.value = route.nativeReady.value = true;
    route.selectedSeries.value = series;
    route.episodes.assignAll(
      List.generate(
        2,
        (i) => ShortplayEpisode(
          seriesId: 's',
          videoId: 'v$i',
          index: i,
          title: '第${i + 1}集',
        ),
      ),
    );
    route.playback.value = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    await route.selectEpisode(0);
    await route.prepared.prepare('v1', await source(null));
    final texture = route.prepared.preview.value!.textureId.value;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ShortplayEpisodePager(
            controller: route,
            layout: ShortplayPlayerLayout.calculate(
              size: const Size(390, 700),
              aspectRatio: 9 / 16,
              panelProgress: 0,
              footerExtent: 0,
              topInset: 0,
            ),
            enabled: true,
            video: const ColoredBox(color: Colors.black),
            overlay: const SizedBox(),
            metadata: const SizedBox(),
            onTap: () {},
            onBoundary: (_) {},
          ),
        ),
      ),
    );
    final gesture = await tester.startGesture(const Offset(195, 500));
    await gesture.moveBy(const Offset(0, -40));
    await tester.pump();
    await gesture.moveBy(const Offset(0, -180));
    await tester.pump();
    expect(
      find.byKey(const ValueKey('shortplay-prepared-frame')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<Texture>(
            find.byKey(const ValueKey('shortplay-prepared-frame')),
          )
          .textureId,
      texture,
    );
    expect(native.audible, hasLength(1));
    await gesture.moveBy(const Offset(0, 240));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(route.selectedEpisodeIndex, 0);
    expect(native.audible, hasLength(1));
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(route.close);
    route.onClose();
    await native.stream.close();
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    debugDefaultTargetPlatformOverride = null;
  });
}
