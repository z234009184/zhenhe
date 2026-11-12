import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../data/shortplay/shortplay_models.dart';
import '../../../design/colors/app_colors.dart';
import '../../../design/tokens/zh_colors.dart';
import '../../../design/tokens/zh_metrics.dart';
import '../../../design/tokens/zh_typography.dart';
import 'shortplay_series_tile.dart';

/// 同一个滚动所有者承载列表和网格，窗口缩放不会丢失目录/分页状态。
class ShortplaySeriesCollection extends StatelessWidget {
  const ShortplaySeriesCollection({
    super.key,
    required this.controller,
    required this.items,
    required this.onOpen,
    required this.footer,
    this.ranked = false,
    this.scrollKey,
  });
  final ScrollController controller;
  final List<ShortplaySeries> items;
  final ValueChanged<ShortplaySeries> onOpen;
  final Widget footer;
  final bool ranked;
  final Key? scrollKey;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final width = math.min(1440.0, bounds.maxWidth);
      final grid = width >= 720;
      final padding = math.max(16.0, (bounds.maxWidth - width) / 2 + 16);
      return Scrollbar(
        controller: controller,
        child: CustomScrollView(
          key: scrollKey,
          controller: controller,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(padding, 8, padding, 8),
              sliver: grid
                  ? SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: ((width - 32) / 200).floor().clamp(
                          2,
                          7,
                        ),
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        mainAxisExtent:
                            ((width - 32) /
                                        ((width - 32) / 200).floor().clamp(
                                          2,
                                          7,
                                        ) -
                                    16) *
                                1.4 +
                            MediaQuery.textScalerOf(context).scale(64),
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, i) => _Poster(
                          series: items[i],
                          rank: ranked ? i + 1 : null,
                          onTap: () => onOpen(items[i]),
                        ),
                        childCount: items.length,
                      ),
                    )
                  : SliverList.separated(
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, i) => ShortplaySeriesTile(
                        series: items[i],
                        rank: ranked ? i + 1 : null,
                        onTap: () => onOpen(items[i]),
                      ),
                    ),
            ),
            SliverToBoxAdapter(child: footer),
            const SliverToBoxAdapter(child: SizedBox(height: 32)),
          ],
        ),
      );
    },
  );
}

class _Poster extends StatelessWidget {
  const _Poster({required this.series, required this.onTap, this.rank});
  final ShortplaySeries series;
  final VoidCallback onTap;
  final int? rank;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '播放${series.title}',
    child: Material(
      color: AppColors.cardBackground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ZhRadius.sheet),
        side: BorderSide(color: ZhColors.of(context).divider),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('shortplay-series-${series.id}'),
        onTap: onTap,
        mouseCursor: SystemMouseCursors.click,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: AppColors.surface,
                    child: Icon(
                      Icons.movie_outlined,
                      color: AppColors.textTertiary,
                      size: 40,
                    ),
                  ),
                  if (series.cover != null)
                    Image.network(
                      series.cover.toString(),
                      fit: BoxFit.cover,
                      cacheWidth: 480,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  if (rank != null)
                    Positioned(
                      top: ZhSpace.sm,
                      left: ZhSpace.sm,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: ZhSpace.sm,
                          vertical: ZhSpace.xs,
                        ),
                        decoration: BoxDecoration(
                          color: ZhColors.of(context).surface,
                          borderRadius: BorderRadius.circular(ZhRadius.poster),
                        ),
                        child: Text(
                          '$rank',
                          style: ZhTypography.caption(ZhColors.of(context))
                              .copyWith(
                                color: rank! <= 3
                                    ? ZhColors.of(context).coral
                                    : ZhColors.of(context).textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
              child: Text(
                series.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: Text(
                '${series.episodeCount ?? 0}集${series.tags.isEmpty ? '' : ' · ${series.tags.first}'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ZhTypography.caption(
                  ZhColors.of(context),
                ).copyWith(color: ZhColors.of(context).coral),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
