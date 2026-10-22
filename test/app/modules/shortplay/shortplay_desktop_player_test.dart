import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_player_route_controller.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_desktop_player_view.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_desktop_fullscreen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'shortplay_episode_panel_test.dart' show PanelRoute;
import 'controllers/shortplay_playback_controller_test.dart' show FakePlayer;
import 'controllers/shortplay_interaction_controller_test.dart'
    show FakeEnvironment;

class RetryRoute extends PanelRoute {
  RetryRoute(super.series, {super.environment});
  int retries = 0;
  @override
  Future<void> retrySelectedEpisode() async {
    retries++;
  }
}

void main() {
  testWidgets('宽窄缩放保留播放、快捷键跳转、选集遮罩和全屏恢复', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    final route = RetryRoute(
      const ShortplaySeries(id: 's', title: '桌面短剧'),
      environment: FakeEnvironment(),
    );
    final c = Get.put<ShortplayPlayerRouteController>(route);
    c.isVisible.value = true;
    c.nativeReady.value = true;
    c.selectedSeries.value = c.seriesToPlay;
    c.episodes.assignAll(
      List.generate(
        4,
        (i) => ShortplayEpisode(
          seriesId: 's',
          videoId: 'v$i',
          index: i,
          title: '第${i + 1}集',
        ),
      ),
    );
    final native = FakePlayer();
    final player = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    c.playback.value = player;
    await tester.runAsync(() => c.selectEpisode(0));
    player.positionMs.value = 20000;
    player.durationMs.value = 90000;
    var full = false;
    final window = ShortplayDesktopFullscreen(
      read: () async => full,
      write: (v) async {
        full = v;
      },
    );
    addTearDown(() async {
      await tester.runAsync(c.close);
      await native.stream.close();
      Get.reset();
      debugDefaultTargetPlatformOverride = null;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      GetMaterialApp(
        home: ShortplayDesktopPlayerView(controller: c, fullscreen: window),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('shortplay-desktop-sidebar')),
      findsOneWidget,
    );
    final creates = native.calls.where((v) => v == 'create').length;
    for (final width in [600.0, 960.0, 1920.0]) {
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('shortplay-desktop-sidebar')),
        width >= 960 ? findsOneWidget : findsNothing,
      );
      expect(native.calls.where((v) => v == 'create').length, creates);
      expect(tester.takeException(), isNull);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(native.seekPosition, 25000);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.pumpAndSettle();
    expect(full, isTrue);
    expect(
      find.byKey(const ValueKey('shortplay-desktop-sidebar')),
      findsNothing,
    );
    await tester.tap(find.byTooltip('选集'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(c.selectedEpisodeIndex, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(full, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(full, isFalse);
    await tester.tap(find.byTooltip('播放速度'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.pump();
    expect(c.selectedEpisodeIndex, 0);
    expect(full, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    player.message.value = '加载失败，请重试';
    player.cleanupPending.value = true;
    await tester.pump();
    expect(c.selectedEpisodeIndex, 0);
    await tester.tap(find.text('重新播放'));
    // 视频区域注册了双击全屏，单击须经过 Flutter 双击判定窗口。
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(route.retries, 1);
    expect(tester.takeException(), isNull);
    debugDefaultTargetPlatformOverride = null;
  });
}
