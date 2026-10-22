import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:zhenhe/app/modules/music_player/services/audio_handler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('连续进度采样不重复推送系统通知，跳转和状态变化仍及时同步', () async {
    final player = _EventPlayer();
    final handler = MusicAudioHandler(player);
    final states = <PlaybackState>[];
    final subscription = handler.playbackState.listen(states.add);
    await Future<void>.delayed(Duration.zero);
    states.clear();

    for (var i = 1; i <= 60; i++) {
      player.currentPosition = Duration(milliseconds: i * 16);
      player.positions.add(player.currentPosition);
    }
    await Future<void>.delayed(Duration.zero);
    expect(states, isEmpty);

    player.currentPosition = const Duration(seconds: 30);
    player.events.add(PlaybackEvent(updatePosition: player.currentPosition));
    await Future<void>.delayed(Duration.zero);
    expect(states.last.updatePosition, const Duration(seconds: 30));

    player.active = true;
    player.states.add(PlayerState(true, ProcessingState.ready));
    await Future<void>.delayed(Duration.zero);
    expect(states.last.playing, isTrue);

    player.rate = 1.5;
    player.speeds.add(1.5);
    await Future<void>.delayed(Duration.zero);
    expect(states.last.speed, 1.5);

    await handler.dispose();
    final count = states.length;
    player.events.add(PlaybackEvent());
    player.states.add(PlayerState(false, ProcessingState.ready));
    await Future<void>.delayed(Duration.zero);
    expect(states.length, count);
    await subscription.cancel();
    await player.dispose();
  });
}

class _EventPlayer extends AudioPlayer {
  final positions = StreamController<Duration>.broadcast(sync: true);
  final events = StreamController<PlaybackEvent>.broadcast(sync: true);
  final states = StreamController<PlayerState>.broadcast(sync: true);
  final speeds = StreamController<double>.broadcast(sync: true);
  Duration currentPosition = Duration.zero;
  bool active = false;
  double rate = 1;
  @override
  Stream<Duration> get positionStream => positions.stream;
  @override
  Stream<PlaybackEvent> get playbackEventStream => events.stream;
  @override
  Stream<PlayerState> get playerStateStream => states.stream;
  @override
  Stream<double> get speedStream => speeds.stream;
  @override
  Stream<Duration?> get durationStream => const Stream.empty();
  @override
  Duration get position => currentPosition;
  @override
  Duration get bufferedPosition => Duration.zero;
  @override
  bool get playing => active;
  @override
  double get speed => rate;
  @override
  ProcessingState get processingState => ProcessingState.ready;

  @override
  Future<void> dispose() async {
    await positions.close();
    await events.close();
    await states.close();
    await speeds.close();
    await super.dispose();
  }
}
