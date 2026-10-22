import 'dart:async';

import 'package:zhenhe/app/modules/music_player/models/track_model.dart';
import 'package:zhenhe/app/modules/music_player/services/music_audio_service.dart';
import 'package:zhenhe/app/services/media_playback_coordinator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('并发切歌只启动最新音源且 completed 只触发一次', () async {
    final player = _FakeAudioPlayer();
    final service = MusicAudioService(
      player: player,
      mediaCoordinator: MediaPlaybackCoordinator(isMobilePlatform: false),
    );
    service.onInit();

    var completedCount = 0;
    service.onPlayCompleted = () => completedCount++;
    final firstTrack = Track(
      uid: 'first',
      source: 'netease',
      title: '第一首',
      artist: '歌手',
    );
    final secondTrack = Track(
      uid: 'second',
      source: 'qq',
      title: '第二首',
      artist: '歌手',
    );

    final firstPlay = service.play(
      'https://audio.test/first.mp3',
      track: firstTrack,
    );
    await _waitUntil(() => player.loadedUrls.isNotEmpty);

    await service.play('https://audio.test/second.m4a', track: secondTrack);
    player.completeFirstLoad();
    await firstPlay;

    expect(player.loadedUrls, [
      'https://audio.test/first.mp3',
      'https://audio.test/second.m4a',
    ]);
    expect(player.playCalls, 1);
    expect(service.currentTrack.value, secondTrack);

    player.emitState(PlayerState(false, ProcessingState.completed));
    player.emitState(PlayerState(false, ProcessingState.completed));
    await Future<void>.delayed(Duration.zero);
    expect(completedCount, 1);

    service.onClose();
    await Future<void>.delayed(Duration.zero);
  });
  test('准备新曲立即撤销旧音源加载，清空旧进度且不启动旧音频', () async {
    final player = _FakeAudioPlayer();
    final service = MusicAudioService(
      player: player,
      mediaCoordinator: MediaPlaybackCoordinator(isMobilePlatform: false),
    );
    service.onInit();
    final first = service.play('https://audio.test/first.mp3');
    await _waitUntil(() => player.loadedUrls.isNotEmpty);
    service.position.value = const Duration(seconds: 60);
    service.duration.value = const Duration(minutes: 3);
    final next = Track(uid: 'next', source: 'qq', title: '新曲', artist: '歌手');
    await service.prepareTrack(next);
    player.completeFirstLoad();
    await first;
    expect(service.currentTrack.value, next);
    expect(service.position.value, Duration.zero);
    expect(service.duration.value, Duration.zero);
    expect(player.playCalls, 0);
    service.onClose();
    await Future<void>.delayed(Duration.zero);
  });
}

Future<void> _waitUntil(bool Function() condition) async {
  for (var attempt = 0; attempt < 20; attempt++) {
    if (condition()) return;
    await Future<void>.delayed(Duration.zero);
  }
  fail('等待条件超时');
}

class _FakeAudioPlayer extends AudioPlayer {
  final _playerStateController = StreamController<PlayerState>.broadcast(
    sync: true,
  );
  final _positionController = StreamController<Duration>.broadcast(sync: true);
  final _durationController = StreamController<Duration?>.broadcast(sync: true);
  final _bufferedController = StreamController<Duration>.broadcast(sync: true);
  final _firstLoadCompleter = Completer<Duration?>();

  final List<String> loadedUrls = [];
  var playCalls = 0;
  var _state = PlayerState(false, ProcessingState.idle);

  @override
  Stream<PlayerState> get playerStateStream => _playerStateController.stream;

  @override
  Stream<Duration> get positionStream => _positionController.stream;

  @override
  Stream<Duration?> get durationStream => _durationController.stream;

  @override
  Stream<Duration> get bufferedPositionStream => _bufferedController.stream;

  @override
  bool get playing => _state.playing;

  @override
  ProcessingState get processingState => _state.processingState;

  @override
  Duration get position => Duration.zero;

  @override
  Duration get bufferedPosition => Duration.zero;

  @override
  Duration? get duration => const Duration(minutes: 3);

  @override
  double get speed => 1;

  @override
  Future<Duration?> setUrl(
    String url, {
    Map<String, String>? headers,
    Duration? initialPosition,
    bool preload = true,
    dynamic tag,
  }) {
    loadedUrls.add(url);
    if (loadedUrls.length == 1) return _firstLoadCompleter.future;
    return Future.value(duration);
  }

  void completeFirstLoad() {
    if (!_firstLoadCompleter.isCompleted) {
      _firstLoadCompleter.complete(duration);
    }
  }

  void emitState(PlayerState state) {
    _state = state;
    _playerStateController.add(state);
  }

  @override
  Future<void> play() async {
    playCalls++;
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> dispose() async {
    await _playerStateController.close();
    await _positionController.close();
    await _durationController.close();
    await _bufferedController.close();
    await super.dispose();
  }
}
