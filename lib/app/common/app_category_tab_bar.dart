import 'package:flutter/material.dart';
import '../design/colors/color_font.dart';
import 'tabbar_indicator.dart';

/// 首页与短剧目录共用分类字体、颜色和随页面滑动的指示条。
class AppCategoryTabBar extends StatelessWidget {
  const AppCategoryTabBar({
    super.key,
    required this.controller,
    required this.tabs,
    this.physics,
    this.padding = EdgeInsets.zero,
  });
  final TabController controller;
  final List<Widget> tabs;
  final ScrollPhysics? physics;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => TabBar(
    controller: controller,
    isScrollable: true,
    physics: physics,
    tabAlignment: TabAlignment.start,
    padding: padding,
    labelPadding: const EdgeInsets.symmetric(horizontal: 12),
    labelStyle: AppTextStyle.xiHeadlineMedium.copyWith(
      fontWeight: FontWeight.bold,
      letterSpacing: 0.5,
    ),
    unselectedLabelStyle: AppTextStyle.xiBodyLarge.copyWith(
      fontWeight: FontWeight.w500,
    ),
    labelColor: AppColors.primary,
    unselectedLabelColor: AppColors.textSecondary,
    indicator: const TabBarCustomIndicator(),
    indicatorSize: TabBarIndicatorSize.label,
    dividerHeight: 0,
    overlayColor: WidgetStateProperty.all(Colors.transparent),
    splashFactory: NoSplash.splashFactory,
    tabs: tabs,
  );
}
