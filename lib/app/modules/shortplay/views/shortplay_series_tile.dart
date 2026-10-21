import 'package:flutter/material.dart';
import '../../../data/shortplay/shortplay_models.dart';
import '../../../design/colors/app_colors.dart';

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
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('shortplay-series-${series.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth < 340 ? 84.0 : 96.0;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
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
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: rank! <= 3
                                      ? AppColors.primary
                                      : Colors.black54,
                                  borderRadius: const BorderRadius.only(
                                    bottomRight: Radius.circular(10),
                                  ),
                                ),
                                child: Text(
                                  '$rank',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          series.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16,
                            height: 1.3,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if ((series.episodeCount ?? 0) > 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 7),
                            child: Text(
                              '${series.episodeCount}集',
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        if (series.tags.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              series.tags.take(3).join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.primary,
                                fontSize: 11,
                                height: 1.3,
                              ),
                            ),
                          ),
                        if (footer == null && series.intro.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              series.intro,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.textTertiary,
                                fontSize: 12,
                                height: 1.5,
                              ),
                            ),
                          ),
                        if (footer != null) footer!,
                        if (footer == null && series.heat.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              series.heat,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 11,
                              ),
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
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppColors.surface,
          AppColors.textPrimary.withValues(alpha: .06),
        ],
      ),
    ),
    child: Icon(Icons.movie_outlined, color: AppColors.textTertiary, size: 26),
  );
}
