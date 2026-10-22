import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:flutter/material.dart';

class TabBarCustomIndicator extends Decoration {
  final double indWidth;
  final double indHeight;
  final double radius;
  final double verticalOffset;
  final Gradient? gradient;

  const TabBarCustomIndicator({
    this.indWidth = 12.0,
    this.indHeight = 4.0,
    this.radius = 2,
    this.verticalOffset = 4,
    this.gradient,
  });

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) {
    return _CustomBoxPainter(
      this,
      onChanged,
      indWidth,
      indHeight,
      radius,
      verticalOffset,
      gradient,
    );
  }
}

class _CustomBoxPainter extends BoxPainter {
  final TabBarCustomIndicator decoration;
  final double indWidth;
  final double indHeight;
  final double radius;
  final double verticalOffset;
  final Gradient? gradient;

  _CustomBoxPainter(
    this.decoration,
    VoidCallback? onChanged,
    this.indWidth,
    this.indHeight,
    this.radius,
    this.verticalOffset,
    this.gradient,
  ) : super(onChanged);

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size!;
    final newOffset = Offset(
      offset.dx + (size.width - indWidth) / 2,
      size.height - indHeight - verticalOffset,
    );
    final Rect rect = newOffset & Size(indWidth, indHeight);
    final Paint paint = Paint();

    if (gradient != null) {
      paint.shader = gradient!.createShader(rect);
    } else {
      paint.color = AppColors.primary;
    }

    paint.style = PaintingStyle.fill;

    // 绘制带阴影效果的指示器
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius)),
      paint,
    );

    // 添加微弱的阴影
    final shadowPaint = Paint()
      ..color = AppColors.primary.withValues(alpha: 0.3)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.translate(0, 1), Radius.circular(radius)),
      shadowPaint,
    );
  }
}
