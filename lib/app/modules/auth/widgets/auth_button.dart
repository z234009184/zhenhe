import 'package:flutter/material.dart';
import 'package:zhenhe/app/design/components/zh_button.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/tokens/zh_metrics.dart';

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
    this.height = ZhSize.button,
  });

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    final colors = isOutlined
        ? c.copyWith(surface: backgroundColor, textPrimary: textColor)
        : c.copyWith(brand: backgroundColor, onBrand: textColor);
    return Theme(
      data: Theme.of(context).copyWith(
        extensions: [
          ...Theme.of(context).extensions.values.where((e) => e is! ZhColors),
          colors,
        ],
      ),
      child: SizedBox(
        width: width ?? double.infinity,
        height: height,
        child: ZhButton(
          label: text,
          onPressed: onPressed,
          loading: isLoading,
          variant: isOutlined
              ? ZhButtonVariant.secondary
              : ZhButtonVariant.primary,
        ),
      ),
    );
  }
}
