import 'package:zhenhe/app/modules/profile/widgets/music_mode_entry_card.dart';
import 'package:zhenhe/app/modules/profile/widgets/reading_entry_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final width in [375.0, 768.0, 834.0, 1024.0, 1366.0]) {
    testWidgets('宽度 $width 下音乐与阅读文字左边缘对齐', (tester) async {
      await tester.binding.setSurfaceSize(Size(width, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 840),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      MusicModeEntryCard(isVip: true, onTap: () {}),
                      const SizedBox(height: 16),
                      ReadingEntryCard(onTap: () {}),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final pair in [
        ['ZHENHE MUSIC', 'ZHENHE READING'],
        ['打开音乐模式', '打开阅读世界'],
        ['热歌榜 · 多平台搜索 · 收藏与下载', '文字 · 漫画 · 有声 · 离线阅读'],
        ['进入音乐世界', '开始阅读'],
      ]) {
        expect(
          tester.getTopLeft(find.text(pair.first)).dx,
          closeTo(tester.getTopLeft(find.text(pair.last)).dx, 0.01),
          reason: '${pair.first} 与 ${pair.last} 应左对齐',
        );
      }
      expect(tester.takeException(), isNull);
    });
  }
}
