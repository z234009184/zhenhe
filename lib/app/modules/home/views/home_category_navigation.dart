import 'package:zhenhe/app/common/app_category_tab_bar.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:flutter/material.dart';

/// 首页分类与独立短剧入口共用横向滚动区域。
class HomeCategoryNavigation extends StatefulWidget {
  const HomeCategoryNavigation({
    super.key,
    required this.controller,
    required this.categories,
    required this.onOpenShortDrama,
  });

  final TabController controller;
  final List<String> categories;
  final VoidCallback onOpenShortDrama;

  @override
  State<HomeCategoryNavigation> createState() => _HomeCategoryNavigationState();
}

class _HomeCategoryNavigationState extends State<HomeCategoryNavigation> {
  final Map<String, GlobalKey> _categoryKeys = {};
  int? _visibleIndex;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_revealSelectedCategory);
    _revealSelectedCategory();
  }

  @override
  void didUpdateWidget(HomeCategoryNavigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_revealSelectedCategory);
      widget.controller.addListener(_revealSelectedCategory);
      _visibleIndex = null;
      _revealSelectedCategory();
    }
  }

  void _revealSelectedCategory() {
    final index = widget.controller.index;
    if (_visibleIndex == index) return;
    _visibleIndex = index;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || index != widget.controller.index) return;
      final target = _categoryKeys[widget.categories[index]]?.currentContext;
      if (target != null) {
        Scrollable.ensureVisible(target, alignment: 0.5);
      }
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_revealSelectedCategory);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final labelStyle = AppTextStyle.xiBodyLarge.copyWith(
      fontWeight: FontWeight.w500,
    );
    return ColoredBox(
      color: AppColors.background,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            AppCategoryTabBar(
              controller: widget.controller,
              physics: const NeverScrollableScrollPhysics(),
              tabs: [
                for (final category in widget.categories)
                  Tab(
                    key: _categoryKeys.putIfAbsent(category, GlobalKey.new),
                    height: 48,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(category),
                    ),
                  ),
              ],
            ),
            TextButton(
              onPressed: widget.onOpenShortDrama,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textSecondary,
                textStyle: labelStyle,
                minimumSize: const Size(64, 48),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              child: const Text('短剧'),
            ),
          ],
        ),
      ),
    );
  }
}
