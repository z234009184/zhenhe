import 'dart:async';
import 'package:flutter/material.dart';
import '../../../data/reading/reading_library.dart';

/// 页面只保存布局结果；持久化始终使用原始段落与 UTF-16 字符位置。
class ReadingPageFragment {
  const ReadingPageFragment({
    required this.paragraph,
    required this.start,
    required this.end,
    required this.sourceTop,
    required this.top,
    required this.height,
    required this.painter,
  });
  final int paragraph, start, end;
  final double sourceTop, top, height;
  final TextPainter painter;
}

class ReadingPage {
  final fragments = <ReadingPageFragment>[];
  double used = 0;
  ReadingPosition position(String chapterUrl) => ReadingPosition(
    chapterUrl: chapterUrl,
    paragraph: fragments.isEmpty ? 0 : fragments.first.paragraph,
    offset: fragments.isEmpty ? 0 : fragments.first.start,
  );
}

class ReadingPagination {
  ReadingPagination._(this.pages, this._painters);
  final List<ReadingPage> pages;
  final List<TextPainter> _painters;
  void dispose() {
    for (final painter in _painters) {
      painter.dispose();
    }
  }

  int pageFor(ReadingPosition? position) {
    if (position == null) return 0;
    for (var i = pages.length - 1; i >= 0; i--) {
      final p = pages[i].position(position.chapterUrl);
      if (p.paragraph < position.paragraph ||
          (p.paragraph == position.paragraph && p.offset <= position.offset)) {
        return i;
      }
    }
    return 0;
  }

  /// 只绘制原段落的行切片，避免对子串重新排版导致断字、重复或缺行。
  static Future<ReadingPagination?> build({
    required List<String> paragraphs,
    required TextStyle style,
    required double width,
    required double height,
    required TextScaler scaler,
    required TextDirection direction,
    required bool Function() cancelled,
  }) async {
    final pages = <ReadingPage>[ReadingPage()];
    final painters = <TextPainter>[];
    var linesSinceYield = 0;
    var published = false;
    try {
      for (var index = 0; index < paragraphs.length; index++) {
        if (cancelled()) {
          return null;
        }
        final text = paragraphs[index];
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: direction,
          textScaler: scaler,
        )..layout(maxWidth: width);
        painters.add(painter);
        final lines = painter.computeLineMetrics();
        var start = 0;
        for (var lineIndex = 0; lineIndex < lines.length; lineIndex++) {
          final line = lines[lineIndex];
          final top = lineIndex == 0 ? 0.0 : line.baseline - line.ascent;
          final bottom = lineIndex + 1 < lines.length
              ? lines[lineIndex + 1].baseline - lines[lineIndex + 1].ascent
              : painter.height;
          final lineHeight = bottom - top;
          final next = lineIndex + 1 < lines.length
              ? painter
                    .getLineBoundary(
                      painter.getPositionForOffset(
                        Offset(
                          lines[lineIndex + 1].left + .1,
                          lines[lineIndex + 1].baseline -
                              lines[lineIndex + 1].ascent / 2,
                        ),
                      ),
                    )
                    .start
              : text.length;
          var page = pages.last;
          if (page.fragments.isNotEmpty && page.used + lineHeight > height) {
            page = ReadingPage();
            pages.add(page);
          }
          final previous = page.fragments.isEmpty ? null : page.fragments.last;
          // 同页同段合并为一次绘制，避免每一行重复绘制整个长段落。
          if (previous != null && previous.paragraph == index) {
            page.fragments[page.fragments.length - 1] = ReadingPageFragment(
              paragraph: index,
              start: previous.start,
              end: next,
              sourceTop: previous.sourceTop,
              top: previous.top,
              height: previous.height + lineHeight,
              painter: painter,
            );
          } else {
            page.fragments.add(
              ReadingPageFragment(
                paragraph: index,
                start: start,
                end: next,
                sourceTop: top,
                top: page.used,
                height: lineHeight,
                painter: painter,
              ),
            );
          }
          page.used += lineHeight;
          start = next;
          if (++linesSinceYield >= 80) {
            linesSinceYield = 0;
            await Future<void>.delayed(Duration.zero);
            if (cancelled()) {
              return null;
            }
          }
        }
        pages.last.used += 20;
        // 每个段落也让出事件循环，允许切章和销毁及时取消。
        await Future<void>.delayed(Duration.zero);
      }
      if (cancelled()) {
        return null;
      }
      published = true;
      return ReadingPagination._(pages, painters);
    } finally {
      if (!published) {
        for (final painter in painters) {
          painter.dispose();
        }
      }
    }
  }
}

class ReadingPagePainter extends CustomPainter {
  ReadingPagePainter(this.page);
  final ReadingPage page;
  @override
  void paint(Canvas canvas, Size size) {
    for (final fragment in page.fragments) {
      canvas.save();
      canvas.clipRect(
        Rect.fromLTWH(0, fragment.top, size.width, fragment.height),
      );
      fragment.painter.paint(
        canvas,
        Offset(0, fragment.top - fragment.sourceTop),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(ReadingPagePainter oldDelegate) =>
      oldDelegate.page != page;
}
