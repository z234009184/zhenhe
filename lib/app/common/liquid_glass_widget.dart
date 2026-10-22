import 'dart:ui';
import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/design/glass/app_glass_ui.dart';
import 'package:zhenhe/app/utils/app_util.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:get/get.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;

/// 液态玻璃组件
/// 自动适配不同平台：
/// - iOS 26+: 使用 adaptive_platform_ui 的原生液态玻璃效果
/// - 其他平台: 使用 Flutter 实现的模拟磨砂玻璃效果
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

  /// 模糊强度 (仅用于 Flutter 模拟效果)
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

  /// 判断是否为 iOS 26+（使用原生液态玻璃效果）
  bool get _isNativeGlass {
    return AppUtil.isNativeLiquidGlassAvailable();
  }

  @override
  Widget build(BuildContext context) {
    Widget content = Container(
      margin: margin,
      child: _isNativeGlass
          ? _buildNativeGlassContainer() // iOS 26+: 不加边框，原生效果自带
          : _buildFlutterGlassEffect(), // 其他平台: 使用 Flutter 模拟
    );

    if (onTap != null) {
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

    return content;
  }

  /// 构建原生液态玻璃容器 (iOS 26+)
  /// 不添加额外边框，因为原生 adaptive_platform_ui 效果已自带边框
  Widget _buildNativeGlassContainer() {
    return Container(padding: padding, child: child);
  }

  /// 构建 Flutter 模拟的磨砂玻璃效果 (非 iOS 26)
  Widget _buildFlutterGlassEffect() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          // 半透明背景，模拟玻璃感
          color: backgroundColor ?? AppColors.cardBackground.withOpacity(0.3),
          borderRadius: BorderRadius.circular(borderRadius),
          border: Border.all(
            color: borderColor ?? Colors.white.withOpacity(0.1),
            width: borderWidth,
          ),
          boxShadow:
              boxShadow ??
              [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 5,
                  offset: const Offset(0, 0),
                ),
              ],
        ),
        child: child,
      ),
    );
  }
}

/// 液态玻璃按钮组件
/// 专门用于按钮的液态玻璃效果
/// - iOS 26+: 使用 adaptive_platform_ui 的 AdaptiveButton
/// - 其他平台: 使用 Flutter 模拟效果
class LiquidGlassButton extends StatelessWidget {
  /// 仅导航栏操作启用新玻璃，页面内容沿用原有样式。
  final bool isNavigationAction;

  /// 按钮内容
  final Widget? child;

  /// 按钮文字（用于原生按钮）
  final String? label;

  /// 原生 SF Symbol 名称 (用于 iOS 26+ AdaptiveButton.sfSymbol)
  final String? sfSymbol;

  /// 回退图标 (用于非 iOS 26+ 平台)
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
    final effectiveSemanticLabel = semanticLabel ?? label;
    final fallbackIsIconOnly =
        child == null && label == null && (icon != null || sfSymbol != null);
    final fallbackIconSize = _fallbackIconSize(
      iconSize,
      isIconOnly: fallbackIsIconOnly,
    );
    final fallbackMinimumSize =
        minimumSize ?? (fallbackIsIconOnly ? const Size(34, 34) : Size.zero);
    final fallbackPadding =
        padding ??
        (fallbackIsIconOnly
            ? EdgeInsets.zero
            : const EdgeInsets.symmetric(horizontal: 12, vertical: 7));

    // iOS 26+ 使用 adaptive_platform_ui 的原生按钮
    if (AppUtil.isNativeLiquidGlassAvailable()) {
      // 优先处理图标模式
      if (sfSymbol != null) {
        final button = Container(
          margin: margin,
          child: AdaptiveButton.sfSymbol(
            onPressed: () {
              if (enableHapticFeedback) {
                HapticFeedback.lightImpact();
              }
              onTap?.call();
            },
            sfSymbol: SFSymbol(
              sfSymbol!,
              size: iconSize ?? 14,
              color: iconColor,
            ),
            style: AdaptiveButtonStyle.glass,
            color: tint,
            minSize: minimumSize ?? const Size(40, 40),
            borderRadius: BorderRadius.circular(borderRadius),
            enabled: onTap != null,
          ),
        );
        return _withButtonSemantics(button, effectiveSemanticLabel);
      }

      // 处理文本模式
      if (label != null) {
        final button = Container(
          margin: margin,
          child: AdaptiveButton(
            onPressed: () {
              if (enableHapticFeedback) {
                HapticFeedback.lightImpact();
              }
              onTap?.call();
            },
            label: label!,
            style: AdaptiveButtonStyle.glass,
            color: tint,
            textColor: iconColor,
            padding: padding,
            borderRadius: BorderRadius.circular(borderRadius),
            minSize: minimumSize,
            enabled: onTap != null,
          ),
        );
        return _withButtonSemantics(button, effectiveSemanticLabel);
      }
    }

