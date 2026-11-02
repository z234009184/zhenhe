import 'package:zhenhe/app/design/components/zh_button.dart';
import 'package:zhenhe/app/design/components/zh_icon_button.dart';
import 'package:zhenhe/app/design/glass/app_glass_ui.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/tokens/zh_metrics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

/// 保留旧调用接口，使用主题表面与描边的普通容器。
class LiquidGlassWidget extends StatelessWidget {
  /// 自定义子组件
  final Widget? child;

  /// 边框圆角
  final double borderRadius;

  /// 内边距
  final EdgeInsetsGeometry? padding;

  /// 外边距
  final EdgeInsetsGeometry? margin;

  /// 背景色
  final Color? backgroundColor;

  /// 边框颜色
  final Color? borderColor;

  /// 边框宽度
  final double borderWidth;

  /// 阴影
  final List<BoxShadow>? boxShadow;

  /// 点击回调
  final VoidCallback? onTap;

  /// 无障碍标签
  final String? semanticLabel;

  /// 保留旧参数兼容性；普通容器不再模糊。
  final double blurSigma;

  const LiquidGlassWidget({
    super.key,
    required this.child,
    this.borderRadius = 16,
    this.padding,
    this.margin,
    this.backgroundColor,
    this.borderColor,
    this.borderWidth = 0.5,
    this.boxShadow,
    this.onTap,
    this.semanticLabel,
    this.blurSigma = 20.0,
  });

  @override
  Widget build(BuildContext context) {
    final colors = ZhColors.of(context);
    final content = Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor ?? colors.surface,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: borderColor ?? colors.divider,
          width: borderWidth,
        ),
        boxShadow: boxShadow,
      ),
      child: child,
    );
    if (onTap == null) return content;
    final interactiveContent = GestureDetector(onTap: onTap, child: content);
    if (semanticLabel == null) return interactiveContent;
    return Tooltip(
      message: semanticLabel!,
      child: Semantics(
        button: true,
        label: semanticLabel,
        child: interactiveContent,
      ),
    );
  }
}

/// 保留旧调用接口，导航与图标操作使用 ZhIconButton，文字操作使用 ZhButton。
class LiquidGlassButton extends StatelessWidget {
  /// 导航栏操作使用图标按钮。
  final bool isNavigationAction;

  /// 按钮内容
  final Widget? child;

  /// 按钮文字
  final String? label;

  /// 兼容旧 SF Symbol 名称，映射为 Material 图标。
  final String? sfSymbol;

  /// 按钮图标
  final IconData? icon;

  /// 图标大小
  final double? iconSize;

  /// 图标颜色
  final Color? iconColor;

  /// 点击回调
  final VoidCallback? onTap;

  /// 无障碍标签，未传时优先使用 label
  final String? semanticLabel;

  /// 边框圆角
  final double borderRadius;

  /// 内边距
  final EdgeInsetsGeometry? padding;

  /// 外边距
  final EdgeInsetsGeometry? margin;

  /// 按钮最小尺寸
  final Size? minimumSize;

  /// 是否启用震动反馈
  final bool enableHapticFeedback;

  /// 强调色
  final Color? tint;

