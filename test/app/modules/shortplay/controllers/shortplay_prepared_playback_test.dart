import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'shortplay_playback_controller_test.dart' show FakePlayer, source;

class MutedPlayer extends FakePlayer implements ShortplayMutedPlayback {
  bool muted = false;
  @override
  Future<void> setMuted(int id, bool value) async {
    muted = value;
    calls.add('muted:$value');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MutedPlayer native;
  late ShortplayPlaybackController player;
  int owners = 0, awake = 0;
  setUp(() {
    native = MutedPlayer();
    owners = awake = 0;
    player = ShortplayPlaybackController(
      native: native,
      acquire: () async {
        owners++;
        return true;
      },
      release: () async {
        owners--;
      },
      awake: (v) async {
        if (v) awake++;
      },
    );
  });
  tearDown(() async {
    await player.stop();
    await native.stream.close();
  });
  test('预备首帧保持静音暂停，不占用媒体控制与常亮', () async {
    await player.start(source, episodeId: 'next', prepared: true);
    expect(player.firstFrame.value, true);
    expect(player.isPrepared, true);
    expect(native.muted, true);
    expect(native.calls, isNot(contains('play')));
    expect(owners, 0);
    expect(awake, 0);
  });
  test('接管沿用纹理和会话，应用倍速后只由当前播放器出声', () async {
    await player.start(source, episodeId: 'next', prepared: true);
    final texture = player.textureId.value;
    await player.activatePrepared(
      autoplay: true,
      initialPositionMs: 0,
      speed: 1.5,
    );
    expect(native.calls.where((e) => e == 'create'), hasLength(1));
    expect(player.textureId.value, texture);
    expect(native.muted, false);
    expect(player.playing.value, true);
    expect(owners, 1);
    expect(player.speed, 1.5);
  });
  test('接管等待媒体权时退出，不解静音或播放', () async {
    final acquire = Completer<bool>();
    player = ShortplayPlaybackController(
      native: native,
      acquire: () => acquire.future,
      release: () async {},
      awake: (_) async {},
    );
    await player.start(source, prepared: true);
    final activate = player.activatePrepared(
      autoplay: true,
      initialPositionMs: 0,
      speed: 1,
    );
    final stop = player.stop();
    acquire.complete(true);
    await activate;
    await stop;
    expect(native.calls, isNot(contains('muted:false')));
    expect(native.calls, isNot(contains('play')));
    expect(player.hasSession, false);
  });
}
