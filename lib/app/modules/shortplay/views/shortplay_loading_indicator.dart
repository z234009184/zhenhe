import 'dart:async';
import 'package:flutter/cupertino.dart';
import '../../../design/colors/app_colors.dart';

/// 目录与播放准备共用轻量加载样式，响应系统减少动态效果设置。
class ShortplayLoadingIndicator extends StatelessWidget {
  const ShortplayLoadingIndicator({super.key, required this.label, this.color});

  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? AppColors.primary.withValues(alpha: .8);
    return Semantics(
      label: label,
      child: SizedBox.square(
        dimension: 20,
        child: MediaQuery.disableAnimationsOf(context)
            ? CupertinoActivityIndicator.partiallyRevealed(
                radius: 9,
                color: tint,
                progress: .75,
              )
            : CupertinoActivityIndicator(radius: 9, color: tint),
      ),
    );
  }
}

/// 仅延迟提示的出现，不延迟播放；短暂交接完成后不闪一下加载动画。
class ShortplayDelayedLoadingIndicator extends StatefulWidget {
  const ShortplayDelayedLoadingIndicator({
    super.key,
    required this.label,
    this.color,
  });
  final String label;
  final Color? color;
  @override
  State<ShortplayDelayedLoadingIndicator> createState() =>
      _DelayedLoadingState();
}

class _DelayedLoadingState extends State<ShortplayDelayedLoadingIndicator> {
  Timer? _timer;
  bool _visible = false;
  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 200), () {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  Widget build(BuildContext context) => _visible
      ? ShortplayLoadingIndicator(label: widget.label, color: widget.color)
      : const SizedBox.shrink();
  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
