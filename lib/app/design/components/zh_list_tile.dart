import 'package:flutter/material.dart';

import '../tokens/zh_colors.dart';
import '../tokens/zh_metrics.dart';
import '../tokens/zh_typography.dart';

/// 自适应文字高度的设置项和列表行。
class ZhListTile extends StatelessWidget {
  const ZhListTile({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.destructive = false,
  });
  final String title;
  final String? subtitle;
  final IconData? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return Semantics(
      button: onTap != null,
      child: Material(
        color: c.surface,
        animationDuration: ZhMotion.fast,
        child: InkWell(
          onTap: onTap,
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
                vertical: ZhSpace.md,
              ),
              child: Row(
                children: [
                  if (leading != null) ...[
                    Icon(
                      leading,
                      size: ZhSpace.xl,
                      color: destructive ? c.error : c.textSecondary,
                    ),
                    const SizedBox(width: ZhSpace.md),
                  ],
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: ZhTypography.body(c).copyWith(
                            color: destructive ? c.error : c.textPrimary,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: ZhSpace.xs),
                          Text(subtitle!, style: ZhTypography.callout(c)),
                        ],
                      ],
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: ZhSpace.md),
                    trailing!,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
