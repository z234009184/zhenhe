import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../../design/colors/color_font.dart';
import '../../../../routes/app_pages.dart';
import '../../controllers/search_controller.dart';
import 'search_movie_card.dart';

class SearchResultsView extends GetView<SearchXController> {
  const SearchResultsView({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width < 700 ? 1 : (width < 1100 ? 2 : 3);
        final horizontal = width < 700 ? 12.0 : 20.0;

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: Obx(() {
              final useMerged = controller.enableSmartMerge.value;
              final resultCount = useMerged
                  ? controller.mergedSearchResult.length
                  : controller.searchResult.length;
              final state = controller.searchResultState.value;
              final hasResults = resultCount > 0;

              if (state == SearchResultState.loading && !hasResults) {
                return _SearchLoadingGrid(
                  columns: columns,
                  horizontalPadding: horizontal,
                );
              }
              if (!hasResults && state == SearchResultState.noSources) {
                return _SearchStatePanel(
                  icon: Icons.tune_rounded,
                  title: '没有启用的播放源',
                  message: '请先在设置中启用至少一个影视资源源',
                  primaryLabel: '检查播放源',
                  onPrimary: () => Get.toNamed(Routes.SETTING),
                );
              }
              if (!hasResults && state == SearchResultState.error) {
                return _SearchStatePanel(
                  icon: Icons.cloud_off_rounded,
                  title: '搜索暂时失败',
                  message: controller.searchErrorMessage.value,
                  primaryLabel: '重新搜索',
                  onPrimary: () => controller.requestResult(
                    controller.textEditingController.text,
                  ),
                );
              }
              if (!hasResults) {
                return _SearchEmptyPanel(controller: controller);
              }

              final itemCount = resultCount;
              return CustomScrollView(
                controller: controller.scrollController,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: <Widget>[
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(horizontal, 10, horizontal, 8),
                    sliver: SliverToBoxAdapter(
                      child: _ResultSummary(
                        count: resultCount,
                        isLoading: state == SearchResultState.loading,
                      ),
                    ),
                  ),
                  if (controller.failedSources.isNotEmpty)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        horizontal,
                        0,
                        horizontal,
                        8,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: _PartialFailureBanner(
                          failedCount: controller.failedSources.length,
                          isRetrying: state == SearchResultState.loading,
                          onRetry: controller.retryFailedSources,
                        ),
                      ),
                    ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(horizontal, 0, horizontal, 24),
                    sliver: SliverGrid.builder(
                      itemCount: itemCount,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisExtent: 164,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                      ),
                      itemBuilder: (context, index) {
                        if (useMerged) {
                          final movie = controller.mergedSearchResult[index];
                          final primary =
                              movie.primarySource ??
                              (movie.sources.isEmpty
                                  ? null
                                  : movie.sources.first);
                          if (primary == null) {
                            return const SizedBox.shrink();
                          }
                          return SearchMovieCard.merged(
                            key: ValueKey<String>(
                              controller.mergeKeyForMovie(primary),
                            ),
                            movie: movie,
                            onTap: () {
                              controller.onJumpVideoDetail(
                                primary,
                                mergedMovie: movie,
                              );
                            },
                          );
                        }
                        final movie = controller.searchResult[index];
                        return SearchMovieCard.raw(
                          key: ValueKey<String>(
                            '${movie.sourceUrl}_${movie.vodId}_${movie.vodName}',
                          ),
                          movie: movie,
                          onTap: () => controller.onJumpVideoDetail(movie),
                        );
                      },
                    ),
                  ),
                ],
              );
            }),
          ),
        );
      },
    );
  }
}

class _ResultSummary extends StatelessWidget {
  const _ResultSummary({required this.count, required this.isLoading});

  final int count;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            '找到 $count 部相关内容',
            style: AppTextStyle.bodyLarge.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (isLoading) ...<Widget>[
          SizedBox(
            width: 15,
            height: 15,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 7),
          Text(
            '继续搜索更多源',
            style: AppTextStyle.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}

class _PartialFailureBanner extends StatelessWidget {
  const _PartialFailureBanner({
    required this.failedCount,
    required this.isRetrying,
    required this.onRetry,
  });

  final int failedCount;
  final bool isRetrying;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.info_outline_rounded, size: 18, color: AppColors.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$failedCount 个播放源暂不可用，已有结果不受影响',
              style: AppTextStyle.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          TextButton(
            onPressed: isRetrying ? null : onRetry,
            child: Text(isRetrying ? '重试中' : '重试失败源'),
          ),
        ],
      ),
    );
  }
}

class _SearchLoadingGrid extends StatelessWidget {
  const _SearchLoadingGrid({
    required this.columns,
    required this.horizontalPadding,
  });

  final int columns;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      physics: const NeverScrollableScrollPhysics(),
      slivers: <Widget>[
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            14,
            horizontalPadding,
            12,
          ),
          sliver: SliverToBoxAdapter(
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.3,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '正在搜索播放源…',
                  style: AppTextStyle.bodyMedium.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          sliver: SliverGrid.builder(
            itemCount: columns * 3,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisExtent: 164,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemBuilder: (_, __) => const _SearchSkeletonCard(),
          ),
        ),
      ],
    );
  }
}

class _SearchSkeletonCard extends StatelessWidget {
  const _SearchSkeletonCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 96,
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _SkeletonLine(widthFactor: 0.82),
                const SizedBox(height: 9),
                _SkeletonLine(widthFactor: 0.52),
                const Spacer(),
                _SkeletonLine(widthFactor: 0.68),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SkeletonLine extends StatelessWidget {
  const _SkeletonLine({required this.widthFactor});

  final double widthFactor;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      widthFactor: widthFactor,
      child: Container(
        height: 13,
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(6),
        ),
      ),
    );
  }
}

class _SearchEmptyPanel extends StatelessWidget {
  const _SearchEmptyPanel({required this.controller});

  final SearchXController controller;

  @override
  Widget build(BuildContext context) {
    final keyword = controller.textEditingController.text.trim();
    final withoutYear = keyword
        .replaceAll(RegExp(r'(19|20)\d{2}'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final canRemoveYear = withoutYear.isNotEmpty && withoutYear != keyword;

    return _SearchStatePanel(
      icon: Icons.search_off_rounded,
      title: '没有找到相关内容',
      message: '全部已启用播放源都已搜索完成，可以换个关键词再试',
      primaryLabel: '重新搜索',
      onPrimary: () => controller.requestResult(keyword),
      secondaryLabel: canRemoveYear ? '去掉年份搜索' : '检查播放源',
      onSecondary: canRemoveYear
          ? () => controller.requestResult(withoutYear)
          : () => Get.toNamed(Routes.SETTING),
    );
  }
}

class _SearchStatePanel extends StatelessWidget {
  const _SearchStatePanel({
    required this.icon,
    required this.title,
    required this.message,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  final IconData icon;
  final String title;
  final String message;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Container(
            padding: const EdgeInsets.all(26),
            decoration: BoxDecoration(
              color: AppColors.cardBackground,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.09),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 36, color: AppColors.primary),
                ),
                const SizedBox(height: 18),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: AppTextStyle.headlineSmall.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: AppTextStyle.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 10,
                  runSpacing: 8,
                  children: <Widget>[
                    FilledButton.icon(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        onPrimary();
                      },
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text(primaryLabel),
                    ),
                    if (secondaryLabel != null && onSecondary != null)
                      OutlinedButton(
                        onPressed: onSecondary,
                        child: Text(secondaryLabel!),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
