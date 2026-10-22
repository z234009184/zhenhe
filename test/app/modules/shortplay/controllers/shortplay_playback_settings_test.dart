import 'dart:async';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_settings_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import '../shortplay_storage_fixture.dart';
import 'shortplay_playback_controller_test.dart' show FakePlayer, source;

class RateNative extends FakePlayer {
  double rate = 1;
  Completer<void>? pendingSpeed;
  @override
  Future<void> setSpeed(int id, double speed) async {
    await pendingSpeed?.future;
    rate = speed;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ShortplayStorageFixture f;
  late RateNative native;
  late ShortplayPlaybackController player;
  late ShortplayPlaybackSettingsController settings;
  var now = DateTime(2026, 10, 14);
  setUp(() async {
    f = ShortplayStorageFixture();
    await f.open();
    native = RateNative();
    player = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    await player.start(source, episodeId: 'v1');
    settings = ShortplayPlaybackSettingsController(
      player: () => player,
      library: f.library,
      stop: player.stop,
      changeQuality: (_) async {},
      now: () => now,
    );
  });
  tearDown(() async {
    await settings.close();
    await player.stop();
    await native.stream.close();
    await f.close();
  });
  test('暂停时改倍速不恢复播放；重建沿用选择，模块保存后可读取', () async {
    await player.pause();
    await settings.setSpeed(1.5);
    expect(player.playing.value, false);
    expect(native.rate, 1.5);
    expect(f.library.playbackSpeed, 1.5);
    await player.stop();
    await player.start(source, autoplay: false);
    expect(native.rate, 1.5);
    expect(player.playing.value, false);
  });
  test('长按临时2倍松手恢复；迟到倍速操作不能覆盖恢复结果', () async {
    await settings.setSpeed(.75);
    native.pendingSpeed = Completer<void>();
    final temporary = settings.beginTemporarySpeed();
    final restore = settings.endTemporarySpeed();
    native.pendingSpeed!.complete();
    await temporary;
    await restore;
    expect(native.rate, .75);
    expect(settings.speed.value, .75);
    expect(f.library.playbackSpeed, .75);
  });
  test('暂停时长按不开始加速，前后台取消临时倍速不改变暂停意图', () async {
    await player.pause();
    await settings.beginTemporarySpeed();
    expect(settings.temporarySpeed.value, false);
    expect(native.rate, 1);
    await player.play();
    await settings.beginTemporarySpeed();
    await settings.setForeground(false);
    expect(native.rate, 1);
  });
  test('跨集定时保留截止时间，后台到期停止并清空纹理，用户可重新播放', () async {
    settings.startDuration(const Duration(minutes: 1));
    final deadline = settings.sleepTimer.deadline;
    await player.stop();
    await player.start(source, episodeId: 'v2');
    settings.bindEpisode('v2');
    expect(settings.sleepTimer.deadline, deadline);
    now = deadline!;
    await settings.reconcile();
    expect(settings.sleepStopped.value, true);
    expect(player.textureId.value, isNull);
    expect(player.wantsToPlay, false);
    expect(await settings.consumeCompletion('v2'), true);
  });
  test('本集结束只接受当前集；消费完成后停止，防止自动下一集', () async {
    settings.bindEpisode('v1');
    settings.startEndOfEpisode();
    expect(await settings.consumeCompletion('old'), false);
    expect(player.textureId.value, isNotNull);
    expect(await settings.consumeCompletion('v1'), true);
    expect(player.textureId.value, isNull);
  });
}
