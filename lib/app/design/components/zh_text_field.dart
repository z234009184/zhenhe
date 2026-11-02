import 'package:flutter/material.dart';

import '../tokens/zh_colors.dart';
import '../tokens/zh_metrics.dart';
import '../tokens/zh_typography.dart';

/// 固定输入区域高度，错误说明在输入区域下方独立排布。
class ZhTextField extends StatelessWidget {
  const ZhTextField({
    super.key,
    this.controller,
    this.hint,
    this.prefixIcon,
    this.suffix,
    this.errorText,
    this.obscureText = false,
    this.keyboardType,
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
  });

  final TextEditingController? controller;
  final String? hint;
  final IconData? prefixIcon;
  final Widget? suffix;
  final String? errorText;
  final bool obscureText;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    final hasError = errorText != null;
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(ZhRadius.card),
      borderSide: BorderSide(color: color),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: ZhSize.input,
          child: Semantics(
            label: hint ?? '输入框',
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              obscureText: obscureText,
              keyboardType: keyboardType,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              style: ZhTypography.body(c),
              cursorColor: c.brand,
              cursorErrorColor: c.error,
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: ZhTypography.body(c).copyWith(color: c.textTertiary),
                filled: true,
                fillColor: c.surface,
                hoverColor: c.elevated,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: ZhSpace.lg,
                  vertical: ZhSpace.sm,
                ),
                prefixIcon: prefixIcon == null
                    ? null
                    : Icon(
                        prefixIcon,
                        size: ZhSpace.xl,
                        color: c.textSecondary,
                      ),
                suffixIcon: suffix,
                suffixIconColor: c.textSecondary,
                border: border(c.divider),
                enabledBorder: border(hasError ? c.error : c.divider),
                disabledBorder: border(c.divider),
                focusedBorder: border(hasError ? c.error : c.brand),
                errorBorder: border(c.error),
                focusedErrorBorder: border(c.error),
              ),
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: ZhSpace.xs),
          Semantics(
            liveRegion: true,
            child: Text(
              errorText!,
              style: ZhTypography.caption(c).copyWith(color: c.error),
            ),
          ),
        ],
      ],
    );
  }
}
