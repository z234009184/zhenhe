import 'package:zhenhe/app/modules/home/views/home_category_navigation.dart';
import 'package:zhenhe/app/common/cached_network_image_widget.dart';
import 'package:zhenhe/app/modules/home/views/home_category_view.dart';
import 'package:zhenhe/app/modules/home/views/optimized_home_recommend_view.dart';
import 'package:zhenhe/app/modules/home/views/search_bar.dart';
import 'package:zhenhe/app/modules/home/home_ui_policy.dart';
import 'package:zhenhe/app/modules/root/controllers/root_controller.dart';
import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app_session.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:get/get.dart';

import '../../../design/colors/color_font.dart';
import '../../../common/liquid_glass_widget.dart';
import '../controllers/home_controller.dart';

class HomeView extends GetView<HomeController> {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) {
    return GetBuilder<HomeController>(
      init: HomeController(),
      builder: (controller) {
        // 直接返回影视首页内容，模式切换已被 RootView 接管
        return _buildVideoHome(context, controller);
      },
    );
  }

  /// 构建影视模式主页
  Widget _buildVideoHome(BuildContext context, HomeController controller) {
    bool isLargeScreen = MediaQuery.sizeOf(context).width > 600;
    final hasVisibleContinueWatching =
        controller.isContinuePromptVisible &&
        controller.isContinuePromptMounted &&
        controller.latestContinueRecord.value != null;
    final useCompactVipBanner = HomeUiPolicy.shouldUseCompactVipBanner(
      hasVisibleContinueWatching: hasVisibleContinueWatching,
    );
    return FocusableActionDetector(
      autofocus: true,
      child: Scaffold(
        extendBodyBehindAppBar: false,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          toolbarHeight: 64,
          title: DBSearchBar(),
          leadingWidth: isLargeScreen ? 0 : 56,
          leading: isLargeScreen ? null : _buildLogo(controller),
          actions: _buildActions(controller, isLargeScreen),
          bottom: _buildTabBar(controller),
        ),
        body: Column(
          children: [
            _buildContinueWatchingCard(controller),
            Expanded(
              child: TabBarView(
                controller: controller.tabController,
                children: controller.tabs.map((type) {
                  Widget child;
                  switch (type.typeName) {
                    case '推荐':
                      child = OptimizedHomeRecommendView(
                        key: ValueKey('recommend_${controller.refreshVersion}'),
                        useCompactVipBanner: useCompactVipBanner,
                      );
                      break;
                    default:
                      child = HomeCategoryView(
                        type.typeName,
                        key: ValueKey(
                          '${type.typeName}_${controller.refreshVersion}',
                        ),
                      );
                      break;
                  }
                  return RefreshIndicator(
                    onRefresh: () => controller.refreshHomeData(type.typeName),
                    child: child,
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContinueWatchingCard(HomeController controller) {
    final entity = controller.latestContinueRecord.value;
    final shouldShow =
        controller.isContinuePromptVisible &&
        controller.isContinuePromptMounted &&
        entity != null;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 320),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        final offsetAnimation =
            Tween<Offset>(
              begin: const Offset(0, -0.04),
              end: Offset.zero,
            ).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
            );
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(position: offsetAnimation, child: child),
        );
      },
      child: !shouldShow
          ? const SizedBox.shrink()
          : Container(
              key: ValueKey(entity.key),
              margin: const EdgeInsets.fromLTRB(10, 8, 10, 0),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppColors.primary.withValues(alpha: 0.12),
                    AppColors.cardBackground,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.18),
                ),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    HapticFeedback.lightImpact();
                    controller.continueWatching(entity);
                  },
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 7, 8, 7),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: CachedNetworkImageWidget(
                            entity.vodPic ?? '',
                            width: 36,
                            height: 48,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: _buildContinueText(controller, entity)),
                        const SizedBox(width: 6),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '继续',
                                style: AppTextStyle.bodySmall.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                controller.dismissContinuePrompt();
                              },
                              icon: Icon(
                                CupertinoIcons.xmark,
                                size: 14,
                                color: AppColors.textSecondary,
                              ),
                              tooltip: '本次关闭',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 26,
                                minHeight: 26,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildContinueText(
    HomeController controller,
    MovieDetailEntity entity,
  ) {
    final episodeName = app.historyService.formatHistoryEpisodeLabel(entity);
    final percent = app.historyService.calculateWatchProgressPercent(entity);
    final progressSummary = app.historyService.formatHistoryProgressSummary(
      entity,
    );
    final lastWatchTime = controller.formatLastWatchTime(entity);
    final metaText = '$episodeName · $progressSummary · $lastWatchTime';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          entity.vodName ?? '未知影片',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyle.bodyMedium.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            Expanded(
              child: Text(
                metaText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            if (entity.sourceName.isNotEmpty) ...[
              const SizedBox(width: 6),
              Container(
                constraints: const BoxConstraints(maxWidth: 86),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  entity.sourceName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.bodySmall.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            value: percent / 100,
            minHeight: 3,
            backgroundColor: AppColors.textTertiary.withValues(alpha: 0.18),
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
          ),
        ),
      ],
    );
  }

  /// 构建 Logo (点击查看系统通知)
  Widget _buildLogo(HomeController controller) {
    return Padding(
      padding: const EdgeInsets.only(left: 12),
      child: GestureDetector(
        onTap: () {
          Get.find<RootController>().onTapNotice();
        },
        onLongPress: () {
          Get.find<RootController>().onLongPressLogo();
        },
        child: TweenAnimationBuilder<double>(
          duration: const Duration(milliseconds: 600),
          tween: Tween(begin: 0.0, end: 1.0),
          builder: (context, value, child) {
            return Transform.scale(
              scale: 0.8 + (0.2 * value),
              child: Opacity(
                opacity: value,
                child: Center(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppColors.primary.withValues(alpha: 0.15),
                          AppColors.primary.withValues(alpha: 0.05),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Image.asset(
                      'assets/images/app_logo.png',
                      width: 35,
                      height: 35,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// 构建操作按钮组
  List<Widget> _buildActions(HomeController controller, bool isLargeScreen) {
    return [
      _buildActionButton(
        icon: Icons.history_rounded,
        sfSymbol: 'clock.fill',
        label: isLargeScreen ? '历史' : null,
        semanticLabel: '历史',
        onTap: controller.onJumpHistory,
      ),
      const SizedBox(width: 8),
      _buildActionButton(
        icon: Icons.category_rounded,
        sfSymbol: 'square.grid.2x2.fill',
        label: isLargeScreen ? '分类' : null,
        semanticLabel: '分类',
        onTap: controller.onJumpHomeSift,
      ),
      const SizedBox(width: 12),
    ];
  }

  /// 构建操作按钮
  Widget _buildActionButton({
    required IconData icon,
    String? sfSymbol,
    String? label,
    required String semanticLabel,
    required VoidCallback onTap,
  }) {
    return LiquidGlassButton(
      isNavigationAction: true,
      sfSymbol: sfSymbol,
      onTap: onTap,
      label: label,
      semanticLabel: semanticLabel,
      padding: EdgeInsets.zero,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: label != null ? 12 : 10,
          vertical: 8,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: Colors.white),
            if (label != null) ...[
              const SizedBox(width: 6),
              Text(
                label,
                style: AppTextStyle.bodySmall.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 分类页保持原索引，短剧通过独立路由打开。
  PreferredSizeWidget _buildTabBar(HomeController controller) {
    return PreferredSize(
      preferredSize: const Size.fromHeight(52),
      child: HomeCategoryNavigation(
        controller: controller.tabController,
        categories: controller.tabs.map((type) => type.typeName).toList(),
        onOpenShortDrama: controller.onJumpShortDrama,
      ),
    );
  }
}
