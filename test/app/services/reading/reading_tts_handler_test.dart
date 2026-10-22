import 'package:zhenhe/app/services/reading/reading_tts_handler.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('system media commands forward to the speech owner', () async {
    var plays = 0, pauses = 0, stops = 0, skipped = 0;
    final handler = ReadingTtsHandler(
      onPlay: () async {
        plays++;
      },
      onPause: () async {
        pauses++;
      },
      onStop: () async {
        stops++;
      },
      onSkip: (delta) async {
        skipped += delta;
      },
    );
    handler.publish(
      id: 'book/chapter',
      book: '书名',
      chapter: '第一章',
      playing: true,
    );
    expect(handler.mediaItem.value?.title, '第一章');
    expect(handler.playbackState.value.playing, isTrue);
    await handler.pause();
    await handler.play();
    await handler.skipToNext();
    await handler.skipToPrevious();
    await handler.onTaskRemoved();
    await handler.onNotificationDeleted();
    expect((plays, pauses, stops, skipped), (1, 1, 2, 0));
  });
}
