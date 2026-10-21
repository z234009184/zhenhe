import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../common/app_category_tab_bar.dart';
import '../../../data/shortplay/shortplay_models.dart';
import '../../../design/colors/app_colors.dart';
import '../../../design/colors/color_font.dart' show AppTextStyle;
import '../../../routes/app_pages.dart';
import '../controllers/shortplay_catalog_controller.dart';
import 'shortplay_loading_indicator.dart';
import 'shortplay_series_collection.dart';
import '../../../services/shortplay/shortplay_platform_policy.dart';
import 'package:flutter/foundation.dart';
import '../../../common/liquid_glass_widget.dart';

class ShortplayCatalogView extends StatefulWidget {
  const ShortplayCatalogView({super.key});
  @override
  State<ShortplayCatalogView> createState() => _ShortplayCatalogViewState();
}

class _ShortplayCatalogViewState extends State<ShortplayCatalogView>
    with SingleTickerProviderStateMixin {
  final controller = Get.find<ShortplayCatalogController>();
  late final TabController _tabs;
  bool _openingPlayer = false;
  @override
  void initState() {
    super.initState();
    _tabs = TabController(
      length: ShortplayCategory.values.length,
      initialIndex: controller.category.index,
      vsync: this,
    )..addListener(_selectCategory);
  }

  void _selectCategory() {
    final category = ShortplayCategory.values[_tabs.index];
    if (controller.category != category) {
      unawaited(controller.selectCategory(category));
    }
  }

  @override
  void dispose() {
    _tabs.removeListener(_selectCategory);
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _open(ShortplaySeries series) async {
    if (_openingPlayer) return;
    _openingPlayer = true;
    try {
      await Get.toNamed(Routes.SHORTPLAY_PLAYER, arguments: series);
    } finally {
      _openingPlayer = false;
    }
  }

  @override
  Widget build(BuildContext context) => GetBuilder<ShortplayCatalogController>(
    builder: (c) => Material(
      color: AppColors.background,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '短剧',
                      style: AppTextStyle.xiDisplayLarge.copyWith(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  LiquidGlassButton(
                    isNavigationAction: true,
                    icon: Icons.search_rounded,
                    iconColor: Theme.of(context).brightness == Brightness.light
                        ? AppColors.black
                        : AppColors.white,
                    semanticLabel: '搜索短剧',
                    onTap: () => Get.toNamed(Routes.SHORTPLAY_SEARCH),
                  ),
                  const SizedBox(width: 8),
                  if (ShortplayPlatformPolicy.supportsDownloads(
                    platform: defaultTargetPlatform,
                    isWeb: kIsWeb,
                  ))
                    LiquidGlassButton(
                      isNavigationAction: true,
                      icon: Icons.download_for_offline_outlined,
                      iconColor:
                          Theme.of(context).brightness == Brightness.light
                          ? AppColors.black
                          : AppColors.white,
                      semanticLabel: '短剧缓存',
                      onTap: () => Get.toNamed(Routes.SHORTPLAY_CACHE),
                    ),
                  const SizedBox(width: 8),
                  LiquidGlassButton(
                    isNavigationAction: true,
                    icon: Icons.history_rounded,
                    iconColor: Theme.of(context).brightness == Brightness.light
                        ? AppColors.black
                        : AppColors.white,
                    semanticLabel: '短剧播放记录',
                    onTap: () => Get.toNamed(Routes.SHORTPLAY_HISTORY),
                  ),
                  const SizedBox(width: 8),
                  LiquidGlassButton(
                    isNavigationAction: true,
                    icon: Icons.link_rounded,
                    iconColor: Theme.of(context).brightness == Brightness.light
                        ? AppColors.black
                        : AppColors.white,
                    semanticLabel: '分享链接识别',
                    onTap: () => Get.toNamed(Routes.SHORTPLAY_SHARE),
                  ),
                ],
              ),
            ),
            AppCategoryTabBar(
              controller: _tabs,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              tabs: [
                for (final category in ShortplayCategory.values)
                  Tab(
                    height: 48,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(category.label),
                    ),
                  ),
              ],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  for (final category in ShortplayCategory.values)
                    _CatalogCategory(
                      key: ValueKey(category),
                      controller: c,
                      category: category,
                      onOpen: _open,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _CatalogCategory extends StatelessWidget {
  const _CatalogCategory({
    super.key,
    required this.controller,
    required this.category,
    required this.onOpen,
  });
  final ShortplayCatalogController controller;
  final ShortplayCategory category;
  final Future<void> Function(ShortplaySeries) onOpen;

  @override
  Widget build(BuildContext context) {
    final state = controller.states[category]!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (category.hasAudience)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Wrap(
              spacing: 6,
              children: [
                for (final audience in ShortplayAudience.values)
                  ChoiceChip(
                    label: Text(audience.label),
                    showCheckmark: false,
                    side: BorderSide.none,
                    shape: const StadiumBorder(),
                    visualDensity: const VisualDensity(
                      horizontal: -2,
                      vertical: -2,
                    ),
                    padding: EdgeInsets.zero,
                    labelPadding: const EdgeInsets.symmetric(horizontal: 10),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    selected: state.audience == audience,
                    selectedColor: AppColors.primary.withValues(alpha: .12),
                    backgroundColor: AppColors.textPrimary.withValues(
                      alpha: .045,
                    ),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      height: 1.2,
                      fontWeight: state.audience == audience
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: state.audience == audience
                          ? AppColors.primary
                          : AppColors.textSecondary,
                    ),
                    onSelected: (_) =>
                        controller.selectAudience(audience, target: category),
                  ),
              ],
            ),
          ),
        Expanded(
          child: _CatalogList(
            key: ValueKey('${category.name}-${state.audience.name}'),
            controller: controller,
            category: category,
            onOpen: onOpen,
          ),
        ),
      ],
    );
  }
}

