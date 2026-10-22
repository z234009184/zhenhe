import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_player_route_controller.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_player_view.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_player_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'shortplay_episode_panel_test.dart' show PanelRoute;
import 'controllers/shortplay_playback_controller_test.dart' show FakePlayer;
import 'controllers/shortplay_interaction_controller_test.dart'
    show FakeEnvironment;

void main() {
  testWidgets('小屏横屏大字体错误态重试按钮不被浮动控件遮挡', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.physicalSize = const Size(568, 320);
    tester.view.devicePixelRatio = 1;
    const series = ShortplaySeries(id: 's', title: '剧');
    final env = FakeEnvironment();
    final c = Get.put<ShortplayPlayerRouteController>(
      PanelRoute(series, environment: env),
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
    await tester.runAsync(() async {
      await c.selectEpisode(0);
      await p.stop();
    });
    p.message.value = '原生播放器加载失败（错误代码 -11800，底层代码 -12880），请重试';
    addTearDown(() async {
      native.failDispose = false;
      native.closingAfterFailure = false;
      await tester.runAsync(c.close);
      Get.reset();
      await native.stream.close();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      debugDefaultTargetPlatformOverride = null;
    });
    await tester.pumpWidget(
      GetMaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(1.4)),
          child: child!,
        ),
        home: const ShortplayPlayerView(),
      ),
    );
    await tester.pumpAndSettle();
    final retry = find.widgetWithText(TextButton, '重新播放');
    expect(tester.takeException(), isNull);
    expect(find.byType(ShortplayPlayerControls), findsNothing);
    await tester.runAsync(() async {
      await tester.tap(retry);
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pumpAndSettle();
    expect(native.calls.where((v) => v == 'create').length, 2);
    expect(find.byType(ShortplayPlayerControls), findsOneWidget);
    native.failDispose = true;
    await tester.runAsync(() async {
      await tester.binding.handlePopRoute();
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pumpAndSettle();
    expect(find.text('重试返回'), findsOneWidget);
    expect(find.byType(ShortplayPlayerControls), findsNothing);
    native.failDispose = false;
    await tester.runAsync(() async {
      await tester.tap(find.text('重试返回'));
      // 页面清理会等待下一帧；帧间让真实异步的取消/恢复完成。
      await tester.pump();
      await Future<void>.delayed(Duration.zero);
      await tester.pump();
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pump();
    expect(p.textureId.value, isNull);
    expect(env.restores, 1);
    expect(tester.takeException(), isNull);
    debugDefaultTargetPlatformOverride = null;
  });
}
