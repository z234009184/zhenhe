import 'package:zhenhe/app/design/components/zh_icon_button.dart';
import 'package:zhenhe/app/common/loading_widget.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../../app_session.dart';
import '../../../common/empty_widget.dart';
import '../../../common/cached_network_image_widget.dart';
import '../../../data/movie_detail_entity.dart';
import '../../../data/favorite_record.dart';
import '../../../design/colors/app_colors.dart';
import '../../../design/typography/app_text_styles.dart';
import '../controllers/favorite_controller.dart';

class FavoriteView extends GetView<FavoriteController> {
  const FavoriteView({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('我的收藏'),
        centerTitle: true,
        backgroundColor: AppColors.background,
        elevation: 0,
        leadingWidth: 56,
        leading: Center(
          child: Builder(
            builder: (context) => (ModalRoute.of(context)?.canPop ?? false)
                ? ZhIconButton(
                    icon: Icons.arrow_back,
                    tooltip: '返回',
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      Get.back();
                    },
                  )
                : const SizedBox.shrink(),
          ),
        ),
        actions: [
          GetBuilder<FavoriteController>(
            builder: (controller) => ZhIconButton(
              tooltip: controller.isClearing ? '正在清空收藏' : '清空全部收藏',
              icon: controller.isClearing
                  ? Icons.hourglass_top_rounded
                  : CupertinoIcons.trash_fill,
              onPressed:
                  controller.favoriteList.isEmpty || controller.isClearing
                  ? null
                  : () => _showClearConfirm(controller),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: controller.obx(
        (_) {
          return SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildFavoriteSummary(),
                const SizedBox(height: 12),
                _buildSearchField(),
                const SizedBox(height: 10),
                _buildTypeFilters(),
                const SizedBox(height: 10),
                _buildFilterTabs(),
                const SizedBox(height: 10),
                _buildSortControl(),
                const SizedBox(height: 12),
                if (controller.visibleFavoriteList.isEmpty)
                  _buildFilteredEmpty()
                else
                  ...List.generate(controller.visibleFavoriteList.length, (
                    index,
                  ) {
                    final record = controller.visibleFavoriteList[index];
                    return Padding(
                      padding: EdgeInsets.only(
                        bottom:
                            index == controller.visibleFavoriteList.length - 1
                            ? 0
                            : 12,
                      ),
                      child: _buildFavoriteItem(record, index),
                    );
                  }),
              ],
            ),
          );
        },
        onLoading: const LoadingWidget(),
        onEmpty: const EmptyWidget(),
      ),
    );
  }

  Widget _buildFavoriteSummary() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.16)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.favorite_rounded,
              color: AppColors.primary,
              size: 21,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '我的想看清单',
                  style: AppTextStyles.bodyLarge.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    _buildSummaryPill('${controller.favoriteList.length} 部收藏'),
                    _buildSummaryPill('${controller.continuableCount} 部可继续'),
                    _buildSummaryPill('${controller.unwatchedCount} 部未开看'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.cardBackground.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: AppTextStyles.labelSmall.copyWith(
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildFilterTabs() {
    return Row(
      children: FavoriteViewFilter.values.map((filter) {
        final isSelected = controller.selectedFilter == filter;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: InkWell(
              onTap: isSelected
                  ? null
                  : () {
                      HapticFeedback.selectionClick();
                      controller.selectFilter(filter);
                    },
              borderRadius: BorderRadius.circular(9),
              child: Container(
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primary
                      : AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.textSecondary.withValues(alpha: 0.14),
                  ),
                ),
                child: Text(
                  '${controller.filterLabel(filter)} ${controller.filterCountLabel(filter)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelMedium.copyWith(
                    color: isSelected
                        ? AppColors.white
                        : AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSearchField() {
    return TextField(
      controller: controller.searchController,
      onChanged: controller.updateSearchQuery,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: '搜索片名、年份、类型',
        prefixIcon: const Icon(CupertinoIcons.search, size: 20),
        suffixIcon: controller.searchController.text.isEmpty
            ? null
            : IconButton(
                tooltip: '清空搜索',
                onPressed: controller.clearSearch,
                icon: const Icon(CupertinoIcons.clear_circled_solid, size: 19),
              ),
        filled: true,
        fillColor: AppColors.cardBackground,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 11,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildTypeFilters() {
    return SizedBox(
      height: 34,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: MediaContentType.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 7),
        itemBuilder: (context, index) {
          final type = MediaContentType.values[index];
          final selected = controller.selectedContentType == type;
          return ChoiceChip(
            label: Text(type.label),
            selected: selected,
            onSelected: selected
                ? null
                : (_) => controller.selectContentType(type),
            visualDensity: VisualDensity.compact,
            selectedColor: AppColors.primary,
            backgroundColor: AppColors.cardBackground,
            labelStyle: AppTextStyles.labelMedium.copyWith(
              color: selected ? AppColors.white : AppColors.textSecondary,
              fontWeight: FontWeight.w700,
            ),
            side: BorderSide(
              color: selected
                  ? AppColors.primary
                  : AppColors.textSecondary.withValues(alpha: 0.14),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSortControl() {
    return Row(
      children: [
        Text(
          '找到 ${controller.visibleFavoriteList.length} 部',
          style: AppTextStyles.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const Spacer(),
        PopupMenuButton<FavoriteSortOrder>(
          tooltip: '收藏排序',
          initialValue: controller.sortOrder,
          onSelected: controller.selectSortOrder,
          itemBuilder: (_) => const [
            PopupMenuItem(value: FavoriteSortOrder.newest, child: Text('最近收藏')),
            PopupMenuItem(value: FavoriteSortOrder.oldest, child: Text('最早收藏')),
          ],
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.swap_vert_rounded, size: 18),
              const SizedBox(width: 4),
              Text(controller.sortLabel, style: AppTextStyles.labelMedium),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFilteredEmpty() {
    final title = controller.hasActiveFilters ? '没有找到匹配的收藏' : '暂无收藏';
    final message = controller.hasActiveFilters
        ? '试试更换关键词或筛选条件'
        : '收藏喜欢的影视后会出现在这里';

    return Padding(
      padding: const EdgeInsets.only(top: 36),
      child: EmptyWidget(
        icon: Icons.favorite_border_rounded,
        title: title,
        message: message,
      ),
    );
  }

  /// 构建收藏项
  Widget _buildFavoriteItem(FavoriteRecord record, int index) {
    final entity = record.entity;
    final history = controller.historyForFavorite(entity);
    final canContinue = controller.canContinue(entity);
    final hasStarted = controller.hasStarted(entity);

    return TweenAnimationBuilder<double>(
      duration: Duration(milliseconds: 300 + (index * 50)),
      tween: Tween(begin: 0.0, end: 1.0),
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 20 * (1 - value)),
          child: Opacity(
            opacity: value,
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.mask.withValues(alpha: 0.05 * value),
                    blurRadius: 4 * value,
                    offset: Offset(0, 2 * value),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    controller.onJumpVideoDetailPage(entity);
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        // 缩略图
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: CachedNetworkImageWidget(
                            entity.vodPic ?? '',
                            width: 60,
                            height: 60 * 16 / 12,
                          ),
                        ),
                        const SizedBox(width: 12),
                        // 内容区域
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // 标题
                              Text(
                                entity.vodName ?? '',
                                style: AppTextStyles.bodyLarge.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 8),
                              // 源标签
                              if (entity.sourceName.isNotEmpty) ...[
                                _buildSourceTag(entity.sourceName),
                                const SizedBox(height: 8),
                              ],
                              _buildFavoriteMeta(entity, record.contentType),
                              if (history != null && hasStarted) ...[
                                const SizedBox(height: 8),
                                _buildProgressInfo(history),
                              ],
                              const SizedBox(height: 8),
                              // 详细信息
                              _buildDetailInfo(entity),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        _buildActionArea(
                          entity: entity,
                          canContinue: canContinue,
                          hasStarted: hasStarted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildFavoriteMeta(
    MovieDetailEntity entity,
    MediaContentType contentType,
  ) {
    final episodeCount = entity.getEpisodeList().length;
    final tags = <Widget>[];
    tags.add(_buildMetaTag(contentType.label, AppColors.primary));
    if (episodeCount > 0) {
      tags.add(_buildMetaTag('$episodeCount 集', AppColors.success));
    }
    if ((entity.vodYear ?? '').isNotEmpty) {
      tags.add(_buildMetaTag(entity.vodYear!, AppColors.textSecondary));
    }
    if ((entity.vodArea ?? '').isNotEmpty) {
      tags.add(_buildMetaTag(entity.vodArea!, AppColors.textSecondary));
    }
    if (tags.isEmpty) {
      return const SizedBox.shrink();
    }

    return Wrap(spacing: 6, runSpacing: 4, children: tags);
  }

  Widget _buildMetaTag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Text(
        text,
        style: AppTextStyles.labelSmall.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildProgressInfo(MovieDetailEntity history) {
    final percent = app.historyService.calculateWatchProgressPercent(history);
    final episodeLabel = app.historyService.formatHistoryEpisodeLabel(history);
    final progressSummary = app.historyService.formatHistoryProgressSummary(
      history,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.play_circle_outline_rounded,
              size: 14,
              color: AppColors.primary,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                '$episodeLabel · $progressSummary',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: percent / 100,
            minHeight: 4,
            backgroundColor: AppColors.textTertiary.withValues(alpha: 0.16),
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
          ),
        ),
      ],
    );
  }

  Widget _buildActionArea({
    required MovieDetailEntity entity,
    required bool canContinue,
    required bool hasStarted,
  }) {
    final label = canContinue
        ? '继续'
        : hasStarted
        ? '重看'
        : '开始';

    return SizedBox(
      width: 52,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton.filled(
            tooltip: label,
            onPressed: () {
              HapticFeedback.lightImpact();
              controller.onJumpVideoDetailPage(entity);
            },
            style: IconButton.styleFrom(
              backgroundColor: canContinue
                  ? AppColors.primary
                  : AppColors.textSecondary.withValues(alpha: 0.12),
              foregroundColor: canContinue
                  ? AppColors.white
                  : AppColors.textSecondary,
              minimumSize: const Size(38, 38),
            ),
            icon: Icon(
              canContinue ? Icons.play_arrow_rounded : Icons.movie_creation,
              size: 22,
            ),
          ),
          Text(
            label,
            style: AppTextStyles.labelSmall.copyWith(
              color: canContinue ? AppColors.primary : AppColors.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          IconButton(
            tooltip: '删除收藏',
            onPressed: () async {
              HapticFeedback.lightImpact();
              await controller.deleteFavorite(entity);
            },
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            icon: Icon(
              Icons.heart_broken,
              size: 18,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  /// 构建源标签
  Widget _buildSourceTag(String sourceName) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary, width: 1),
      ),
      child: Text(
        sourceName,
        style: AppTextStyles.labelSmall.copyWith(
          color: AppColors.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  /// 构建详细信息
  Widget _buildDetailInfo(MovieDetailEntity entity) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 地区/语言/年份
        Row(
          children: [
            Icon(Icons.movie, size: 14, color: AppColors.textSecondary),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                '${entity.vodArea}/${entity.vodLang}/${entity.vodYear}',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        // 发布时间
        if (entity.vodPubdate?.isNotEmpty == true)
          Row(
            children: [
              Icon(Icons.schedule, size: 14, color: AppColors.textSecondary),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '发布时间: ${entity.vodPubdate}',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
      ],
    );
  }

  Future<void> _showClearConfirm(FavoriteController controller) async {
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('清空全部收藏'),
        content: Text(
          '将删除当前账号的 ${controller.favoriteList.length} 部收藏，且不可恢复。当前搜索和筛选条件不会限制删除范围，是否继续？',
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Get.back(result: true),
            child: const Text('清空全部'),
          ),
        ],
      ),
    );
    if (confirmed == true) await controller.clearAllFavorites();
  }
}
