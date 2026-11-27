import 'package:flutter/material.dart';
import '../../../data/shortplay/shortplay_models.dart';
import '../../../design/colors/app_colors.dart';
import '../../../design/tokens/zh_colors.dart';
import '../../../design/tokens/zh_metrics.dart';
import '../../../design/tokens/zh_typography.dart';

/// 清晰内容底面；玻璃效果留给导航，海报和剧情保持自然对比。
class ShortplaySeriesTile extends StatelessWidget {
  const ShortplaySeriesTile({
    super.key,
    required this.series,
    required this.onTap,
    this.rank,
    this.footer,
    this.trailing,
  });
  final ShortplaySeries series;
  final VoidCallback onTap;
  final int? rank;
  final Widget? footer, trailing;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '播放${series.title}',
    child: Material(
      color: ZhColors.of(context).surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ZhRadius.sheet),
        side: BorderSide(color: ZhColors.of(context).divider),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('shortplay-series-${series.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(ZhSpace.md),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final c = ZhColors.of(context);
              final width = constraints.maxWidth < ZhSize.featureArt * 4
                  ? ZhSize.featureArt
                  : ZhSize.featureArt + ZhSpace.lg;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(ZhRadius.card),
                    child: SizedBox(
                      width: width,
                      height: width * 1.4,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          series.cover == null
                              ? _placeholder()
                              : Image.network(
                                  series.cover.toString(),
                                  fit: BoxFit.cover,
                                  cacheWidth: (width * 3).round(),
                                  errorBuilder: (_, _, _) => _placeholder(),
                                  loadingBuilder: (_, child, progress) =>
                                      progress == null ? child : _placeholder(),
                                ),
                          if (rank != null)
                            Positioned(
                              left: 0,
                              top: 0,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: ZhSpace.sm,
                                  vertical: ZhSpace.xs,
                                ),
                                decoration: BoxDecoration(
                                  color: c.surface,
                                  borderRadius: const BorderRadius.only(
                                    bottomRight: Radius.circular(
                                      ZhRadius.poster,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  '$rank',
                                  style: ZhTypography.caption(c).copyWith(
                                    color: rank! <= 3
                                        ? c.coral
                                        : c.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: ZhSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          series.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: ZhTypography.headline(c),
                        ),
                        if ((series.episodeCount ?? 0) > 0)
                          Padding(
                            padding: const EdgeInsets.only(top: ZhSpace.sm),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: ZhSpace.sm,
                                vertical: ZhSpace.xs,
                              ),
                              decoration: BoxDecoration(
                                color: c.coral.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(
                                  ZhRadius.poster,
                                ),
                              ),
                              child: Text(
                                '${series.episodeCount}集',
                                style: ZhTypography.caption(
                                  c,
                                ).copyWith(color: c.coral),
                              ),
                            ),
                          ),
                        if (series.tags.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: ZhSpace.sm),
                            child: Text(
                              series.tags.take(3).join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ZhTypography.caption(
                                c,
                              ).copyWith(color: c.coral),
                            ),
                          ),
                        if (footer == null && series.intro.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: ZhSpace.sm),
                            child: Text(
                              series.intro,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: ZhTypography.caption(c),
                            ),
                          ),
                        if (footer != null) footer!,
                        if (footer == null && series.heat.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: ZhSpace.sm),
                            child: Text(
                              series.heat,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ZhTypography.caption(
                                c,
                              ).copyWith(color: c.coral),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (trailing != null) trailing!,
                ],
              );
            },
          ),
        ),
      ),
    ),
  );

  Widget _placeholder() => DecoratedBox(
    decoration: BoxDecoration(color: AppColors.surface),
    child: Icon(Icons.movie_outlined, color: AppColors.textTertiary, size: 26),
  );
}
