import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../../common/cached_network_image_widget.dart';
import '../../../../data/movie_info_entity.dart';
import '../../../../data/movie_suggest_entity.dart';
import '../../../../design/colors/color_font.dart';
import '../../controllers/search_controller.dart';

class SearchDiscoveryView extends GetView<SearchXController> {
  const SearchDiscoveryView({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontal = constraints.maxWidth < 700 ? 16.0 : 24.0;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: Obx(() {
              if (controller.maybeSearchSuggest.isNotEmpty) {
                return _SuggestionList(
                  suggestions: controller.maybeSearchSuggest,
                  horizontalPadding: horizontal,
                  onSelected: controller.requestResult,
                );
              }

              return CustomScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: <Widget>[
                  if (controller.searchHistory.isNotEmpty) ...<Widget>[
                    SliverToBoxAdapter(
                      child: _SectionTitle(
                        title: '最近搜索',
                        trailing: TextButton(
                          onPressed: controller.onTapRemoveAllHistory,
                          child: const Text('清空'),
                        ),
                        padding: EdgeInsets.fromLTRB(
                          horizontal,
                          18,
                          horizontal,
                          10,
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: horizontal),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: List<Widget>.generate(
                            controller.searchHistory.length,
                            (index) => _HistoryChip(
                              text: controller.searchHistory[index],
                              onTap: () => controller.onTapHistory(index),
                              onRemove: () =>
                                  controller.onTapRemoveHistory(index),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  SliverToBoxAdapter(
                    child: _SectionTitle(
                      title: '热门推荐',
                      subtitle: '发现大家正在看的内容',
                      padding: EdgeInsets.fromLTRB(
                        horizontal,
                        controller.searchHistory.isEmpty ? 18 : 28,
                        horizontal,
                        10,
                      ),
                    ),
                  ),
                  if (controller.isHotSuggestLoading.value &&
                      controller.hotSuggest.isEmpty)
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: horizontal),
                      sliver: const SliverToBoxAdapter(
                        child: _HotLoadingCard(),
                      ),
                    )
                  else if (controller.hotSuggestError.value.isNotEmpty &&
                      controller.hotSuggest.isEmpty)
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: horizontal),
                      sliver: SliverToBoxAdapter(
                        child: _HotErrorCard(
                          message: controller.hotSuggestError.value,
                          onRetry: controller.requestHotSuggest,
                        ),
                      ),
                    )
                  else if (controller.hotSuggest.isEmpty)
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: horizontal),
                      sliver: const SliverToBoxAdapter(child: _HotEmptyCard()),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        horizontal,
                        0,
                        horizontal,
                        24,
                      ),
                      sliver: SliverGrid.builder(
                        itemCount: controller.hotSuggest.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: constraints.maxWidth < 760 ? 1 : 2,
                          mainAxisExtent: 92,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 10,
                        ),
                        itemBuilder: (context, index) => _HotMovieTile(
                          rank: index + 1,
                          movie: controller.hotSuggest[index],
                          onTap: () => controller.requestResult(
                            controller.hotSuggest[index].title,
                          ),
                        ),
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

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    required this.padding,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: AppTextStyle.headlineSmall.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: AppTextStyle.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _HistoryChip extends StatelessWidget {
  const _HistoryChip({
    required this.text,
    required this.onTap,
    required this.onRemove,
  });

  final String text;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '搜索历史 $text',
      child: Material(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.only(left: 12),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.divider),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.history_rounded,
                  size: 17,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 7),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 180),
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.bodyMedium.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '删除历史 $text',
                  visualDensity: VisualDensity.compact,
                  onPressed: onRemove,
                  icon: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HotMovieTile extends StatelessWidget {
  const _HotMovieTile({
    required this.rank,
    required this.movie,
    required this.onTap,
  });

  final int rank;
  final MovieInfoEntity movie;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isTopThree = rank <= 3;
    return Semantics(
      button: true,
      label: '热门第 $rank 名 ${movie.title}',
      child: Material(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isTopThree
                    ? AppColors.primary.withValues(alpha: 0.28)
                    : AppColors.divider,
              ),
            ),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 36,
                  child: Text(
                    rank.toString().padLeft(2, '0'),
                    style: AppTextStyle.dinHeadlineMedium.copyWith(
                      color: isTopThree
                          ? AppColors.primary
                          : AppColors.textTertiary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                CachedNetworkImageWidget(
                  movie.cover,
                  width: 48,
                  height: 70,
                  borderRadius: 9,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        movie.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle.bodyMedium.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if ((movie.episodesInfo ?? '').trim().isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Text(
                          movie.episodesInfo!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(
                  Icons.north_west_rounded,
                  size: 17,
                  color: AppColors.textTertiary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SuggestionList extends StatelessWidget {
  const _SuggestionList({
    required this.suggestions,
    required this.horizontalPadding,
    required this.onSelected,
  });

  final List<MovieSuggestEntity> suggestions;
  final double horizontalPadding;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        16,
        horizontalPadding,
        24,
      ),
      itemCount: suggestions.length + 1,
      separatorBuilder: (_, __) =>
          Divider(height: 1, indent: 54, color: AppColors.divider),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '搜索建议',
              style: AppTextStyle.headlineSmall.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
          );
        }

        final suggestion = suggestions[index - 1];
        return Semantics(
          button: true,
          label: '搜索 ${suggestion.title}',
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: suggestion.img.isEmpty
                ? Icon(Icons.movie_outlined, color: AppColors.textSecondary)
                : CachedNetworkImageWidget(
                    suggestion.img,
                    width: 38,
                    height: 52,
                    borderRadius: 7,
                  ),
            title: Text(
              suggestion.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.bodyMedium.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle:
                <String>[
                  suggestion.year,
                  suggestion.type,
                  suggestion.subTitle,
                ].where((value) => value.trim().isNotEmpty).join(' · ').isEmpty
                ? null
                : Text(
                    <String>[
                      suggestion.year,
                      suggestion.type,
                      suggestion.subTitle,
                    ].where((value) => value.trim().isNotEmpty).join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
            trailing: Icon(
              Icons.arrow_outward_rounded,
              size: 18,
              color: AppColors.textTertiary,
            ),
            onTap: () => onSelected(suggestion.title),
          ),
        );
      },
    );
  }
}

class _HotLoadingCard extends StatelessWidget {
  const _HotLoadingCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 112,
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Center(
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          color: AppColors.primary,
        ),
      ),
    );
  }
}

class _HotErrorCard extends StatelessWidget {
  const _HotErrorCard({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return _DiscoveryMessageCard(
      icon: Icons.cloud_off_rounded,
      message: message,
      actionLabel: '重新加载',
      onPressed: onRetry,
    );
  }
}

class _HotEmptyCard extends StatelessWidget {
  const _HotEmptyCard();

  @override
  Widget build(BuildContext context) {
    return const _DiscoveryMessageCard(
      icon: Icons.explore_outlined,
      message: '暂时没有热门推荐，可以直接搜索想看的内容',
    );
  }
}

class _DiscoveryMessageCard extends StatelessWidget {
  const _DiscoveryMessageCard({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onPressed,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final Future<void> Function()? onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, color: AppColors.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: AppTextStyle.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          if (actionLabel != null && onPressed != null)
            TextButton(onPressed: onPressed, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}
