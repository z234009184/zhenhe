import 'package:flutter/material.dart';
import 'package:zhenhe/app/design/components/zh_text_field.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/tokens/zh_metrics.dart';
import 'package:zhenhe/app/design/tokens/zh_typography.dart';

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
    final c = ZhColors.of(context);
    final icon = prefixIcon;
    final useStandardField = maxLines == 1 && (icon == null || icon is Icon);
    final submit = enabled && onSubmitted != null
        ? (String _) => onSubmitted!()
        : null;

    // 公共输入组件只支持单行和 IconData；保留旧接口的多行及自定义前缀。
    final field = useStandardField
        ? ZhTextField(
            controller: controller,
            hint: hint,
            prefixIcon: icon is Icon ? icon.icon : null,
            suffix: suffixIcon,
            errorText: errorText,
            obscureText: obscureText,
            keyboardType: keyboardType,
            focusNode: focusNode,
            onChanged: enabled ? onChanged : null,
            onSubmitted: submit,
          )
        : TextField(
            controller: controller,
            focusNode: focusNode,
            enabled: enabled,
            maxLines: maxLines,
            obscureText: obscureText,
            keyboardType: keyboardType,
            onChanged: enabled ? onChanged : null,
            onSubmitted: submit,
            style: ZhTypography.body(c),
            cursorColor: c.brand,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: ZhTypography.body(c).copyWith(color: c.textTertiary),
              prefixIcon: prefixIcon,
              suffixIcon: suffixIcon,
              errorText: errorText,
              errorMaxLines: null,
              errorStyle: ZhTypography.caption(c).copyWith(color: c.error),
              filled: true,
              fillColor: c.surface,
              contentPadding: const EdgeInsets.all(ZhSpace.lg),
              enabledBorder: _border(c.divider),
              disabledBorder: _border(c.divider),
              focusedBorder: _border(c.brand),
              errorBorder: _border(c.error),
              focusedErrorBorder: _border(c.error),
            ),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: ZhTypography.callout(
            c,
          ).copyWith(color: c.textPrimary, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: ZhSpace.sm),
        Semantics(
          enabled: enabled,
          child: ExcludeFocus(
            excluding: !enabled,
            child: IgnorePointer(ignoring: !enabled, child: field),
          ),
        ),
      ],
    );
  }

  OutlineInputBorder _border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(ZhRadius.card),
    borderSide: BorderSide(color: color),
  );
}
