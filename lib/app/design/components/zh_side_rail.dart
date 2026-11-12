import 'dart:ui';

import 'package:flutter/material.dart';

import '../tokens/zh_colors.dart';
import '../tokens/zh_metrics.dart';
import '../tokens/zh_typography.dart';
import 'zh_bottom_bar.dart';

class ZhSideRail extends StatelessWidget {
  const ZhSideRail({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    this.extended = false,
  });

  final List<ZhNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final bool extended;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: ZhBlur.sigma, sigmaY: ZhBlur.sigma),
        child: Material(
          color: c.bg.withValues(alpha: ZhBlur.overlayOpacity),
          child: SafeArea(
            right: false,
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(ZhSpace.sm),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < items.length; i++) _item(context, i),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(BuildContext context, int index) {
    final c = ZhColors.of(context);
    final item = items[index];
    final selected = index == currentIndex;
    final accent = item.accent ?? c.brand;
    final color = selected ? accent : c.textTertiary;
    return Tooltip(
      message: item.label,
      excludeFromSemantics: true,
      child: Semantics(
        label: item.label,
        selected: selected,
        button: true,
        onTap: () => onTap(index),
        child: InkWell(
          onTap: () => onTap(index),
          excludeFromSemantics: true,
          borderRadius: BorderRadius.circular(ZhRadius.card),
          focusColor: c.divider,
          hoverColor: c.divider,
          highlightColor: c.divider,
          splashColor: c.divider,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: ZhSize.minTap,
              minHeight: ZhSize.minTap,
            ),
            child: AnimatedContainer(
              duration: ZhMotion.fast,
              width: extended ? ZhSize.expandedRail : null,
              margin: const EdgeInsets.symmetric(vertical: ZhSpace.xs),
              decoration: BoxDecoration(
                color: selected
                    ? accent.withValues(alpha: 0.12)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(ZhRadius.card),
                border: Border.all(
                  color: selected
                      ? accent.withValues(alpha: 0.2)
                      : Colors.transparent,
                ),
              ),
              padding: const EdgeInsets.all(ZhSpace.md),
              child: ExcludeSemantics(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      selected ? item.selectedIcon : item.icon,
                      size: ZhSpace.xl,
                      color: color,
                    ),
                    if (extended) ...[
                      const SizedBox(width: ZhSpace.md),
                      Flexible(
                        child: Text(
                          item.label,
                          style: ZhTypography.body(c).copyWith(
                            color: color,
                            fontWeight: selected
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
