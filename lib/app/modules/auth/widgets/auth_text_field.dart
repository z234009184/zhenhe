import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:zhenhe/app/design/glass/app_glass_ui.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// 统一的认证输入框组件
class AuthTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final bool obscureText;
  final TextInputType? keyboardType;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSubmitted;
  final bool enabled;
  final int? maxLines;
  final FocusNode? focusNode;

  const AuthTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.obscureText = false,
    this.keyboardType,
    this.prefixIcon,
    this.suffixIcon,
    this.errorText,
    this.onChanged,
    this.onSubmitted,
    this.enabled = true,
    this.maxLines = 1,
    this.focusNode,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyle.labelMedium.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        _buildField(),
        if (errorText != null) ...[
          const SizedBox(height: 6),
          Text(
            errorText!,
            style: AppTextStyle.bodySmall.copyWith(color: AppColors.error),
          ),
        ],
      ],
    );
  }

  Widget _buildField() {
    final textStyle = AppTextStyle.bodyLarge.copyWith(
      color: AppGlassTheme.controlForeground,
    );
    final border = errorText == null
        ? null
        : Border.all(color: AppColors.error, width: 1.5);
    if (AppGlassPlatform.useNative) {
      return CupertinoTheme(
        data: CupertinoThemeData(
          brightness: Brightness.dark,
          primaryColor: AppColors.primary,
        ),
        child: AdaptiveTextField(
          controller: controller,
          focusNode: focusNode,
          placeholder: hint,
          keyboardType: keyboardType,
          obscureText: obscureText,
          enabled: enabled,
          maxLines: maxLines,
          prefixIcon: _controlIcon(prefixIcon),
          suffixIcon: _controlIcon(suffixIcon),
          style: textStyle,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          cupertinoDecoration: BoxDecoration(
            color: AppGlassTheme.controlSurface,
            borderRadius: BorderRadius.circular(16),
            border: border,
          ),
          onChanged: onChanged,
          onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: border,
      ),
      child: GlassTextField(
        controller: controller,
        focusNode: focusNode,
        placeholder: hint,
        keyboardType: keyboardType,
        obscureText: obscureText,
        enabled: enabled,
        maxLines: maxLines ?? 1,
        prefixIcon: _controlIcon(prefixIcon),
        suffixIcon: _controlIcon(suffixIcon),
        textStyle: textStyle,
        placeholderStyle: AppTextStyle.bodyLarge.copyWith(
          color: AppGlassTheme.controlMuted,
        ),
        height: maxLines == 1 ? 56 : null,
        shape: const LiquidRoundedRectangle(borderRadius: 16),
        quality: GlassQuality.standard,
        onChanged: onChanged,
        onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
      ),
    );
  }

  Widget? _controlIcon(Widget? icon) {
    if (icon == null) return null;
    return ColorFiltered(
      colorFilter: const ColorFilter.mode(
        AppGlassTheme.controlMuted,
        BlendMode.srcIn,
      ),
      child: icon,
    );
  }
}
