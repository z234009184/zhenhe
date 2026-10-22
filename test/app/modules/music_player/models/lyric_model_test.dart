import 'dart:collection';

import 'package:zhenhe/app/modules/music_player/models/lyric_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('歌词定位保留提前 50ms、重复时间和前后跳转语义', () {
    final lines = [
      LyricLine(time: 1, text: '一'),
      LyricLine(time: 2, text: '二'),
      LyricLine(time: 2, text: '译文'),
      LyricLine(time: 8, text: '三'),
    ];
    for (final time in [-1.0, 0.94, 0.95, 1.0, 1.94, 1.95, 8.0, 99.0]) {
      final expected = lines.lastIndexWhere((line) => time >= line.time - 0.05);
      expect(LrcParser.getCurrentIndex(lines, time), expected);
    }
    expect(LrcParser.getCurrentIndex([], 0), -1);
  });

  test('长歌词的单次定位只读取对数级条目', () {
    final lines = _CountingLyrics(10000);
    expect(LrcParser.getCurrentIndex(lines, 1), 1);
    expect(lines.reads, lessThanOrEqualTo(15));
  });
}

class _CountingLyrics extends ListBase<LyricLine> {
  _CountingLyrics(this.length);
  @override
  int length;
  int reads = 0;

  @override
  LyricLine operator [](int index) {
    reads++;
    return LyricLine(time: index.toDouble(), text: '$index');
  }

  @override
  void operator []=(int index, LyricLine value) => throw UnsupportedError('只读');
}
