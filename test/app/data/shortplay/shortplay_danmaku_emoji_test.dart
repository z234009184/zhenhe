import 'package:zhenhe/app/data/shortplay/shortplay_danmaku_emoji.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:ui' as ui;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('混合文字、连续表情、未知代码和Unicode内容均保留', () {
    final runs = splitShortplayDanmakuEmoji('好看[笑哭][赞]🙂[未知]结尾');
    expect(runs.map((r) => r.text).whereType<String>().join(), '好看🙂[未知]结尾');
    expect(runs.where((r) => r.isEmoji).map((r) => r.asset), [
      'assets/shortplay_danmaku_emoji/20.webp',
      'assets/shortplay_danmaku_emoji/32.webp',
    ]);
    expect(runs.where((r) => r.isEmoji).map((r) => r.fallback).join(), '😂👍');
    expect(splitShortplayDanmakuEmoji('未闭合[微笑').single.text, '未闭合[微笑');
    expect(splitShortplayDanmakuEmoji(''), isEmpty);
  });
  test('未知表情前后文字不会丢失，所有映射均可从应用资源解码', () async {
    expect(
      splitShortplayDanmakuEmoji(
        '[未知]前[微笑]后[未知2]',
      ).map((r) => r.text ?? r.fallback).join(),
      '[未知]前😊后[未知2]',
    );
    for (final tag in shortplayDanmakuEmojiMap.keys) {
      final data = await rootBundle.load(shortplayDanmakuEmojiAsset(tag)!);
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      final frame = await codec.getNextFrame();
      expect(frame.image.width, greaterThan(0), reason: tag);
      expect(frame.image.height, greaterThan(0), reason: tag);
      frame.image.dispose();
      codec.dispose();
    }
  });
}
