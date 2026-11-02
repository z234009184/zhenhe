import 'package:flutter/material.dart';

import '../tokens/zh_colors.dart';
import '../tokens/zh_metrics.dart';

/// 图标操作的提示文案同时用于无障碍标签。
class ZhIconButton extends StatelessWidget {
  const ZhIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onPressed,
    this.size = ZhSpace.xl,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return Tooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: Semantics(
        label: tooltip,
        button: true,
        enabled: onPressed != null,
        onTap: onPressed,
        child: SizedBox.square(
          dimension: ZhSize.minTap,
          child: Material(
            color: c.surface.withAlpha(0),
            shape: const CircleBorder(),
            child: InkWell(
              onTap: onPressed,
              excludeFromSemantics: true,
              customBorder: const CircleBorder(),
              focusColor: c.divider,
              hoverColor: c.divider,
              highlightColor: c.divider,
              splashColor: c.divider,
              child: Icon(
                icon,
                size: size,
                color: onPressed == null ? c.textTertiary : c.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
