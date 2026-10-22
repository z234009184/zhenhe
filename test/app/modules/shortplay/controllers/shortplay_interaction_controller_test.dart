import 'dart:async';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_interaction_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_player_environment.dart';
import 'package:flutter_test/flutter_test.dart';
import 'shortplay_playback_controller_test.dart' show FakePlayer, source;

class FakeEnvironment implements ShortplayPlayerEnvironment {
  double brightness = .5, volume = .4;
  final values = <double>[];
  final orientations = <bool>[];
  Completer<void>? writing;
  int restores = 0;
  @override
  Future<double> readBrightness() async => brightness;
  @override
  Future<double> readVolume() async => volume;
  @override
  Future<void> setBrightness(double value) async {
    await writing?.future;
    brightness = value;
    values.add(value);
  }

  @override
  Future<void> setVolume(double value) async => volume = value;
  @override
  Future<void> setLandscape(bool value) async => orientations.add(value);
  @override
  Future<void> restore() async {
    brightness = .5;
    restores++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeEnvironment env;
  late FakePlayer native;
  late ShortplayPlaybackController player;
  late ShortplayInteractionController c;
  String episode = 'first';
  setUp(() async {
    episode = 'first';
    env = FakeEnvironment();
    native = FakePlayer();
    player = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    await player.start(source, episodeId: episode);
    native.event('progress', {'positionMs': 10000, 'durationMs': 68000});
    c = ShortplayInteractionController(
      environment: env,
      player: () => player,
      episodeId: () => episode,
    );
  });
  tearDown(() async {
    await c.close();
    await player.stop();
    await native.stream.close();
  });
  test('水平拖动只预览，松手一次定位并保留暂停，切集后旧拖动不提交', () async {
    await player.pause();
    c.beginSeek(400);
    c.updateSeek(100);
    expect(c.seekPreviewMs.value, 27000);
    expect(native.seekPosition, isNull);
    await c.finishSeek();
    expect(native.seekPosition, 27000);
    expect(player.wantsToPlay, false);
    c.beginSeek(400);
    c.updateSeek(-300);
    expect(c.seekPreviewMs.value, 0);
    episode = 'second';
    await c.finishSeek();
    expect(native.seekPosition, 27000);
  });
  test('亮度写入串行合并，关闭等写完再恢复，没有迟到覆盖', () async {
    await c.beginLevel(brightness: true, height: 800);
    env.writing = Completer<void>();
    c.updateLevel(-80);
    c.updateLevel(-80);
    c.updateLevel(-80);
    expect(c.levelValue.value, closeTo(.8, .001));
    final closing = c.close();
    env.writing!.complete();
    await closing;
    expect(env.brightness, .5);
    c.updateLevel(-80);
    expect(env.restores, 1);
  });
  test('音量越界裁剪，横屏切换和恢复不改变播放会话', () async {
    await c.beginLevel(brightness: false, height: 400);
    c.updateLevel(-1000);
    c.endGesture();
    await c.setLandscape(true);
    expect(c.isLandscape.value, true);
    await c.setLandscape(false);
    expect(env.orientations, [true, false]);
    expect(env.volume, 1);
    expect(native.calls.where((call) => call == 'create').length, 1);
    expect(player.playing.value, true);
  });
  test('旧定位返回不能清掉新拖动预览，后台丢弃尚未写入的平台目标', () async {
    native.pendingSeek = Completer<void>();
    c.beginSeek(400);
    c.updateSeek(80);
    final firstSeek = c.finishSeek();
    c.beginSeek(400);
    c.updateSeek(-20);
    expect(c.seekPreviewMs.value, 6600);
    native.pendingSeek!.complete();
    await firstSeek;
    expect(c.seekPreviewMs.value, 6600);
    await c.finishSeek();
    await c.beginLevel(brightness: true, height: 800);
    env.writing = Completer<void>();
    c.updateLevel(-80);
    c.updateLevel(-80);
    c.setForeground(false);
    env.writing!.complete();
    await Future<void>.delayed(Duration.zero);
    expect(env.values, [.6]);
    expect(c.gestureActive.value, false);
    c.updateLevel(-80);
    expect(env.values, [.6]);
  });
}
