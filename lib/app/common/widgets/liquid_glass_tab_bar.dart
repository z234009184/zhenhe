import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:zhenhe/app/design/glass/app_glass_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

class TabItem {
  final String label;
  final IconData icon;
  final IconData? selectedIcon;

  TabItem({required this.label, required this.icon, this.selectedIcon});
}

/// 非 iOS 26 底栏：使用包内原生风格的玻璃轨道与选中透镜。
class LiquidGlassTabBar extends StatelessWidget {
  const LiquidGlassTabBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    this.height = 64,
    this.borderRadius = 32,
  });

  final List<TabItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final double height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return GlassTabBar.bottom(
      tabs: [
        for (final item in items)
          GlassTab(
            icon: Icon(item.icon),
            activeIcon: Icon(item.selectedIcon ?? item.icon),
            label: item.label,
            semanticLabel: item.label,
          ),
      ],
      selectedIndex: currentIndex,
      onTabSelected: (index) {
        HapticFeedback.lightImpact();
        onTap(index);
      },
      barHeight: height,
      barBorderRadius: borderRadius,
      horizontalPadding: 16,
      verticalPadding: 8,
      showIndicator: true,
      // 随透镜的按压放大尺寸裁定圆角，始终保持胶囊轮廓。
      indicatorBorderRadius: GlassDefaults.capsuleRadius,
      indicatorSettings: AppGlassTheme.bottomNavigationLens,
      // 保留选中透镜，省去每次按压时整条轨道的混合与动态光晕。
      enableBlend: false,
      interactionBehavior: GlassInteractionBehavior.none,
      quality: GlassQuality.standard,
      backgroundQuality: GlassQuality.standard,
      selectedIconColor: AppColors.primary,
      selectedLabelColor: AppColors.primary,
      unselectedIconColor: AppGlassTheme.bottomNavigationUnselected(context),
      unselectedLabelColor: AppGlassTheme.bottomNavigationUnselected(context),
    );
  }
}