    // 处理回退时的默认 child
    Widget? activeChild = child;
    if (activeChild == null) {
      if (icon != null) {
        activeChild = Icon(icon, size: fallbackIconSize, color: iconColor);
      } else if (sfSymbol != null) {
        activeChild = Icon(
          // 简单的映射或使用第三方库，这里暂时使用系统图标兜底
          Icons.star_rounded, // 实际上应该根据 sfSymbol 映射，但此处保持简单
          size: fallbackIconSize,
          color: iconColor,
        );
      } else if (label != null) {
        activeChild = Text(
          label!,
          style: TextStyle(color: iconColor, fontSize: 15),
        );
      }
    }

    if (isNavigationAction) {
      void activate() {
        if (enableHapticFeedback) HapticFeedback.lightImpact();
        onTap?.call();
      }

      final button = glass.GlassButton.custom(
        label: effectiveSemanticLabel ?? '',
        onTap: activate,
        enabled: onTap != null,
        height: 38,
        shape: const glass.LiquidRoundedRectangle(borderRadius: 100),
        interactionScale: 1.08,
        stretch: 0.1,
        quality: glass.GlassQuality.standard,
        useOwnLayer: true,
        glowColor: AppGlassTheme.controlMuted,
        child: Padding(
          padding: fallbackIsIconOnly || child != null
              ? EdgeInsets.zero
              : const EdgeInsets.symmetric(horizontal: 12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 38),
            child: Center(
              widthFactor: 1,
              child: IconTheme(
                data: const IconThemeData(color: Colors.white, size: 20),
                child: DefaultTextStyle.merge(
                  style: const TextStyle(color: Colors.white),
                  child: activeChild ?? const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ),
      );
      return Padding(
        padding: margin ?? EdgeInsets.zero,
        child: AppGlassButtonHitTarget(
          onTap: onTap == null ? null : activate,
          child: effectiveSemanticLabel == null
              ? button
              : Tooltip(message: effectiveSemanticLabel, child: button),
        ),
      );
    }

    // 非导航按钮继续使用原有模拟效果。
    return LiquidGlassWidget(
      borderRadius: borderRadius,
      padding: fallbackPadding,
      margin: margin,
      // backgroundColor: Colors.white.withOpacity(0.1),
      borderColor: Colors.white.withOpacity(0.2),
      borderWidth: 1,
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.1),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ],
      onTap: () {
        if (enableHapticFeedback) {
          HapticFeedback.lightImpact();
        }
        onTap?.call();
      },
      semanticLabel: effectiveSemanticLabel,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: fallbackMinimumSize.width,
          minHeight: fallbackMinimumSize.height,
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: activeChild ?? const SizedBox.shrink(),
        ),
      ),
    );
  }

  double _fallbackIconSize(double? size, {required bool isIconOnly}) {
    final effectiveSize = size ?? 14;
    final minimumSize = isIconOnly ? 18.0 : 16.0;
    return effectiveSize < minimumSize ? minimumSize : effectiveSize;
  }

  Widget _withButtonSemantics(Widget child, String? label) {
    if (label == null) return child;
    return Tooltip(
      message: label,
      child: Semantics(button: true, label: label, child: child),
    );
  }
}

/// 液态玻璃卡片组件
/// 专门用于卡片的液态玻璃效果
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
      backgroundColor: Colors.white.withOpacity(0.05),
      borderColor: Colors.white.withOpacity(0.1),
      borderWidth: 1,
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.05),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ],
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

/// 液态玻璃开关组件
/// - iOS 26+: 使用 adaptive_platform_ui 的 AdaptiveSwitch
/// - 其他平台: 使用 CupertinoSwitch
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
    // iOS 26+ 使用 adaptive_platform_ui 的原生开关
    if (AppUtil.isNativeLiquidGlassAvailable()) {
      return AdaptiveSwitch(
        value: value,
        onChanged: enabled ? onChanged : null,
        activeColor: activeColor,
      );
    }

    // 其他平台使用 CupertinoSwitch
    return CupertinoSwitch(
      value: value,
      onChanged: enabled ? onChanged : null,
      activeTrackColor: activeColor ?? AppColors.primary,
    );
  }
}

/// 一个适配 iOS 26+ 液态玻璃效果的导航栏返回按钮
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