class _CatalogList extends StatefulWidget {
  const _CatalogList({
    super.key,
    required this.controller,
    required this.category,
    required this.onOpen,
  });
  final ShortplayCatalogController controller;
  final ShortplayCategory category;
  final Future<void> Function(ShortplaySeries) onOpen;
  @override
  State<_CatalogList> createState() => _CatalogListState();
}

class _CatalogListState extends State<_CatalogList>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  late final state = widget.controller.states[widget.category]!;
  late final scroll = ScrollController(initialScrollOffset: state.scrollOffset)
    ..addListener(_scroll);
  void _scroll() {
    state.scrollOffset = scroll.offset;
    if (scroll.position.extentAfter < 360 &&
        widget.controller.category == widget.category) {
      unawaited(widget.controller.loadMore(target: widget.category));
    }
  }

  @override
  void dispose() {
    scroll.removeListener(_scroll);
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RefreshIndicator(
      onRefresh: () =>
          widget.controller.refreshCatalog(target: widget.category),
      child: ShortplaySeriesCollection(
        controller: scroll,
        scrollKey: ValueKey('shortplay-list-${widget.category.name}'),
        items: state.items,
        ranked: widget.category.hasAudience,
        onOpen: (series) => widget.onOpen(series),
        footer: Padding(
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: Center(
            child: state.loading
                ? const ShortplayLoadingIndicator(label: '加载短剧')
                : state.error.isNotEmpty
                ? Column(
                    children: [
                      Text(
                        state.error,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                      TextButton(
                        onPressed: () =>
                            widget.controller.retry(target: widget.category),
                        child: const Text('重试'),
                      ),
                    ],
                  )
                : state.items.isEmpty
                ? Text(
                    '暂无短剧，下拉刷新试试',
                    style: TextStyle(color: AppColors.textSecondary),
                  )
                : state.cursor != null
                ? TextButton(
                    onPressed: () =>
                        widget.controller.loadMore(target: widget.category),
                    child: const Text('加载更多'),
                  )
                : Text(
                    '已经到底了',
                    style: TextStyle(color: AppColors.textTertiary),
                  ),
          ),
        ),
      ),
    );
  }
}
