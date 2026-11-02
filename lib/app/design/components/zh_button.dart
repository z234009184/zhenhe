import 'package:flutter/material.dart';

import '../tokens/zh_colors.dart';
import '../tokens/zh_metrics.dart';
import '../tokens/zh_typography.dart';

enum ZhButtonVariant { primary, secondary, text }

/// 支持加载状态的操作按钮。
class ZhButton extends StatelessWidget {
  const ZhButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = ZhButtonVariant.primary,
    this.loading = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final ZhButtonVariant variant;
  final bool loading;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    final enabled = onPressed != null && !loading;
    final foreground = !enabled
        ? c.textTertiary
        : switch (variant) {
            ZhButtonVariant.primary => c.onBrand,
            ZhButtonVariant.secondary => c.textPrimary,
            ZhButtonVariant.text => c.brand,
          };
    final background = switch (variant) {
      ZhButtonVariant.primary => enabled ? c.brand : c.elevated,
      ZhButtonVariant.secondary => c.surface,
      ZhButtonVariant.text => Colors.transparent,
    };
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(ZhRadius.card),
      side: variant == ZhButtonVariant.secondary
          ? BorderSide(color: c.divider)
          : BorderSide.none,
    );
    return Semantics(
      button: true,
      enabled: enabled,
      onTap: enabled ? onPressed : null,
      label: label,
      value: loading ? '加载中' : null,
      child: SizedBox(
        height: ZhSize.button,
        child: Material(
          color: background,
          shape: shape,
          animationDuration: ZhMotion.fast,
          child: InkWell(
            onTap: enabled ? onPressed : null,
            customBorder: shape,
            focusColor: c.divider,
            hoverColor: c.divider,
            highlightColor: c.divider,
            splashColor: c.divider,
            excludeFromSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: ZhSpace.lg),
              child: ExcludeSemantics(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (loading) ...[
                      SizedBox.square(
                        dimension: ZhSpace.xl,
                        child: CircularProgressIndicator(
                          color: foreground,
                          strokeWidth: ZhSpace.xs,
                          semanticsLabel: '加载中',
                        ),
                      ),
                      const SizedBox(width: ZhSpace.sm),
                    ] else if (icon != null) ...[
                      Icon(icon, size: ZhSpace.xl, color: foreground),
                      const SizedBox(width: ZhSpace.sm),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ZhTypography.body(c).copyWith(color: foreground),
                      ),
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
