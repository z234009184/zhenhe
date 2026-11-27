import 'package:flutter/material.dart';

import '../tokens/zh_colors.dart';
import '../tokens/zh_metrics.dart';
import '../tokens/zh_typography.dart';

/// 由调用方持有选中值的分段切换。
class ZhSegmented<T> extends StatelessWidget {
  const ZhSegmented({
    super.key,
    this.accent,
    required this.segments,
    required this.selected,
    required this.onChanged,
  });

  final List<(T, String)> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    final activeColor = accent ?? c.brand;
    return Material(
      color: c.surface,
      shape: const StadiumBorder(),
      child: Wrap(
        spacing: ZhSpace.xs,
        runSpacing: ZhSpace.xs,
        children: [
          for (final (value, label) in segments)
            Semantics(
              label: label,
              button: true,
              selected: value == selected,
              inMutuallyExclusiveGroup: true,
              child: Material(
                color: value == selected ? activeColor : c.surface,
                shape: const StadiumBorder(),
                animationDuration: ZhMotion.fast,
                child: InkWell(
                  onTap: () => onChanged(value),
                  customBorder: const StadiumBorder(),
                  focusColor: c.divider,
                  hoverColor: c.divider,
                  highlightColor: c.divider,
                  splashColor: c.divider,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: ZhSize.minTap,
                      minWidth: ZhSize.minTap,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: ZhSpace.lg,
                        vertical: ZhSpace.sm,
                      ),
                      // 最小高度会传给文字，需居中避免字形贴在框顶部。
                      child: Center(
                        widthFactor: 1,
                        child: ExcludeSemantics(
                          child: Text(
                            label,
                            style: ZhTypography.callout(c).copyWith(
                              color: value == selected
                                  ? c.onBrand
                                  : c.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
