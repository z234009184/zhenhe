import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../data/shortplay/shortplay_models.dart';
import '../../../design/colors/app_colors.dart';
import '../../../routes/app_pages.dart';
import '../controllers/shortplay_catalog_controller.dart';
import 'shortplay_loading_indicator.dart';
import 'shortplay_series_collection.dart';
import '../../../services/shortplay/shortplay_platform_policy.dart';
import 'package:flutter/foundation.dart';
import '../../../design/components/zh_icon_button.dart';
import '../../../design/components/zh_ambient_surface.dart';
import '../../../design/components/zh_chip.dart';
import '../../../design/tokens/zh_colors.dart';
import '../../../design/tokens/zh_metrics.dart';
import '../../../design/tokens/zh_typography.dart';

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
            _buildHeader(context),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: ZhSpace.sm),
              child: TabBar(
                controller: _tabs,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                padding: const EdgeInsets.symmetric(horizontal: ZhSpace.lg),
                labelPadding: const EdgeInsets.symmetric(
                  horizontal: ZhSpace.lg,
                ),
                labelColor: ZhColors.of(context).coral,
                unselectedLabelColor: ZhColors.of(context).textSecondary,
                labelStyle: ZhTypography.callout(
                  ZhColors.of(context),
                ).copyWith(fontWeight: FontWeight.w600),
                unselectedLabelStyle: ZhTypography.callout(
                  ZhColors.of(context),
                ),
                dividerHeight: 0,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  color: ZhColors.of(context).coral.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(ZhRadius.hero),
                ),
                splashBorderRadius: BorderRadius.circular(ZhRadius.hero),
                tabs: [
                  for (final category in ShortplayCategory.values)
                    Tab(
                      height: _categoryHeight(context),
                      child: Text(category.label, maxLines: 1),
                    ),
                ],
              ),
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

  double _categoryHeight(BuildContext context) {
    final style = ZhTypography.callout(ZhColors.of(context));
    final textHeight =
        MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    return (textHeight + ZhSpace.lg).clamp(ZhSize.minTap, double.infinity);
  }

  Widget _buildHeader(BuildContext context) {
    final c = ZhColors.of(context);
    final actions = Wrap(
      spacing: ZhSpace.xs,
      children: [
        ZhIconButton(
          icon: Icons.search_rounded,
          tooltip: '搜索短剧',
          onPressed: () => Get.toNamed(Routes.SHORTPLAY_SEARCH),
        ),
        if (ShortplayPlatformPolicy.supportsDownloads(
          platform: defaultTargetPlatform,
          isWeb: kIsWeb,
        ))
          ZhIconButton(
            icon: Icons.download_for_offline_outlined,
            tooltip: '短剧缓存',
            onPressed: () => Get.toNamed(Routes.SHORTPLAY_CACHE),
          ),
        ZhIconButton(
          icon: Icons.history_rounded,
          tooltip: '短剧播放记录',
          onPressed: () => Get.toNamed(Routes.SHORTPLAY_HISTORY),
        ),
        ZhIconButton(
          icon: Icons.link_rounded,
          tooltip: '分享链接识别',
          onPressed: () => Get.toNamed(Routes.SHORTPLAY_SHARE),
        ),
      ],
    );
    final title = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: ZhSize.minTap,
          height: ZhSize.minTap,
          decoration: BoxDecoration(
            color: c.coral.withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(ZhRadius.card),
          ),
          child: Icon(
            Icons.play_circle_outline_rounded,
            color: c.coral,
            size: ZhSpace.xl,
          ),
        ),
        const SizedBox(width: ZhSpace.md),
        Flexible(
          child: Semantics(
            header: true,
            child: Text('短剧', style: ZhTypography.title(c)),
          ),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(ZhSpace.lg, ZhSpace.sm, ZhSpace.lg, 0),
      child: ZhAmbientSurface(
        accent: c.coral,
        secondaryAccent: c.amber,
        padding: const EdgeInsets.all(ZhSpace.md),
        radius: ZhRadius.sheet,
        child: LayoutBuilder(
          builder: (context, bounds) {
            if (bounds.maxWidth < ZhSize.featureArt * 4 &&
                MediaQuery.textScalerOf(context).scale(1) > 1.3) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title,
                  const SizedBox(height: ZhSpace.sm),
                  actions,
                ],
              );
            }
            return Row(
              children: [
                Expanded(
                  child: bounds.maxWidth < ZhSize.featureArt * 4
                      ? Semantics(
                          header: true,
                          child: Text(
                            '短剧',
                            style: ZhTypography.title(
                              c,
                            ).copyWith(color: c.coral),
                          ),
                        )
                      : title,
                ),
                const SizedBox(width: ZhSpace.xs),
                actions,
              ],
            );
          },
        ),
      ),
    );
  }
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
            padding: const EdgeInsets.fromLTRB(
              ZhSpace.lg,
              ZhSpace.xs,
              ZhSpace.lg,
              ZhSpace.sm,
            ),
            child: Wrap(
              spacing: ZhSpace.sm,
              runSpacing: ZhSpace.sm,
              children: [
                for (final audience in ShortplayAudience.values)
                  ZhChip(
                    label: audience.label,
                    selected: state.audience == audience,
                    accent: ZhColors.of(context).coral,
                    onTap: () =>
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
      color: ZhColors.of(context).coral,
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
