import 'package:flutter/material.dart';

import '../tokens/zh_colors.dart';
import '../tokens/zh_metrics.dart';

/// 内容分区的轻彩底面。只装饰容器，不影响子内容的语义和交互。
class ZhAmbientSurface extends StatelessWidget {
  const ZhAmbientSurface({
    super.key,
    required this.child,
    required this.accent,
    this.secondaryAccent,
    this.padding = const EdgeInsets.all(ZhSpace.xl),
    this.radius,
  });

  final Widget child;
  final Color accent;
  final Color? secondaryAccent;
  final EdgeInsetsGeometry padding;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius ?? ZhRadius.hero),
        border: Border.all(color: accent.withValues(alpha: 0.18)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(accent.withValues(alpha: 0.13), c.surface),
            Color.alphaBlend(
              (secondaryAccent ?? accent).withValues(alpha: 0.04),
              c.surface,
            ),
          ],
        ),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}
