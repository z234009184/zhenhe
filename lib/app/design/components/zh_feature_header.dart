import 'package:flutter/material.dart';

import '../tokens/zh_colors.dart';
import '../tokens/zh_metrics.dart';
import '../tokens/zh_typography.dart';
import 'zh_ambient_surface.dart';

/// 首页的内容标题。窄屏与大字体下操作区自然换行，不固定高度。
class ZhFeatureHeader extends StatelessWidget {
  const ZhFeatureHeader({
    super.key,
    required this.title,
    this.subtitle,
    required this.icon,
    required this.accent,
    this.trailing,
    this.compact = false,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final Color accent;
  final Widget? trailing;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return ZhAmbientSurface(
      accent: accent,
      padding: EdgeInsets.all(compact ? ZhSpace.lg : ZhSpace.xl),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stackActions =
              constraints.maxWidth < 400 ||
              MediaQuery.textScalerOf(context).scale(1) > 1.4;
          final heading = Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ExcludeSemantics(
                child: Container(
                  width: ZhSize.featureIcon,
                  height: ZhSize.featureIcon,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(ZhRadius.sheet),
                  ),
                  child: Icon(icon, color: accent, size: ZhSpace.xl),
                ),
              ),
              const SizedBox(width: ZhSpace.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        title,
                        style: compact
                            ? ZhTypography.title(c)
                            : ZhTypography.display(c),
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: ZhSpace.xs),
                      Text(subtitle!, style: ZhTypography.callout(c)),
                    ],
                  ],
                ),
              ),
              if (trailing != null && !stackActions) ...[
                const SizedBox(width: ZhSpace.lg),
                trailing!,
              ],
            ],
          );
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              heading,
              if (trailing != null && stackActions) ...[
                const SizedBox(height: ZhSpace.md),
                trailing!,
              ],
            ],
          );
        },
      ),
    );
  }
}
