import 'dart:async';

import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_player_route_controller.dart';
import 'package:zhenhe/app/services/media_playback_coordinator.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_library_service.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_resume_card_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../services/shortplay/shortplay_resume_card_service_test.dart'
    show CardBridge;
import '../shortplay_storage_fixture.dart';
import 'shortplay_interaction_controller_test.dart' show FakeEnvironment;
import 'shortplay_playback_controller_test.dart' show FakePlayer;
import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'shortplay_quality_switch_test.dart' show QualityApi;

class CardRoute extends ShortplayPlayerRouteController {
  CardRoute(ShortplayLibraryService library, ShortplayResumeCardService cards)
    : super(
        series: const ShortplaySeries(id: 's', title: '剧'),
        api: QualityApi(),
        environment: FakeEnvironment(),
        library: library,
        resumeCards: cards,
      );
  @override
  void onReady() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('新短剧后台屏蔽系统媒体Play，前台恢复后保留原播放意图', () async {
    final native = FakePlayer();
    final player = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    try {
      expect(player, isA<VideoSystemControlPolicy>());
      await player.onBackground();
      expect((player as VideoSystemControlPolicy).systemControlsEnabled, false);
      await player.onForeground();
      expect(player.systemControlsEnabled, true);
    } finally {
      await player.stop();
      await native.stream.close();
    }
  });

  test('真实路由首帧准备卡片、后台保留进度、点击复用且退出清理', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final fixture = ShortplayStorageFixture();
    await fixture.open();
    final bridge = CardBridge();
    final cards = ShortplayResumeCardService(
      library: fixture.library,
      bridge: bridge,
      navigate: (_, __) async => fail('热启动不应另建播放路由'),
      tokenFactory: () => 'route_token',
    );
    await cards.initialize();
    cards.setNavigationReady();
    final route = CardRoute(fixture.library, cards)..onInit();
    final native = FakePlayer();
    final player = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    route.nativeReady.value = route.isVisible.value = true;
    route.playback.value = player;
    try {
      await route.open();
      native.event('progress', {'positionMs': 42000, 'durationMs': 68000});
      await route.flushPlaybackRecord();
      await cards.flush();
      expect(bridge.prepared, isNotEmpty);
      cards.didChangeAppLifecycleState(AppLifecycleState.paused);
      route.didChangeAppLifecycleState(AppLifecycleState.paused);
      await route.flushPlaybackRecord();
      await cards.show(route);
      expect(player.playing.value, false);
      expect(fixture.library.resumeRecord('s')?.positionMs, 42000);
      expect(bridge.shown.single['episodeNumber'], 1);
      bridge.click('route_token');
      cards.didChangeAppLifecycleState(AppLifecycleState.resumed);
      route.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await cards.flush();
      expect(player.playing.value, true);
      expect(native.calls.where((c) => c == 'create').length, 1);
      await route.close();
      await cards.flush();
      expect(bridge.invalidated, greaterThan(0));
      expect(fixture.library.resumeCardIndex, isNull);
    } finally {
      await route.close();
      route.onClose();
      await cards.close();
      await bridge.events.close();
      await native.stream.close();
      await fixture.close();
      debugDefaultTargetPlatformOverride = null;
    }
  });

  test('切集创建未完成时进入后台不得显示上一集卡片', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final fixture = ShortplayStorageFixture();
    await fixture.open();
    final bridge = CardBridge();
    final cards = ShortplayResumeCardService(
      library: fixture.library,
      bridge: bridge,
      navigate: (_, __) async {},
    );
    await cards.initialize();
    final route = CardRoute(fixture.library, cards)..onInit();
    final native = FakePlayer();
    final player = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    route.nativeReady.value = route.isVisible.value = true;
    route.playback.value = player;
    await route.open();
    await route.flushPlaybackRecord();
    native.pendingCreate = Completer<NativePlaybackHandle>();
    final switching = route.selectEpisode(1);
    while (native.calls.where((call) => call == 'create').length < 2) {
      await Future<void>.delayed(Duration.zero);
    }
    cards.didChangeAppLifecycleState(AppLifecycleState.paused);
    route.didChangeAppLifecycleState(AppLifecycleState.paused);
    await route.flushPlaybackRecord();
    await cards.flush();
    expect(bridge.shown, isEmpty);
    native.pendingCreate!.complete(const NativePlaybackHandle(1, 12));
    await switching;
    await route.close();
    route.onClose();
    await cards.close();
    await bridge.events.close();
    await native.stream.close();
    await fixture.close();
    debugDefaultTargetPlatformOverride = null;
  });
}
