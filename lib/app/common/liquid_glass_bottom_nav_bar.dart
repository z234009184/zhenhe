import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/design/glass/app_glass_ui.dart';
import 'package:zhenhe/app/utils/app_util.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'widgets/liquid_glass_tab_bar.dart';

class LiquidGlassBottomNavBar extends StatelessWidget {
  final List<TabItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  const LiquidGlassBottomNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // 仅 iOS 26 及以上使用原生玻璃 TabBar。
    final useNativeGlass = AppUtil.isNativeLiquidGlassAvailable();

    if (useNativeGlass) {
      return _buildNativeTabBar(context);
    } else {
      return _buildFlutterTabBar();
    }
  }

  /// 将 Flutter IconData 转换为 SF Symbol 名称
  String _getSymbolName(IconData icon, {bool selected = false}) {
    final iconMap = <int, String>{
      Icons.movie.codePoint: selected ? 'film.fill' : 'film',
      Icons.movie_outlined.codePoint: 'film',
      Icons.tv.codePoint: 'tv',
      Icons.lens_blur.codePoint: 'sparkles',
      Icons.person.codePoint: 'person.fill',
      Icons.person_outline.codePoint: 'person',
      Icons.home.codePoint: 'house.fill',
      Icons.home_outlined.codePoint: 'house',
      Icons.search.codePoint: 'magnifyingglass',
      Icons.settings.codePoint: 'gearshape.fill',
      Icons.settings_outlined.codePoint: 'gearshape',
      CupertinoIcons.play_circle.codePoint: 'play.circle',
      CupertinoIcons.play_circle_fill.codePoint: 'play.circle.fill',
      CupertinoIcons.film.codePoint: selected ? 'film.fill' : 'film',
      CupertinoIcons.tv.codePoint: selected ? 'tv.fill' : 'tv',
      CupertinoIcons.person.codePoint: selected ? 'person.fill' : 'person',
      CupertinoIcons.person_fill.codePoint: 'person.fill',
      CupertinoIcons.house.codePoint: 'house',
      CupertinoIcons.house_fill.codePoint: 'house.fill',
      CupertinoIcons.search.codePoint: 'magnifyingglass',
      CupertinoIcons.settings.codePoint: 'gearshape',
    };
    return iconMap[icon.codePoint] ?? 'circle';
  }

  /// 构建原生 iOS 26+ 液态玻璃 TabBar
  /// 使用 adaptive_platform_ui 的 IOS26NativeTabBar
  Widget _buildNativeTabBar(BuildContext context) {
    final destinations = <AdaptiveNavigationDestination>[
      ...items.map(
        (item) => AdaptiveNavigationDestination(
          label: item.label,
          icon: _getSymbolName(item.icon),
          selectedIcon: _getSymbolName(
            item.selectedIcon ?? item.icon,
            selected: true,
          ),
        ),
      ),
    ];

    return IOS26NativeTabBar(
      destinations: destinations,
      selectedIndex: currentIndex,
      tint: AppColors.primary,
      unselectedItemTint: AppGlassTheme.bottomNavigationUnselected(context),
      onTap: (index) {
        HapticFeedback.lightImpact();
        onTap(index);
      },
    );
  }

  /// 构建 Flutter 模拟液态玻璃 TabBar
  Widget _buildFlutterTabBar() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: LiquidGlassTabBar(
        items: items,
        currentIndex: currentIndex,
        onTap: onTap,
      ),
    );
  }
}
