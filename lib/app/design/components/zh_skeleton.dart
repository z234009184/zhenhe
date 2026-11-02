import 'package:flutter/material.dart';

import '../tokens/zh_colors.dart';
import '../tokens/zh_metrics.dart';

/// 尊重系统减少动态效果设置的骨架占位。
class ZhSkeleton extends StatefulWidget {
  const ZhSkeleton({
    super.key,
    this.width,
    required this.height,
    this.radius = ZhRadius.card,
  });
  final double? width;
  final double height;
  final double radius;

  @override
  State<ZhSkeleton> createState() => _ZhSkeletonState();
}

class _ZhSkeletonState extends State<ZhSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    // 骨架闪烁放慢到约 1 秒，避免过快的明暗跳动。
    duration: ZhMotion.normal * 4,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return Semantics(
      label: '加载中',
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) => Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: Color.lerp(
              c.surface,
              c.elevated,
              ZhMotion.curve.transform(_controller.value),
            ),
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        ),
      ),
    );
  }
}
