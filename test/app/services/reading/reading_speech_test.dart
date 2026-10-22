import 'package:zhenhe/app/data/reading/reading_speech.dart';
import 'package:characters/characters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('音频时间估算位置保持字素边界并限制在当前片段', () {
    final timing = ReadingSpeechTiming('甲👨‍👩‍👧‍👦乙é丙');
    final text = '甲👨‍👩‍👧‍👦乙é丙';
    final boundaries = <int>[];
    var end = 0;
    for (final grapheme in text.characters) {
      boundaries.add(end);
      end += grapheme.length;
    }
    for (var second = 0; second <= 12; second++) {
      final offset = timing.offsetAt(
        Duration(seconds: second),
        const Duration(seconds: 10),
      );
      expect(boundaries, contains(offset));
      expect(offset, lessThan(text.length));
    }
    expect(
      timing.offsetAt(const Duration(seconds: 4), const Duration(seconds: 10)),
      boundaries[2],
    );
    expect(timing.offsetAt(const Duration(seconds: 9), Duration.zero), 0);
    expect(ReadingSpeechTiming('').offsetAt(Duration.zero, Duration.zero), 0);
  });
  test('中文长段与表情分片无遗漏和重复', () {
    final paragraphs = ['故事开始。你好😀，世界！' * 22, '下一段有一些稍长的文字，仍然应该完整保留。' * 15];
    final chunks = splitReadingSpeech(paragraphs, maxLength: 37);
    for (var paragraph = 0; paragraph < paragraphs.length; paragraph++) {
      final pieces = chunks.where((item) => item.paragraph == paragraph);
      expect(pieces.map((item) => item.text).join(), paragraphs[paragraph]);
      for (final item in pieces) {
        expect(item.text.length, lessThanOrEqualTo(37));
        expect(item.text.runes.toList(), isNotEmpty);
        expect(
          item.text.codeUnitAt(0),
          isNot(inInclusiveRange(0xDC00, 0xDFFF)),
        );
        expect(
          item.text.codeUnitAt(item.text.length - 1),
          isNot(inInclusiveRange(0xD800, 0xDBFF)),
        );
      }
    }
  });

  test('组合表情与变音字不会在字素中间切开', () {
    const text = '你好👨‍👩‍👧‍👦，再见é。你好👨‍👩‍👧‍👦。';
    final chunks = splitReadingSpeech([text], maxLength: 9);
    expect(chunks.map((chunk) => chunk.text).join(), text);
    final boundaries = <int>{0};
    var offset = 0;
    for (final grapheme in text.characters) {
      offset += grapheme.length;
      boundaries.add(offset);
    }
    for (final chunk in chunks) {
      expect(boundaries, contains(chunk.start));
      expect(boundaries, contains(chunk.end));
    }
  });

  test('听书位置与偏好往返并兼容缺省字段', () {
    const position = ReadingSpeechPosition(
      bookId: 'book',
      chapterUrl: 'chapter',
      paragraph: 3,
      offset: 12,
    );
    final restored = ReadingSpeechPosition.fromJson(position.toJson());
    expect(restored.paragraph, 3);
    expect(restored.offset, 12);
    final settings = ReadingSpeechSettings.fromJson({});
    expect(settings.rate, .5);
    expect(settings.onlineRate, 1);
    expect(settings.mode, ReadingSpeechMode.online);
    expect(settings.voice, isEmpty);
    expect(
      ReadingSpeechSettings.fromJson(
        const ReadingSpeechSettings(
          rate: .7,
          voice: {'name': 'voice'},
        ).toJson(),
      ).voice['name'],
      'voice',
    );
  });
}
