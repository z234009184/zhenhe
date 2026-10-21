import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

/// 仅负责把有声书播放器状态交给系统媒体会话。
class AudiobookAudioHandler extends BaseAudioHandler with SeekHandler {
  AudiobookAudioHandler(this.player) {
    _subscriptions.add(player.playerStateStream.listen((_) => publish()));
    _subscriptions.add(player.playbackEventStream.listen((_) => publish()));
    _subscriptions.add(player.speedStream.listen((_) => publish()));
    _subscriptions.add(
      player.durationStream.listen((duration) {
        final current = mediaItem.value;
        if (current != null && duration != null) {
          mediaItem.add(current.copyWith(duration: duration));
        }
      }),
    );
  }

  final AudioPlayer player;
  final _subscriptions = <StreamSubscription<dynamic>>[];
  Future<void> Function(int direction)? onSkip;

  void setChapter({
    required String id,
    required String book,
    required String chapter,
    String? author,
    String? cover,
  }) {
    final art = Uri.tryParse(cover ?? '');
    mediaItem.add(
      MediaItem(
        id: id,
        album: book,
        title: chapter,
        artist: author,
        artUri: art != null && {'http', 'https'}.contains(art.scheme)
            ? art
            : null,
        duration: player.duration,
      ),
    );
    publish();
  }

  void publish() {
    final state = player.processingState;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          if (player.playing) MediaControl.pause else MediaControl.play,
          MediaControl.stop,
          MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 3],
        processingState: switch (state) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: player.playing,
        updatePosition: player.position,
        bufferedPosition: player.bufferedPosition,
        speed: player.speed,
      ),
    );
  }

  @override
  Future<void> play() => player.play();
  @override
  Future<void> pause() => player.pause();
  @override
  Future<void> seek(Duration position) => player.seek(position);
  @override
  Future<void> stop() async {
    await player.stop();
    mediaItem.add(null);
    publish();
  }

  @override
  Future<void> skipToNext() async => onSkip?.call(1);
  @override
  Future<void> skipToPrevious() async => onSkip?.call(-1);
  @override
  Future<void> setSpeed(double speed) => player.setSpeed(speed);

  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
  }
}
