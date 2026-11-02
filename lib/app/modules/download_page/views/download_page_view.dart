import 'package:zhenhe/app/design/components/zh_icon_button.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../utils/downloader/download_manager.dart';
import '../../../common/empty_widget.dart';
import '../../../common/cached_network_image_widget.dart';
import '../../../design/colors/app_colors.dart';
import '../../../design/typography/app_text_styles.dart';
import '../controllers/download_page_controller.dart';

/// 下载页面视图
///
/// 显示所有下载任务，支持开始、暂停、恢复、删除等操作
class DownloadPageView extends GetView<DownloadPageController> {
  const DownloadPageView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('我的下载'),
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
          ZhIconButton(
            tooltip: '删除全部下载',
            icon: CupertinoIcons.trash_fill,
            onPressed: controller.deleteAllDownloads,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Obx(() {
        final downloadTasks = controller.downloadTasks;
        final visibleGroups = controller.visibleDownloadGroups;
        // ListView 的 itemBuilder 会在 Obx builder 返回后才执行，必须在这里
        // 主动读取响应式值，确保展开状态变化能够触发整个列表重建。
        final expandedGroupKeys = controller.expandedGroupKeys.value.toSet();

        if (downloadTasks.isEmpty) {
          return const Center(child: EmptyWidget());
        }

        return SafeArea(
          child: Column(
            children: [
              // 下载统计信息
              _buildDownloadStats(visibleGroups.length),
              _buildFilterTabs(),

              // 下载任务列表
              Expanded(
                child: visibleGroups.isEmpty
                    ? _buildFilteredEmpty()
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: visibleGroups.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: 12),
                        itemBuilder: (ctx, index) {
                          final group = visibleGroups[index];
                          return _buildDownloadGroup(
                            group,
                            index,
                            expanded: expandedGroupKeys.contains(group.key),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      }),
    );
  }

  /// 构建下载统计信息
  Widget _buildDownloadStats(int visibleGroupCount) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.16)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              CupertinoIcons.arrow_down_circle_fill,
              color: AppColors.primary,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '离线缓存',
                  style: AppTextStyles.bodyLarge.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 6,
                  runSpacing: 5,
                  children: [
                    _buildStatPill('$visibleGroupCount 部影视'),
                    _buildStatPill('${controller.downloadTasks.length} 个任务'),
                    _buildStatPill('${controller.activeCount} 个进行中'),
                    _buildStatPill('${controller.completedCount} 个可播放'),
                    if (controller.totalDownloadedBytes > 0)
                      _buildStatPill(
                        '已缓存 ${controller.formatFileSize(controller.totalDownloadedBytes)}',
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.cardBackground.withValues(alpha: 0.9),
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(13, 0, 13, 0),
      child: Row(
        children: DownloadTaskFilter.values.map((filter) {
          final isSelected = controller.selectedFilter.value == filter;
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
                    '${controller.filterLabel(filter)} ${controller.filterCount(filter)}',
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
      ),
    );
  }

  Widget _buildFilteredEmpty() {
    final title = switch (controller.selectedFilter.value) {
      DownloadTaskFilter.active => '暂无进行中的下载',
      DownloadTaskFilter.completed => '暂无已完成缓存',
      DownloadTaskFilter.attention => '暂无待处理任务',
      DownloadTaskFilter.all => '暂无下载任务',
    };
    return Center(
      child: EmptyWidget(
        icon: CupertinoIcons.arrow_down_circle,
        title: title,
        message: '切换上方筛选查看其他下载状态',
      ),
    );
  }

  Widget _buildDownloadGroup(
    DownloadWorkGroup group,
    int index, {
    required bool expanded,
  }) {
    final task = group.representative;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.textSecondary.withValues(alpha: 0.12),
        ),
      ),
      child: Column(
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                controller.onGroupCardTap(group);
              },
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: CachedNetworkImageWidget(
                        task.movieEntity.vodPic ?? '',
                        width: 54,
                        height: 72,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            task.movieEntity.vodName ?? '未知影视',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodyLarge.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Wrap(
                            spacing: 6,
                            runSpacing: 5,
                            children: [
                              _buildStatPill('${group.tasks.length} 集'),
                              _buildStatPill('${group.completedCount} 集完成'),
                              if (group.activeCount > 0)
                                _buildStatPill('${group.activeCount} 集进行中'),
                              if (group.attentionCount > 0)
                                _buildStatPill('${group.attentionCount} 集待处理'),
                              if (group.downloadedBytes > 0)
                                _buildStatPill(
                                  controller.formatFileSize(
                                    group.downloadedBytes,
                                  ),
                                ),
                            ],
                          ),
                          if (group.hasActiveTasks) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(2),
                                    child: LinearProgressIndicator(
                                      value: group.progress,
                                      backgroundColor: AppColors.textTertiary
                                          .withValues(alpha: 0.2),
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        AppColors.primary,
                                      ),
                                      minHeight: 4,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${(group.progress * 100).toInt()}%',
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (group.hasActiveTasks)
                      IconButton(
                        tooltip: '暂停整部下载',
                        onPressed: () async {
                          HapticFeedback.lightImpact();
                          await controller.pauseGroup(group);
                        },
                        icon: const Icon(CupertinoIcons.pause_circle, size: 21),
                      )
                    else if (group.hasResumableTasks)
                      IconButton(
                        tooltip: '继续整部下载',
                        onPressed: () async {
                          HapticFeedback.lightImpact();
                          await controller.resumeGroup(group);
                        },
                        icon: const Icon(CupertinoIcons.play_circle, size: 21),
                      ),
                    if (group.isCompleted)
                      IconButton(
                        tooltip: group.tasks.length == 1
                            ? '播放已下载视频'
                            : '展开并选择要播放的剧集',
                        onPressed: () async {
                          HapticFeedback.lightImpact();
                          if (group.tasks.length == 1) {
                            await controller.jumpToVideoDetail(
                              group.tasks.first,
                            );
                          } else {
                            controller.toggleGroup(group);
                          }
                        },
                        icon: Icon(
                          CupertinoIcons.play_circle_fill,
                          size: 21,
                          color: AppColors.success,
                        ),
                      ),
                    IconButton(
                      tooltip: '删除整部下载',
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        controller.deleteGroup(group);
                      },
                      icon: Icon(
                        CupertinoIcons.trash_fill,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    IconButton(
                      tooltip: expanded ? '收起剧集' : '展开剧集',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: 32,
                        height: 40,
                      ),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        controller.toggleGroup(group);
                      },
                      icon: Icon(
                        expanded
                            ? CupertinoIcons.chevron_up
                            : CupertinoIcons.chevron_down,
                        size: 17,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (expanded) ...[
            Divider(
              height: 1,
              color: AppColors.textSecondary.withValues(alpha: 0.12),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                children: List.generate(group.tasks.length, (taskIndex) {
                  return Padding(
                    padding: EdgeInsets.only(
                      bottom: taskIndex == group.tasks.length - 1 ? 0 : 10,
                    ),
                    child: _buildDownloadTaskItem(
                      group.tasks[taskIndex],
                      taskIndex,
                    ),
                  );
                }),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 构建下载任务项
  Widget _buildDownloadTaskItem(DownloadTask task, int index) {
    final episodes = task.movieEntity.getEpisodeList();
    final episode = episodes.isNotEmpty && task.episodeIndex < episodes.length
        ? episodes[task.episodeIndex]
        : null;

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
                    controller.jumpToVideoDetail(task);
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
                            task.movieEntity.vodPic ?? '',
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
                                task.movieEntity.vodName ?? '未知视频',
                                style: AppTextStyles.bodyLarge.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (episode != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  '剧集: ${episode.name}',
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                              const SizedBox(height: 8),
                              // 下载状态和进度
                              _buildDownloadStatus(task),
                              if (task.missingSegmentsMessage != null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  task.missingSegmentsMessage!,
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                              if (task.errorMessage?.isNotEmpty == true) ...[
                                const SizedBox(height: 6),
                                _buildErrorMessage(task.errorMessage!),
                              ],
                              const SizedBox(height: 8),
                              // 文件信息
                              _buildFileInfo(task),
                            ],
                          ),
                        ),
                        // 操作按钮
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildActionButton(task),
                            if (task.status == DownloadStatus.completed &&
                                task.hasMissingSegments)
                              IconButton(
                                tooltip: '补下载缺失片段',
                                onPressed: () async =>
                                    await controller.repairDownload(task),
                                icon: Icon(
                                  CupertinoIcons.arrow_clockwise,
                                  color: AppColors.primary,
                                  size: 20,
                                ),
                              ),
                            const SizedBox(height: 8),
                            IconButton(
                              tooltip: '删除下载任务',
                              onPressed: () {
                                HapticFeedback.lightImpact();
                                controller.deleteDownload(task);
                              },
                              icon: Icon(
                                CupertinoIcons.trash_fill,
                                color: AppColors.textSecondary,
                                size: 18,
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

  /// 构建下载状态
  Widget _buildDownloadStatus(DownloadTask task) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              controller.getDownloadStatusIcon(task.status),
              color: controller.getDownloadStatusColor(task.status),
              size: 16,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                task.status == DownloadStatus.completed &&
                        task.hasMissingSegments
                    ? '已完成（缺失 ${task.missingSegmentCount} 个片段）'
                    : controller.getDownloadStatusText(task.status),
                style: AppTextStyles.bodySmall.copyWith(
                  color: controller.getDownloadStatusColor(task.status),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (task.status == DownloadStatus.downloading)
              Text(
                '${(task.progress * 100).toInt()}%',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
        if (task.status == DownloadStatus.downloading) ...[
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: task.progress,
              backgroundColor: AppColors.textTertiary.withValues(alpha: 0.2),
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
              minHeight: 4,
            ),
          ),
        ],
      ],
    );
  }

  /// 构建文件信息
  Widget _buildFileInfo(DownloadTask task) {
    // 🔥 多源信息
    final currentSource = task.sourceName.isNotEmpty ? task.sourceName : '默认源';
    final totalSources = (task.allSources?.length ?? 0) + 1;
    final currentIndex = task.currentSourceIndex + 1;

    return Row(
      children: [
        Icon(Icons.info_outline, size: 14, color: AppColors.textSecondary),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            task.fileSize > 0
                ? '${controller.formatFileSize(task.downloadedSize)} / ${controller.formatFileSize(task.fileSize)}'
                : (task.isM3U8 ? 'M3U8格式' : 'MP4格式'),
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        // 🔥 显示当前源信息
        if (task.allSources != null && task.allSources!.isNotEmpty) ...[
          const SizedBox(width: 8),
          Icon(Icons.source_rounded, size: 14, color: AppColors.primary),
          const SizedBox(width: 4),
          Text(
            '$currentSource ($currentIndex/$totalSources)',
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        const SizedBox(width: 8),
        Text(
          controller.formatTime(task.createTime),
          style: AppTextStyles.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildErrorMessage(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          Icon(
            CupertinoIcons.exclamationmark_circle,
            size: 14,
            color: AppColors.error,
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              message,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建操作按钮
  Widget _buildActionButton(DownloadTask task) {
    switch (task.status) {
      case DownloadStatus.notStarted:
        return Container(
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: IconButton(
            tooltip: '开始下载',
            onPressed: () {
              HapticFeedback.lightImpact();
              controller.startDownload(task);
            },
            icon: Icon(
              CupertinoIcons.play_circle,
              color: AppColors.primary,
              size: 20,
            ),
          ),
        );

      case DownloadStatus.downloading:
        return Container(
          decoration: BoxDecoration(
            color: AppColors.warning.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: IconButton(
            tooltip: '暂停下载',
            onPressed: () {
              HapticFeedback.lightImpact();
              controller.pauseDownload(task);
            },
            icon: Icon(
              CupertinoIcons.pause_circle,
              color: AppColors.warning,
              size: 20,
            ),
          ),
        );

      case DownloadStatus.paused:
        return Container(
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: IconButton(
            tooltip: '继续下载',
            onPressed: () {
              HapticFeedback.lightImpact();
              controller.resumeDownload(task);
            },
            icon: Icon(
              CupertinoIcons.play_circle,
              color: AppColors.primary,
              size: 20,
            ),
          ),
        );

      case DownloadStatus.completed:
        return Container(
          decoration: BoxDecoration(
            color: AppColors.success.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: IconButton(
            tooltip: '播放已下载视频',
            onPressed: () {
              HapticFeedback.lightImpact();
              controller.jumpToVideoDetail(task);
            },
            icon: Icon(
              CupertinoIcons.play_circle,
              color: AppColors.success,
              size: 20,
            ),
          ),
        );

      case DownloadStatus.failed:
        return Container(
          decoration: BoxDecoration(
            color: AppColors.error.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: IconButton(
            tooltip: '重试下载',
            onPressed: () {
              HapticFeedback.lightImpact();
              controller.startDownload(task);
            },
            icon: Icon(
              CupertinoIcons.refresh,
              color: AppColors.error,
              size: 20,
            ),
          ),
        );

      case DownloadStatus.waiting:
        return Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.warning.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(AppColors.warning),
              ),
            ),
          ),
        );
    }
  }
}
