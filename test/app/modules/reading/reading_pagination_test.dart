import 'package:zhenhe/app/data/reading/reading_library.dart';
import 'package:zhenhe/app/modules/reading/views/reading_pagination.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('新设置默认仿真，旧设置保留明确模式与原排版', () {
    expect(const ReadingSettings().readingMode, 'simulation');
    final old = ReadingSettings.fromJson({'fontSize': 26, 'palette': 'paper'});
    expect(old.readingMode, 'simulation');
    expect(
      ReadingSettings.fromJson({'readingMode': 'paged'}).readingMode,
      'paged',
    );
    final value = ReadingSettings.fromJson(
      old.copyWith(readingMode: 'scroll').toJson(),
    );
    expect(value.fontSize, 26);
    expect(value.palette, 'paper');
    expect(value.readingMode, 'scroll');
    for (final mode in ReadingSettings.modes) {
      expect(
        ReadingSettings.fromJson(
          value.copyWith(readingMode: mode).toJson(),
        ).readingMode,
        mode,
      );
    }
    expect(
      ReadingSettings.fromJson({'readingMode': 'unknown'}).readingMode,
      'simulation',
    );
  });
  test('分页覆盖长段落、中英文及表情，正文无重复遗漏', () async {
    final paragraphs = [
      '山间的故事。' * 200,
      'Hello 👨‍👩‍👧‍👦 café e\u0301 世界 🌻 ' * 80,
      '最后一行。',
    ];
    for (final width in [180.0, 700.0]) {
      for (final scale in [1.0, 2.0]) {
        final layout = (await ReadingPagination.build(
          paragraphs: paragraphs,
          style: const TextStyle(fontSize: 22, height: 1.8),
          width: width,
          height: 420,
          scaler: TextScaler.linear(scale),
          direction: TextDirection.ltr,
          cancelled: () => false,
        ))!;
        final recovered = List.filled(paragraphs.length, '');
        for (final page in layout.pages) {
          expect(
            page.fragments.last.top + page.fragments.last.height,
            lessThanOrEqualTo(420.01),
          );
          for (final f in page.fragments) {
            expect(f.start, lessThanOrEqualTo(f.end));
            recovered[f.paragraph] += paragraphs[f.paragraph].substring(
              f.start,
              f.end,
            );
          }
        }
        expect(recovered, paragraphs);
        const anchor = ReadingPosition(
          chapterUrl: 'c',
          paragraph: 1,
          offset: 160,
        );
        final visible = layout.pages[layout.pageFor(anchor)].fragments;
        expect(
          visible.any((f) => f.paragraph == 1 && f.start <= 160 && f.end > 160),
          isTrue,
        );
        layout.dispose();
      }
    }
  });
  test('取消长章节布局不发布结果，空章节仍有可操作页面', () async {
    var checks = 0;
    final result = await ReadingPagination.build(
      paragraphs: List.filled(100, '测试正文' * 20),
      style: const TextStyle(fontSize: 20),
      width: 240,
      height: 400,
      scaler: TextScaler.noScaling,
      direction: TextDirection.ltr,
      cancelled: () => ++checks > 3,
    );
    expect(result, isNull);
    final empty = (await ReadingPagination.build(
      paragraphs: [],
      style: const TextStyle(fontSize: 20),
      width: 240,
      height: 400,
      scaler: TextScaler.noScaling,
      direction: TextDirection.ltr,
      cancelled: () => false,
    ))!;
    expect(empty.pages.length, 1);
    empty.dispose();
  });
}
