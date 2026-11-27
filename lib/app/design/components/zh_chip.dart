import 'package:flutter/material.dart';

import '../tokens/zh_colors.dart';
import '../tokens/zh_metrics.dart';
import '../tokens/zh_typography.dart';

/// 分类与筛选使用的胶囊标签。
class ZhChip extends StatelessWidget {
  const ZhChip({
    super.key,
    this.accent,
    required this.label,
    this.selected = false,
    this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    final activeColor = accent ?? c.brand;
    return Semantics(
      button: true,
      label: label,
      selected: selected,
      enabled: onTap != null,
      onTap: onTap,
      child: Material(
        color: selected ? activeColor : c.surface,
        shape: const StadiumBorder(),
        animationDuration: ZhMotion.fast,
        child: InkWell(
          onTap: onTap,
          excludeFromSemantics: true,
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
                horizontal: ZhSpace.md,
                vertical: ZhSpace.sm,
              ),
              // 最小高度会传给文字，需居中避免字形贴在框顶部。
              child: Center(
                widthFactor: 1,
                child: ExcludeSemantics(
                  child: Text(
                    label,
                    style: ZhTypography.callout(c).copyWith(
                      color: onTap == null
                          ? c.textTertiary
                          : selected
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
    );
  }
}
