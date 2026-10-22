import 'package:zhenhe/app/common/mouse_horizontal_scroll_view.dart';
import 'package:zhenhe/app/common/video_player/player_widget.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:zhenhe/app/common/movie_content_widget_enhanced.dart';
import 'package:zhenhe/app/utils/downloader/download_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/common/liquid_glass_widget.dart';
import '../controllers/multi_source_controller.dart';
import '../controllers/video_detail_controller.dart';

class _MovieMetaTag {
  final String label;
  final Color color;

  const _MovieMetaTag(this.label, this.color);
}

class VideoDetailView extends GetView<VideoDetailController> {
  const VideoDetailView({super.key});

  Widget itemBuilder(BuildContext context, int index) {
    String name = controller.episodes[index].name;
    bool isSelected =
        controller.playerController.curEpisodeIndex.value == index;
    final watchLabel = _episodeWatchLabel(index);
    final downloadStatus = controller.downloadStatusForEpisode(index);
    final statusLabel = downloadStatus == null
        ? watchLabel
        : controller.compactDownloadStatusLabel(downloadStatus);
    final statusColor = downloadStatus == null
        ? AppColors.success
        : _episodeDownloadStatusColor(downloadStatus);
    final borderColor = isSelected
        ? AppColors.primary
        : statusLabel != null && statusLabel.isNotEmpty
        ? statusColor.withValues(alpha: 0.35)
        : AppColors.textSecondary.withValues(alpha: 0.2);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          if (isSelected) return;
          controller.playWithIndex(index);
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          alignment: Alignment.center,
          constraints: const BoxConstraints(minWidth: 58, maxWidth: 126),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primary.withValues(alpha: 0.1)
                : AppColors.cardBackground,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor, width: 1),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.2),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.bodySmall.copyWith(
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.textPrimary,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
              if (statusLabel != null && statusLabel.isNotEmpty) ...[
                const SizedBox(width: 5),
                Text(
                  statusLabel,
                  style: AppTextStyle.bodySmall.copyWith(
                    fontSize: 9,
                    color: isSelected ? AppColors.primary : statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget episodeListItemBuilder(BuildContext context, int itemIndex) {
    final indexes = controller.visibleEpisodeIndexes;
    if (itemIndex < 0 || itemIndex >= indexes.length) {
      return const SizedBox.shrink();
    }
    return itemBuilder(context, indexes[itemIndex]);
  }

  Widget separatorBuilder(BuildContext context, int index) {
    return const SizedBox(width: 4);
  }

  String? _episodeWatchLabel(int index) {
    final historyIndex = controller.movieEntity.historyPlayIndex;
    if (historyIndex < 0 || controller.movieEntity.historyTime <= 0) {
      return null;
    }
    if (index == historyIndex && controller.movieEntity.historyPosition > 0) {
      return '上次';
    }
    if (index < historyIndex) {
      return '已看';
    }
    return null;
  }

  Color _episodeDownloadStatusColor(DownloadStatus status) {
    switch (status) {
      case DownloadStatus.notStarted:
        return AppColors.textSecondary;
      case DownloadStatus.downloading:
        return AppColors.primary;
      case DownloadStatus.paused:
        return AppColors.warning;
      case DownloadStatus.completed:
        return AppColors.success;
      case DownloadStatus.failed:
        return AppColors.error;
      case DownloadStatus.waiting:
        return AppColors.warning;
    }
  }

  Widget _buildEpisodeList() {
    Widget buildList() {
      return SizedBox(
        height: 40,
        child: MouseHorizontalScrollView(
          builder: (context, scrollController) => ListView.separated(
            controller: scrollController,
            scrollDirection: Axis.horizontal,
            itemBuilder: episodeListItemBuilder,
            separatorBuilder: separatorBuilder,
            itemCount: controller.visibleEpisodeIndexes.length,
          ),
        ),
      );
    }

    if (!Get.isRegistered<DownloadManager>()) {
      return buildList();
    }

    return GetBuilder<DownloadManager>(builder: (_) => buildList());
  }

  Widget _buildEpisodeSegments() {
    final count = controller.episodeSegmentCount;
    if (count <= 1) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SizedBox(
        height: 28,
        child: MouseHorizontalScrollView(
          builder: (context, scrollController) => ListView.separated(
            controller: scrollController,
            scrollDirection: Axis.horizontal,
            itemCount: count,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (context, segment) {
              final isSelected = controller.selectedEpisodeSegment == segment;
              return InkWell(
                onTap: isSelected
                    ? null
                    : () => controller.selectEpisodeSegment(segment),
                borderRadius: BorderRadius.circular(7),
                child: Container(
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.primary.withValues(alpha: 0.1)
                        : AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.textSecondary.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Text(
                    controller.episodeSegmentLabel(segment),
                    style: AppTextStyle.bodySmall.copyWith(
                      fontSize: 11,
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.textSecondary,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget videoDetailInfo() {
    return AnimatedContainer(
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      margin: const EdgeInsets.all(8),
      padding: const EdgeInsets.all(8),
      duration: const Duration(milliseconds: 300),
      child: ListView(
        padding: const EdgeInsets.all(0),
        children: [
          // 标题区域
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.1),
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        controller.movieEntity.vodName ?? '--',
                        style: AppTextStyle.xiHeadlineMedium.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Obx(
                          () => LiquidGlassButton(
                            semanticLabel: controller.isFavorited.isTrue
                                ? '取消收藏'
                                : '收藏',
                            sfSymbol: controller.isFavorited.isTrue
                                ? 'heart.fill'
                                : 'heart',
                            icon: controller.isFavorited.isTrue
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            iconColor: controller.isFavorited.isTrue
                                ? AppColors.error
                                : AppColors.textSecondary,
                            onTap: controller.onTapFavorite,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Container(
                          width: 1,
                          height: 24,
                          color: AppColors.textSecondary.withValues(alpha: 0.1),
                        ),
                        LiquidGlassButton(
                          semanticLabel: '分享',
                          sfSymbol: 'square.and.arrow.up',
                          icon: Icons.ios_share_rounded,
                          onTap: controller.onTapShare,
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _buildMovieMetaTags(),
              ],
            ),
          ),
          const SizedBox(height: 15),

          // 播放源选择区域(平铺展示)
          Obx(() {
            final multiSourceController = controller.multiSourceController;

            // 自动触发搜索
            if (!multiSourceController.hasSearched.value &&
                !multiSourceController.isSearching.value) {
              Future.microtask(
                () => multiSourceController.searchAlternativeSources(),
              );
            }

            final sources = multiSourceController.alternativeSources;
            final isSearching = multiSourceController.isSearching.value;
            final completedSources =
                multiSourceController.completedSources.value;
            final totalSources = multiSourceController.totalSources.value;
            final isVipSmartSource =
                multiSourceController.isVipSmartSourceEnabled &&
                sources.length > 1;
            final searchProgressText = totalSources > 0
                ? '$completedSources/$totalSources'
                : '搜索中';

            // 如果正在搜索或有源,显示播放源列表
            if (isSearching || sources.isNotEmpty) {
              return Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    width: 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 标题
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.video_library_outlined,
                            color: AppColors.primary,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '播放源',
                          style: AppTextStyle.xiHeadlineSmall.copyWith(
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                        const Spacer(),
                        if (isSearching)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  value: totalSources > 0
                                      ? (completedSources / totalSources).clamp(
                                          0.0,
                                          1.0,
                                        )
                                      : null,
                                  strokeWidth: 2,
                                  color: AppColors.primary,
                                  backgroundColor: AppColors.primary.withValues(
                                    alpha: 0.12,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                searchProgressText,
                                style: AppTextStyle.bodySmall.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          )
                        else
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isVipSmartSource) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.warning.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '智能推荐',
                                    style: AppTextStyle.bodySmall.copyWith(
                                      color: AppColors.warning,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.1,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '${sources.length}个源',
                                  style: AppTextStyle.bodySmall.copyWith(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // 源列表(单选)
                    if (sources.isEmpty && isSearching)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            '正在搜索其他播放源...',
                            style: AppTextStyle.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      )
                    else ...[
                      Wrap(
                        spacing: 5,
                        runSpacing: 5,
                        children: List.generate(sources.length, (index) {
                          final source = sources[index];
                          final isCurrent =
                              source.sourceUrl ==
                                  controller.movieEntity.sourceUrl &&
                              source.vodId == controller.movieEntity.vodId;
                          final episodeCount = source.getEpisodeList().length;
                          final isSmartRecommended = multiSourceController
                              .isSmartRecommendedSource(source);
                          final qualityBadges = multiSourceController
                              .buildSourceQualityBadges(
                                source,
                                isCurrent: isCurrent,
                                isSmartRecommended: isSmartRecommended,
                              );
                          final compactBadge = _pickCompactSourceBadge(
                            qualityBadges,
                            isCurrent: isCurrent,
                          );

                          return Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: isCurrent
                                  ? null
                                  : () {
                                      multiSourceController.switchToSource(
                                        source,
                                      );
                                    },
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                constraints: const BoxConstraints(
                                  minWidth: 96,
                                  maxWidth: 196,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: isCurrent
                                      ? AppColors.primary.withValues(
                                          alpha: 0.15,
                                        )
                                      : AppColors.cardBackground,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isCurrent
                                        ? AppColors.primary
                                        : AppColors.textSecondary.withValues(
                                            alpha: 0.2,
                                          ),
                                    width: 1.5,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        source.sourceName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyle.bodySmall.copyWith(
                                          color: isCurrent
                                              ? AppColors.primary
                                              : AppColors.textPrimary,
                                          fontWeight: isCurrent
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      '$episodeCount集',
                                      style: AppTextStyle.bodySmall.copyWith(
                                        fontSize: 10,
                                        color: isCurrent
                                            ? AppColors.primary
                                            : AppColors.textSecondary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    if (compactBadge != null) ...[
                                      const SizedBox(width: 5),
                                      _buildSourceQualityBadge(compactBadge),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                      if (isSearching) ...[
                        const SizedBox(height: 10),
                        Text(
                          totalSources > 0
                              ? '已找到 ${sources.length} 个源，正在继续搜索其他播放源（$searchProgressText）'
                              : '已找到 ${sources.length} 个源，正在继续搜索其他播放源...',
                          style: AppTextStyle.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              );
            }

            // 无源且未搜索,不显示
            return const SizedBox.shrink();
          }),

          const SizedBox(height: 15),

          if (controller.episodes.isNotEmpty) ...[
            // 选集区域
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.background.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.textSecondary.withValues(alpha: 0.1),
                  width: 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.playlist_play_outlined,
                          color: AppColors.primary,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '选集',
                          style: AppTextStyle.xiHeadlineSmall.copyWith(
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.background.withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: '下载视频',
                              onPressed: controller.onTapDownload,
                              icon: Icon(
                                Icons.download_outlined,
                                color: AppColors.textSecondary,
                                size: 18,
                              ),
                            ),
                            IconButton(
                              tooltip: '查看选集',
                              onPressed: controller.showEpisodes,
                              icon: Icon(
                                Icons.view_module_rounded,
                                color: AppColors.textSecondary,
                                size: 18,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildEpisodeSegments(),
                  _buildEpisodeList(),
                ],
              ),
            ),
            const SizedBox(height: 15),
          ],
          // 使用增强版的影视内容组件
          MovieContentWidgetEnhanced(
            movieEntity: controller.movieEntity,
            doubanController: controller,
            showOverlay: controller.showDetailOverlay,
            closeOverlay: controller.closeDetailOverlay,
          ),
        ],
      ),
    );
  }

  Widget _buildMovieMetaTags() {
    final tags = _movieMetaTags();
    if (tags.isEmpty) {
      return const SizedBox.shrink();
    }

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: tags.map((tag) {
        return _buildMovieMetaTag(tag.label, tag.color);
      }).toList(),
    );
  }

  List<_MovieMetaTag> _movieMetaTags() {
    final entity = controller.movieEntity;
    final tags = <_MovieMetaTag>[];

    void add(String? value, Color color) {
      final text = value?.trim();
      if (text == null || text.isEmpty) return;
      if (tags.any((tag) => tag.label == text)) return;
      tags.add(_MovieMetaTag(text, color));
    }

    add(entity.vodYear, AppColors.textSecondary);
    add(entity.vodArea, AppColors.primary);
    add(entity.vodClass, AppColors.success);
    add(entity.vodLang, AppColors.warning);
    add(entity.vodRemarks, AppColors.textSecondary);

    final score = entity.vodDoubanScore;
    if (score != null && score.trim().isNotEmpty && score.trim() != '0') {
      add('豆瓣 $score', AppColors.warning);
    }

    if (controller.episodes.isNotEmpty) {
      add('${controller.episodes.length}集', AppColors.primary);
    }

    return tags.take(8).toList();
  }

  Widget _buildMovieMetaTag(String text, Color color) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 120),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyle.bodySmall.copyWith(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  SourceQualityBadge? _pickCompactSourceBadge(
    List<SourceQualityBadge> badges, {
    required bool isCurrent,
  }) {
    if (badges.isEmpty) return null;
    if (isCurrent) {
      for (final badge in badges) {
        if (badge.label == '当前') return badge;
      }
      return badges.first;
    }
    const priority = ['已自动避开', '失败过', '智能推荐', '推荐', '响应慢', '响应快', '可播放'];
    for (final label in priority) {
      for (final badge in badges) {
        if (badge.label == label) return badge;
      }
    }
    return badges.first;
  }

  Widget _buildSourceQualityBadge(SourceQualityBadge badge) {
    final color = _sourceQualityColor(badge.tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Text(
        _compactSourceQualityLabel(badge.label),
        style: AppTextStyle.bodySmall.copyWith(
          fontSize: 7,
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  String _compactSourceQualityLabel(String label) {
    switch (label) {
      case '已自动避开':
        return '避开';
      case '失败过':
        return '失败';
      case '智能推荐':
        return '智荐';
      case '推荐':
        return '荐';
      case '响应慢':
        return '慢';
      case '响应快':
        return '快';
      case '可播放':
        return '可播';
      default:
        return label;
    }
  }

  Color _sourceQualityColor(SourceQualityTone tone) {
    switch (tone) {
      case SourceQualityTone.primary:
        return AppColors.primary;
      case SourceQualityTone.success:
        return AppColors.success;
      case SourceQualityTone.warning:
        return AppColors.warning;
      case SourceQualityTone.error:
        return AppColors.error;
      case SourceQualityTone.neutral:
        return AppColors.textSecondary;
    }
  }

  Widget _detailPane() {
    return Stack(
      fit: StackFit.expand,
      children: [
        videoDetailInfo(),
        Obx(() {
          final overlay = controller.detailOverlay.value;
          if (overlay == null) {
            return const SizedBox.shrink();
          }

          return Positioned.fill(
            child: Material(
              color: Colors.black.withValues(alpha: 0.28),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final maxHeight = constraints.maxHeight;
                  final panelHeight = maxHeight < 420
                      ? maxHeight
                      : maxHeight * 0.9;

                  return CallbackShortcuts(
                    bindings: {
                      const SingleActivator(LogicalKeyboardKey.escape):
                          controller.closeDetailOverlay,
                    },
                    child: Focus(
                      autofocus: true,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: controller.closeDetailOverlay,
                              child: const SizedBox.expand(),
                            ),
                          ),
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: TweenAnimationBuilder<double>(
                              key: ValueKey(overlay),
                              tween: Tween(begin: 1, end: 0),
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOutCubic,
                              builder: (context, value, child) {
                                return FractionalTranslation(
                                  translation: Offset(0, value),
                                  child: Opacity(
                                    opacity: 1 - value.clamp(0, 1),
                                    child: child,
                                  ),
                                );
                              },
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxHeight: panelHeight,
                                ),
                                child: SizedBox(
                                  width: double.infinity,
                                  child: Material(
                                    color: Colors.transparent,
                                    child: overlay,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          );
        }),
      ],
    );
  }

  /// 构建播放器组件
  Widget _buildPlayer() {
    return PlayerWidget();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final hasDetailOverlay = controller.detailOverlay.value != null;
      return PopScope(
        canPop: !hasDetailOverlay,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop && hasDetailOverlay) {
            controller.closeDetailOverlay();
          }
        },
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: GetBuilder<VideoDetailController>(
            builder: (controller) {
              return OrientationBuilder(
                builder: (ctx, orientation) {
                  double width = MediaQuery.sizeOf(ctx).width;
                  double height = MediaQuery.sizeOf(ctx).height;
                  bool isLand = width > 600 && width / height > 1;
                  // 横屏
                  if (isLand) {
                    return Row(
                      children: [
                        Expanded(flex: 2, child: _buildPlayer()),
                        if (!controller.playerController.isFullScreen)
                          Expanded(flex: 1, child: _detailPane()),
                      ],
                    );
                  }
                  // 竖屏
                  return Column(
                    children: [
                      Expanded(
                        flex: 1,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: _buildPlayer(),
                        ),
                      ),
                      if (!controller.playerController.isFullScreen)
                        Expanded(flex: 2, child: _detailPane()),
                    ],
                  );
                },
              );
            },
          ),
        ),
      );
    });
  }
}
