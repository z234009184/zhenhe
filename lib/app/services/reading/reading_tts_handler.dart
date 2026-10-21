import 'package:audio_service/audio_service.dart';

class ReadingTtsHandler extends BaseAudioHandler {
  ReadingTtsHandler({
    required this.onPlay,
    required this.onPause,
    required this.onStop,
    required this.onSkip,
  });

  final Future<void> Function() onPlay, onPause, onStop;
  final Future<void> Function(int delta) onSkip;

  void publish({
    required String id,
    required String book,
    required String chapter,
    required bool playing,
    bool loading = false,
  }) {
    mediaItem.add(MediaItem(id: id, album: book, title: chapter));
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.stop,
          MediaControl.skipToNext,
        ],
        androidCompactActionIndices: const [0, 1, 3],
        processingState: loading
            ? AudioProcessingState.buffering
            : AudioProcessingState.ready,
        playing: playing,
      ),
    );
  }

  @override
  Future<void> play() => onPlay();
  @override
  Future<void> pause() => onPause();
  @override
  Future<void> stop() => onStop();
  @override
  Future<void> skipToNext() => onSkip(1);
  @override
  Future<void> skipToPrevious() => onSkip(-1);

  @override
  Future<void> onTaskRemoved() => onStop();

  @override
  Future<void> onNotificationDeleted() => onStop();
}
