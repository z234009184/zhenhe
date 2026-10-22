import 'dart:async';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_settings_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'shortplay_quality_switch_test.dart' show QualityApi, QualityRoute;
import 'shortplay_playback_controller_test.dart' show FakePlayer, source;

class SlowSpeed extends FakePlayer {
  Completer<void>? delayed;
  final rates = <double>[];
  @override
  Future<void> setSpeed(int id, double value) async {
    rates.add(value);
    await delayed?.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('后台到期后手动继续应真正播放', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    var now = DateTime(2026, 10, 14);
    final route = QualityRoute(QualityApi(), now: () => now)..onInit();
    route.nativeReady.value = route.isVisible.value = true;
    final native = FakePlayer();
    final player = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    route.playback.value = player;
    try {
      await route.open();
      route.settings.startDuration(const Duration(minutes: 1));
      route.didChangeAppLifecycleState(AppLifecycleState.paused);
      await Future<void>.delayed(Duration.zero);
      now = route.settings.sleepTimer.deadline!;
      route.didChangeAppLifecycleState(AppLifecycleState.resumed);
      for (var i = 0; i < 30; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      await route.retrySelectedEpisode();
      expect(player.playing.value, true, reason: '点击继续播放应播放，而非始终保留后台状态');
    } finally {
      await route.close();
      route.onClose();
      await native.stream.close();
      debugDefaultTargetPlatformOverride = null;
    }
  });
  test('定时到期应取消等待恢复长按倍速的切集请求', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    var now = DateTime(2026, 10, 14);
    final route = QualityRoute(QualityApi(), now: () => now)..onInit();
    route.nativeReady.value = route.isVisible.value = true;
    final native = SlowSpeed();
    final player = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    route.playback.value = player;
    try {
      await route.open();
      route.settings.startDuration(const Duration(minutes: 1));
      await route.settings.beginTemporarySpeed();
      native.delayed = Completer<void>();
      final switching = route.selectEpisode(1);
      await Future<void>.delayed(Duration.zero);
      now = route.settings.sleepTimer.deadline!;
      await route.settings.reconcile();
      expect(route.settings.sleepStopped.value, true);
      native.delayed!.complete();
      await switching;
      expect(player.hasSession, false, reason: '定时到期之后旧切集不得重建播放器');
    } finally {
      await route.close();
      route.onClose();
      await native.stream.close();
      debugDefaultTargetPlatformOverride = null;
    }
  });
  test('切集期间迟到倍速应应用到新会话', () async {
    final native = SlowSpeed();
    final player = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    await player.start(source);
    final settings = ShortplayPlaybackSettingsController(
      player: () => player,
      stop: player.stop,
      changeQuality: (_) async {},
    );
    native.delayed = Completer<void>();
    final speed = settings.setSpeed(1.5);
    await Future<void>.delayed(Duration.zero);
    await player.stop();
    final restarting = player.start(source);
    native.delayed!.complete();
    await restarting;
    await speed;
    try {
      expect(settings.speed.value, 1.5);
      expect(player.speed, 1.5, reason: '下一集必须沿用面板上已选择的速度');
    } finally {
      await settings.close();
      await player.stop();
      await native.stream.close();
    }
  });
}
