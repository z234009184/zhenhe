import 'package:flutter/material.dart';
import '../../../design/tokens/zh_colors.dart';
import '../../../design/tokens/zh_metrics.dart';
import '../../../design/tokens/zh_typography.dart';

/// 首页分类共用横向滚动区域。
class HomeCategoryNavigation extends StatefulWidget {
  const HomeCategoryNavigation({
    super.key,
    required this.controller,
    required this.categories,
  });

  final TabController controller;
  final List<String> categories;

  static double preferredHeight(BuildContext context) {
    final style = ZhTypography.body(ZhColors.of(context));
    final textHeight =
        MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    return (textHeight + ZhSpace.lg).clamp(ZhSize.minTap, double.infinity) +
        ZhSpace.sm;
  }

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
    final c = ZhColors.of(context);
    final style = ZhTypography.body(c);
    final textHeight =
        MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    final tabHeight =
        HomeCategoryNavigation.preferredHeight(context) - ZhSpace.sm;
    // 仅收紧选中底面，保留点击区域；大字体下不挤压文字。
    final indicatorInset = ((tabHeight - textHeight) / 2).clamp(
      0.0,
      (ZhSpace.md - ZhSpace.xs / 2) / 2,
    );
    return ColoredBox(
      color: c.bg,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(
          ZhSpace.lg,
          ZhSpace.xs,
          ZhSpace.lg,
          ZhSpace.xs,
        ),
        child: Row(
          children: [
            TabBar(
              controller: widget.controller,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              physics: const NeverScrollableScrollPhysics(),
              dividerHeight: 0,
              indicatorSize: TabBarIndicatorSize.tab,
              indicatorPadding: EdgeInsets.symmetric(vertical: indicatorInset),
              indicator: BoxDecoration(
                color: c.brand,
                borderRadius: BorderRadius.circular(ZhRadius.hero),
              ),
              labelPadding: const EdgeInsets.symmetric(horizontal: ZhSpace.lg),
              labelStyle: ZhTypography.body(
                c,
              ).copyWith(fontWeight: FontWeight.w700),
              unselectedLabelStyle: ZhTypography.callout(c),
              labelColor: c.onBrand,
              unselectedLabelColor: c.textSecondary,
              splashBorderRadius: BorderRadius.circular(ZhRadius.hero),
              tabs: [
                for (final category in widget.categories)
                  Tab(
                    key: _categoryKeys.putIfAbsent(category, GlobalKey.new),
                    height:
                        HomeCategoryNavigation.preferredHeight(context) -
                        ZhSpace.sm,
                    child: Text(category, maxLines: 1),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
