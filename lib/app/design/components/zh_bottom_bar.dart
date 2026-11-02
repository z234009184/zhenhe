import 'dart:ui';

import 'package:flutter/material.dart';

import '../tokens/zh_colors.dart';
import '../tokens/zh_metrics.dart';
import '../tokens/zh_typography.dart';

class ZhNavItem {
  const ZhNavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class ZhBottomBar extends StatelessWidget {
  const ZhBottomBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  final List<ZhNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: ZhBlur.sigma, sigmaY: ZhBlur.sigma),
        child: Material(
          color: c.bg.withValues(alpha: ZhBlur.overlayOpacity),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  Expanded(child: _item(context, i)),
              ],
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
    final color = selected ? c.brand : c.textTertiary;
    return Tooltip(
      message: item.label,
      excludeFromSemantics: true,
      child: Semantics(
        label: item.label,
        button: true,
        selected: selected,
        onTap: () => onTap(index),
        child: InkWell(
          onTap: () => onTap(index),
          excludeFromSemantics: true,
          focusColor: c.divider,
          hoverColor: c.divider,
          highlightColor: c.divider,
          splashColor: c.divider,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: ZhSize.minTap,
              minHeight: ZhSize.navBar,
            ),
            child: Padding(
              padding: const EdgeInsets.all(ZhSpace.xs),
              child: ExcludeSemantics(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      selected ? item.selectedIcon : item.icon,
                      color: color,
                      size: ZhSpace.xl,
                    ),
                    const SizedBox(height: ZhSpace.xs),
                    Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ZhTypography.caption(c).copyWith(color: color),
                    ),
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
