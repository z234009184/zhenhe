import 'package:zhenhe/app/design/components/zh_icon_button.dart';
import 'package:zhenhe/app/design/components/zh_segmented.dart';
import 'package:zhenhe/app/design/theme/theme_manager.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/tokens/zh_metrics.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 保留旧平台查询接口，所有平台统一使用 Zh 组件。
class AppGlassPlatform {
  const AppGlassPlatform._();

  static bool get useNative => false;
}

/// 保留仍在使用的颜色接口，颜色来自 Zh 令牌。
class AppGlassTheme {
  const AppGlassTheme._();

  static Color get controlSurface =>
      (ThemeManager.currentBrightness.value == Brightness.dark
              ? ZhColors.dark
              : ZhColors.light)
          .surface;
}

/// 保留至少 44×44 的点击区域；内部按钮负责焦点与按压反馈。
class AppGlassButtonHitTarget extends StatelessWidget {
  const AppGlassButtonHitTarget({super.key, required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: ZhSize.minTap,
        minHeight: ZhSize.minTap,
      ),
      child: Center(widthFactor: 1, heightFactor: 1, child: child),
    ),
  );
}

class AppGlassBackButton extends StatelessWidget {
  const AppGlassBackButton({
    super.key,
    this.onTap,
    this.color,
    this.tint,
    this.semanticLabel = '返回',
    this.size = 36,
  });

  final VoidCallback? onTap;
  final Color? color;
  final Color? tint;
  final String semanticLabel;
  final double size;

  @override
  Widget build(BuildContext context) {
    final action = onTap ?? Get.back;
    final button = ZhIconButton(
      icon: Icons.chevron_left_rounded,
      tooltip: semanticLabel,
      onPressed: action,
    );
    final theme = Theme.of(context);
    return AppGlassButtonHitTarget(
      onTap: action,
      child: color == null
          ? button
          : Theme(
              data: theme.copyWith(
                extensions: [
                  ...theme.extensions.values.where(
                    (value) => value is! ZhColors,
                  ),
                  ZhColors.of(context).copyWith(textPrimary: color),
                ],
              ),
              child: button,
            ),
    );
  }
}

class AppGlassSegmentedControl extends StatelessWidget {
  const AppGlassSegmentedControl({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => ZhSegmented<int>(
    segments: [
      for (var index = 0; index < labels.length; index++)
        (index, labels[index]),
    ],
    selected: selectedIndex,
    onChanged: onSelected,
  );
}
