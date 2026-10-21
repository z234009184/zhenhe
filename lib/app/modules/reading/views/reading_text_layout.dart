import 'package:flutter/material.dart';
import '../../../data/reading/reading_library.dart';

/// 与正文 Text 使用相同排版参数，以字符位置恢复重排后的滚动位置。
class ReadingTextLayout {
  ReadingTextLayout({
    required this.paragraphs,
    required this.style,
    required this.width,
    required this.scaler,
    required this.direction,
  }) {
    double top = 0;
    for (final paragraph in paragraphs) {
      final painter = _painter(paragraph);
      offsets.add(top);
      heights.add(painter.height + gap);
      top += heights.last;
      painter.dispose();
    }
  }
  static const gap = 20.0;
  final List<String> paragraphs;
  final TextStyle style;
  final double width;
  final TextScaler scaler;
  final TextDirection direction;
  final offsets = <double>[], heights = <double>[];
  TextPainter _painter(String text) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: direction,
    textScaler: scaler,
  )..layout(maxWidth: width);
  double offsetFor(ReadingPosition position) {
    if (paragraphs.isEmpty) return 0;
    final index = position.paragraph.clamp(0, paragraphs.length - 1);
    final painter = _painter(paragraphs[index]);
    final point = painter.getOffsetForCaret(
      TextPosition(offset: position.offset.clamp(0, paragraphs[index].length)),
      Rect.zero,
    );
    painter.dispose();
    return offsets[index] + point.dy;
  }

  ReadingPosition positionAt(String chapterUrl, double offset) {
    if (paragraphs.isEmpty) return ReadingPosition(chapterUrl: chapterUrl);
    int lo = 0, hi = offsets.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) ~/ 2;
      if (offsets[mid] <= offset) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    final painter = _painter(paragraphs[lo]);
    final point = painter.getPositionForOffset(
      Offset(0, (offset - offsets[lo]).clamp(0, painter.height)),
    );
    painter.dispose();
    return ReadingPosition(
      chapterUrl: chapterUrl,
      paragraph: lo,
      offset: point.offset,
    );
  }
}
