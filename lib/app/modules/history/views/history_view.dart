import 'package:zhenhe/app/design/components/zh_icon_button.dart';
import 'package:zhenhe/app/common/empty_widget.dart';
import 'package:zhenhe/app/services/history_service.dart';
import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../../app_session.dart';
import '../../../common/cached_network_image_widget.dart';
import '../../../data/movie_detail_entity.dart';
import '../../../design/colors/app_colors.dart';
import '../../../design/typography/app_text_styles.dart';
import '../controllers/history_controller.dart';

class HistoryView extends GetView<HistoryController> {
  const HistoryView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('观看记录'),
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
          GetBuilder<HistoryController>(
            builder: (controller) {
              return ZhIconButton(
                tooltip: controller.isClearing ? '正在清空历史' : '清空历史',
                icon: controller.isClearing
                    ? Icons.hourglass_top_rounded
                    : Icons.delete_sweep_rounded,
                onPressed:
                    controller.historyList.isEmpty || controller.isClearing
                    ? null
                    : () => _showClearConfirm(controller),
              );
            },
          ),
          const SizedBox(width: 8),
          ZhIconButton(
            tooltip: '观看分析',
            icon: Icons.bar_chart_rounded,
            onPressed: () {
              Get.toNamed(
                '/analytics',
                arguments: const {'historyAccessGranted': true},
              );
            },
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: GetBuilder<HistoryController>(
        builder: (controller) {
          if (controller.historyList.isEmpty) {
            return const Center(child: EmptyWidget());
          }
          return SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _buildSearchField(controller),
                      const SizedBox(height: 14),
                      if (controller.latestPlayableHistory != null) ...[
                        _buildContinueTaskCard(
                          controller,
                          controller.latestPlayableHistory!,
                        ),
                        const SizedBox(height: 16),
                      ],
                      _buildHistorySummary(controller),
                      const SizedBox(height: 12),
                      if (controller.visibleHistoryList.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 32),
                          child: EmptyWidget(
                            icon: CupertinoIcons.search,
                            title: '没有找到匹配的观看记录',
                            message: '试试其他片名、年份、类型或剧集名称',
                          ),
                        )
                      else
                        ...List.generate(controller.visibleHistoryList.length, (
                          index,
                        ) {
                          final entity = controller.visibleHistoryList[index];
                          final episodes = entity.getEpisodeList();

                          if (episodes.isEmpty) {
                            return const SizedBox.shrink();
                          }

                          final playIndex = app.historyService
                              .resolveHistoryEpisodeIndex(entity);
                          final episode = episodes[playIndex];
                          final percent = app.historyService
                              .calculateWatchProgressPercent(entity);

                          return Padding(
                            padding: EdgeInsets.only(
                              bottom:
                                  index ==
                                      controller.visibleHistoryList.length - 1
                                  ? 0
                                  : 12,
                            ),
                            child: _buildHistoryItem(
                              entity,
                              episode,
                              percent,
                              index,
                            ),
                          );
                        }),
                    ],
                  ),
                ),
                _buildPrivacyNotice(),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSearchField(HistoryController controller) {
    return TextField(
      controller: controller.searchController,
      onChanged: controller.updateSearchQuery,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: '搜索片名、年份、类型或剧集',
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

  Widget _buildContinueTaskCard(
    HistoryController controller,
    MovieDetailEntity entity,
  ) {
    final percent = app.historyService.calculateWatchProgressPercent(entity);
    final episodeLabel = app.historyService.formatHistoryEpisodeLabel(entity);
    final progressSummary = app.historyService.formatHistoryProgressSummary(
      entity,
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.16)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: CachedNetworkImageWidget(
              entity.vodPic ?? '',
              width: 64,
              height: 86,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '继续观看',
                  style: AppTextStyles.labelMedium.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  entity.vodName ?? '未知影片',
                  style: AppTextStyles.bodyLarge.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  '$episodeLabel · $progressSummary',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: percent / 100,
                    minHeight: 5,
                    backgroundColor: AppColors.textTertiary.withValues(
                      alpha: 0.18,
                    ),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          IconButton.filled(
            tooltip: '继续播放',
            onPressed: () {
              HapticFeedback.lightImpact();
              controller.jumpVideoDetail(entity);
            },
            style: IconButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.onPrimary,
              minimumSize: const Size(42, 42),
            ),
            icon: const Icon(Icons.play_arrow_rounded, size: 26),
          ),
        ],
      ),
    );
  }

  Widget _buildHistorySummary(HistoryController controller) {
    return Row(
      children: [
        Text(
          '全部记录',
          style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(width: 8),
        _buildSummaryPill('${controller.visibleHistoryList.length} 部'),
        const SizedBox(width: 6),
        _buildSummaryPill('${controller.unfinishedCount} 部可续播'),
      ],
    );
  }

  Widget _buildSummaryPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.textSecondary.withValues(alpha: 0.08),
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

  Future<void> _showClearConfirm(HistoryController controller) async {
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('清空观看记录'),
        content: Text(
          app.isLogin() ? '将清空当前账号和本机的观看记录，是否继续？' : '将清空当前设备上的观看记录，是否继续？',
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Get.back(result: true),
            child: const Text('清空'),
          ),
        ],
      ),
    );

    if (confirmed != true) {
      return;
    }

    await controller.clearAllHistory();
    ToastUtil.show('已清空观看记录');
  }

  /// 构建历史记录项
  Widget _buildHistoryItem(
    MovieDetailEntity entity,
    MovieEpisodeEntity episode,
    double percent,
    int index,
  ) {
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
                    controller.jumpVideoDetail(entity);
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
                              // 标题和集数
                              Text(
                                '${entity.vodName}',
                                style: AppTextStyles.bodyLarge.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      episode.name,
                                      style: AppTextStyles.bodySmall.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    app.historyService.formatLastWatchTime(
                                      entity,
                                    ),
                                    style: AppTextStyles.labelSmall.copyWith(
                                      color: AppColors.textTertiary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              // 源标签和进度
                              Row(
                                children: [
                                  if (entity.sourceName.isNotEmpty) ...[
                                    _buildSourceTag(entity.sourceName),
                                    const SizedBox(width: 8),
                                  ],
                                  Expanded(
                                    child: _buildProgressInfo(entity, percent),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton.filled(
                              tooltip: '继续播放',
                              onPressed: () {
                                HapticFeedback.lightImpact();
                                controller.jumpVideoDetail(entity);
                              },
                              style: IconButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: AppColors.onPrimary,
                                minimumSize: const Size(34, 34),
                                padding: EdgeInsets.zero,
                              ),
                              icon: const Icon(
                                Icons.play_arrow_rounded,
                                size: 22,
                              ),
                            ),
                            IconButton(
                              tooltip: '删除历史记录',
                              onPressed: () {
                                HapticFeedback.lightImpact();
                                app.historyService.removeHistory(entity);
                                ToastUtil.show('已删除记录');
                                controller.fetchHistoryList();
                              },
                              icon: Icon(
                                CupertinoIcons.trash_fill,
                                size: 17,
                                color: AppColors.textSecondary,
                              ),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 30,
                                minHeight: 30,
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
          ),
        );
      },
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

  /// 构建进度信息
  Widget _buildProgressInfo(MovieDetailEntity entity, double percent) {
    final displayPercent = percent.ceil();
    final remainingText = app.historyService.formatRemainingWatchTime(entity);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.play_circle_outline, size: 16, color: AppColors.primary),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                remainingText.isEmpty
                    ? '已看 $displayPercent%'
                    : '已看 $displayPercent%，$remainingText',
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
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            value: percent / 100,
            backgroundColor: AppColors.textTertiary.withValues(alpha: 0.2),
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
            minHeight: 4,
          ),
        ),
      ],
    );
  }

  /// 构建隐私说明
  Widget _buildPrivacyNotice() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: AppColors.mask.withValues(alpha: 0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(Icons.security, size: 20, color: AppColors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '请放心帧盒文音非常注重您的隐私。最近的观看记录会同步到你的账号，用于多端续播。最多保存 ${HistoryService.maxCount} 条记录，超出后自动移除最早的观看记录',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
