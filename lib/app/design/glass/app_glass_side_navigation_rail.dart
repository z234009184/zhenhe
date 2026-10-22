import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/design/glass/app_glass_ui.dart';
import 'package:flutter/material.dart';
import 'package:zhenhe/app/modules/root/models/root_tab_destination.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// 根页面宽屏导航，与底栏使用相同的入口顺序。
class AppGlassSideNavigationRail extends StatelessWidget {
  const AppGlassSideNavigationRail({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    required this.extended,
    this.reviewMode = false,
    this.destinations,
    this.leading,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool extended;
  final bool reviewMode;
  final List<RootTabDestination>? destinations;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final labelFont = Theme.of(context).textTheme.bodyMedium?.fontFamily;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foreground = isDark ? AppGlassTheme.controlMuted : Colors.black87;
    final rail = NavigationRail(
      backgroundColor: Colors.transparent,
      indicatorColor: isDark
          ? AppGlassTheme.controlSurface
          : AppColors.primary.withValues(alpha: 0.12),
      selectedIconTheme: IconThemeData(color: AppColors.primary),
      unselectedIconTheme: IconThemeData(color: foreground),
      selectedLabelTextStyle: TextStyle(
        color: AppColors.primary,
        fontFamily: labelFont,
      ),
      unselectedLabelTextStyle: TextStyle(
        color: foreground,
        fontFamily: labelFont,
      ),
      destinations: [
        for (final destination
            in destinations ??
                buildRootTabIds(
                  reviewMode: reviewMode,
                  showShortplay: false,
                ).map(RootTabDestination.forId))
          NavigationRailDestination(
            icon: Icon(destination.icon),
            selectedIcon: Icon(destination.selectedIcon),
            label: Text(destination.label),
          ),
      ],
      selectedIndex: selectedIndex,
      onDestinationSelected: onSelected,
      extended: extended,
      minExtendedWidth: 150,
      leading: leading,
    );
    if (AppGlassPlatform.useNative) return rail;
    return Padding(
      padding: const EdgeInsets.all(8),
      child: GlassContainer(
        width: extended ? 166 : 88,
        shape: const LiquidRoundedRectangle(borderRadius: 24),
        quality: GlassQuality.minimal,
        settings: isDark
            ? null
            : const LiquidGlassSettings(glassColor: Color(0x99FFFFFF)),
        useOwnLayer: true,
        child: rail,
      ),
    );
  }
}