  const LiquidGlassButton({
    super.key,
    this.isNavigationAction = false,
    this.child,
    this.label,
    this.sfSymbol,
    this.icon,
    this.iconSize = 14,
    this.iconColor,
    this.onTap,
    this.semanticLabel,
    this.borderRadius = 16,
    this.padding,
    this.margin,
    this.minimumSize,
    this.enableHapticFeedback = true,
    this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveLabel = semanticLabel ?? label ?? '操作';
    final effectiveIcon = icon ?? _symbolIcon;
    void activate() {
      if (enableHapticFeedback) HapticFeedback.lightImpact();
      onTap?.call();
    }

    final action = onTap == null ? null : activate;
    final Widget button;
    if (isNavigationAction || (label == null && child == null)) {
      button = ZhIconButton(
        icon: effectiveIcon ?? Icons.more_horiz,
        tooltip: effectiveLabel,
        onPressed: action,
        size: iconSize ?? ZhSpace.xl,
      );
    } else if (label != null) {
      button = ZhButton(
        label: label!,
        icon: effectiveIcon,
        onPressed: action,
        variant: ZhButtonVariant.secondary,
      );
    } else {
      final colors = ZhColors.of(context);
      final shape = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(borderRadius),
        side: BorderSide(color: colors.divider),
      );
      button = Tooltip(
        message: effectiveLabel,
        child: Semantics(
          button: true,
          enabled: action != null,
          label: effectiveLabel,
          child: Material(
            color: colors.surface,
            shape: shape,
            child: InkWell(
              onTap: action,
              customBorder: shape,
              child: Padding(
                padding: padding ?? const EdgeInsets.all(ZhSpace.sm),
                child: child,
              ),
            ),
          ),
        ),
      );
    }
    final theme = Theme.of(context);
    final colors = ZhColors.of(context);
    final styledButton = iconColor == null
        ? button
        : Theme(
            data: theme.copyWith(
              extensions: [
                ...theme.extensions.values.where((value) => value is! ZhColors),
                colors.copyWith(textPrimary: iconColor),
              ],
            ),
            child: button,
          );
    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: minimumSize?.width ?? ZhSize.minTap,
          minHeight: minimumSize?.height ?? ZhSize.minTap,
        ),
        child: styledButton,
      ),
    );
  }

  IconData? get _symbolIcon => switch (sfSymbol) {
    null => null,
    'plus.circle.fill' => Icons.add_rounded,
    'qrcode.viewfinder' => Icons.qr_code_scanner_rounded,
    'pencil.circle' => Icons.edit_rounded,
    'gearshape.fill' => Icons.settings_rounded,
    'flash.auto.fill' => Icons.flash_auto_rounded,
    'flashlight.off.fill' => Icons.flashlight_off_rounded,
    'flashlight.on.fill' => Icons.flashlight_on_rounded,
    _ => Icons.more_horiz,
  };
}

/// 保留旧卡片接口，使用主题表面与描边。
class LiquidGlassCard extends StatelessWidget {
  /// 卡片内容
  final Widget child;

  /// 点击回调
  final VoidCallback? onTap;

  /// 边框圆角
  final double borderRadius;

  /// 内边距
  final EdgeInsetsGeometry? padding;

  /// 外边距
  final EdgeInsetsGeometry? margin;

  /// 是否启用震动反馈
  final bool enableHapticFeedback;

  const LiquidGlassCard({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius = 16,
    this.padding,
    this.margin,
    this.enableHapticFeedback = true,
  });

  @override
  Widget build(BuildContext context) {
    return LiquidGlassWidget(
      borderRadius: borderRadius,
      padding: padding ?? const EdgeInsets.all(16),
      margin: margin ?? const EdgeInsets.only(bottom: 8),
      onTap: onTap != null
          ? () {
              if (enableHapticFeedback) {
                HapticFeedback.lightImpact();
              }
              onTap?.call();
            }
          : null,
      child: child,
    );
  }
}

/// 保留旧开关接口，使用 Flutter Switch。
class LiquidGlassSwitch extends StatelessWidget {
  /// 是否选中
  final bool value;

  /// 状态改变回调
  final ValueChanged<bool> onChanged;

  /// 强调色
  final Color? activeColor;

  /// 是否启用
  final bool enabled;

  const LiquidGlassSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.activeColor,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Switch(
      value: value,
      onChanged: enabled ? onChanged : null,
      activeThumbColor: activeColor ?? ZhColors.of(context).brand,
    );
  }
}

/// 保留路由返回行为，根页面不显示返回按钮。
class LiquidGlassBackButton extends StatelessWidget {
  final VoidCallback? onTap;
  final Color? color;
  final Color? tint;
  final String semanticLabel;

  const LiquidGlassBackButton({
    super.key,
    this.onTap,
    this.color,
    this.tint,
    this.semanticLabel = '返回',
  });

  @override
  Widget build(BuildContext context) {
    final ModalRoute<dynamic>? parentRoute = ModalRoute.of(context);
    final bool canPop = parentRoute?.canPop ?? false;

    if (!canPop) {
      return const SizedBox.shrink();
    }

    return AppGlassBackButton(
      onTap: () {
        HapticFeedback.lightImpact();
        (onTap ?? Get.back)();
      },
      color: color,
      tint: tint,
      semanticLabel: semanticLabel,
      size: 36,
    );
  }
}
