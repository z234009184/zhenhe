import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../common/cached_network_image_widget.dart';
import '../../../../data/merged_movie_entity.dart';
import '../../../../data/movie_detail_entity.dart';
import '../../../../design/colors/color_font.dart';

class SearchMovieCard extends StatelessWidget {
  const SearchMovieCard.merged({
    super.key,
    required MergedMovieEntity movie,
    required this.onTap,
  }) : mergedMovie = movie,
       rawMovie = null;

  const SearchMovieCard.raw({
    super.key,
    required MovieDetailEntity movie,
    required this.onTap,
  }) : rawMovie = movie,
       mergedMovie = null;

  final MergedMovieEntity? mergedMovie;
  final MovieDetailEntity? rawMovie;
  final VoidCallback onTap;

  MovieDetailEntity? get _primary => mergedMovie?.primarySource ?? rawMovie;

  @override
  Widget build(BuildContext context) {
    final primary = _primary;
    if (primary == null) return const SizedBox.shrink();

    final title = mergedMovie?.vodName ?? primary.vodName ?? '未命名影片';
    final poster = mergedMovie?.vodPic ?? primary.vodPic ?? '';
    final tags =
        mergedMovie?.getMetaTags(maxCount: 3) ??
        _rawTags(primary).take(3).toList();
    final sourceCount = mergedMovie?.totalSources ?? 1;
    final remarks = (mergedMovie?.vodRemarks ?? primary.vodRemarks ?? '')
        .trim();

    return Semantics(
      button: true,
      label: '$title，$sourceCount 个播放源',
      child: Material(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.divider),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: AppColors.textPrimary.withValues(alpha: 0.045),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                CachedNetworkImageWidget(
                  poster,
                  width: 96,
                  height: 142,
                  borderRadius: 12,
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle.bodyLarge.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                        ),
                      ),
                      if (remarks.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 5),
                        Text(
                          remarks,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.bodySmall.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 9),
                      if (tags.isNotEmpty)
                        Wrap(
                          spacing: 5,
                          runSpacing: 5,
                          children: tags
                              .map((tag) => _MetaTag(text: tag))
                              .toList(),
                        ),
                      const Spacer(),
                      Row(
                        children: <Widget>[
                          Icon(
                            Icons.play_circle_outline_rounded,
                            size: 17,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              sourceCount > 1
                                  ? '$sourceCount 个播放源'
                                  : primary.sourceName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyle.bodySmall.copyWith(
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.textTertiary,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<String> _rawTags(MovieDetailEntity movie) {
    final tags = <String>[];
    for (final value in <String?>[
      movie.vodYear,
      movie.vodArea,
      movie.vodClass,
      movie.vodLang,
    ]) {
      final text = value?.trim();
      if (text != null && text.isNotEmpty && !tags.contains(text)) {
        tags.add(text);
      }
    }
    return tags;
  }
}

class _MetaTag extends StatelessWidget {
  const _MetaTag({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyle.labelSmall.copyWith(
          color: AppColors.textSecondary,
          fontSize: 10.5,
        ),
      ),
    );
  }
}
