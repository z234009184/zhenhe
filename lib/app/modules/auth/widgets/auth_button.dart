import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/material.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:zhenhe/app/design/glass/app_glass_ui.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// 统一的认证按钮组件
class AuthButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isOutlined;
  final Color? backgroundColor;
  final Color? textColor;
  final double? width;
  final double height;

  const AuthButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.isOutlined = false,
    this.backgroundColor,
    this.textColor,
    this.width,
    this.height = 52,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = backgroundColor ?? AppGlassTheme.controlSurface;
    final fgColor = textColor ?? AppGlassTheme.controlForeground;
    final enabled = !isLoading && onPressed != null;

    return SizedBox(
      width: width ?? double.infinity,
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final content = _buildChild(fgColor);
          if (AppGlassPlatform.useNative) {
            return AdaptiveButton.child(
              onPressed: enabled ? onPressed : null,
              enabled: enabled,
              style: AdaptiveButtonStyle.glass,
              color: bgColor,
              borderRadius: BorderRadius.circular(16),
              minSize: Size(constraints.maxWidth, height),
              child: content,
            );
          }
          return GlassButton.custom(
            onTap: enabled ? onPressed! : () {},
            enabled: enabled,
            label: text,
            width: constraints.maxWidth,
            height: height,
            shape: const LiquidRoundedRectangle(borderRadius: 16),
            style: isOutlined
                ? GlassButtonStyle.transparent
                : GlassButtonStyle.filled,
            glowColor: backgroundColor ?? AppGlassTheme.controlMuted,
            quality: GlassQuality.standard,
            child: content,
          );
        },
      ),
    );
  }

  Widget _buildChild(Color color) {
    if (isLoading) {
      return SizedBox(
        height: 24,
        width: 24,
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          valueColor: AlwaysStoppedAnimation<Color>(color),
        ),
      );
    }

    return Text(
      text,
      style: AppTextStyle.labelLarge.copyWith(
        color: color,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
