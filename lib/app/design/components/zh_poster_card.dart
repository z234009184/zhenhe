import 'package:flutter/material.dart';

import '../tokens/zh_colors.dart';
import '../tokens/zh_metrics.dart';
import '../tokens/zh_typography.dart';

import '../../common/cached_network_image_widget.dart';

enum ZhPosterAspect { portrait, landscape }

/// 支持观看进度的影视海报。
class ZhPosterCard extends StatelessWidget {
  const ZhPosterCard({
    super.key,
    required this.title,
    this.subtitle,
    this.imageUrl,
    this.progress,
    this.badge,
    this.aspect = ZhPosterAspect.portrait,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final String? imageUrl;
  final double? progress;
  final String? badge;
  final ZhPosterAspect aspect;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(ZhRadius.poster),
    );
    final placeholder = ColoredBox(
      color: c.elevated,
      child: Center(
        child: Icon(
          Icons.movie_outlined,
          size: ZhSpace.xxl,
          color: c.textTertiary,
        ),
      ),
    );
    final image = imageUrl;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: [title, ?subtitle, ?badge].join('，'),
      onTap: onTap,
      child: Material(
        color: c.surface,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        animationDuration: ZhMotion.fast,
        child: Stack(
          children: [
            ExcludeSemantics(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AspectRatio(
                    aspectRatio: aspect == ZhPosterAspect.portrait
                        ? 2 / 3
                        : 16 / 9,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(ZhRadius.poster),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (image == null || image.trim().isEmpty)
                            placeholder
                          else
                            CachedNetworkImageWidget(
                              image,
                              borderRadius: ZhRadius.poster,
                              customPlaceholder: placeholder,
                              customErrorWidget: placeholder,
                            ),
                          if (badge != null)
                            Align(
                              alignment: Alignment.topCenter,
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(ZhSpace.xs),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [c.scrim, Colors.transparent],
                                  ),
                                ),
                                child: Align(
                                  alignment: Alignment.topRight,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: ZhSpace.xs,
                                    ),
                                    decoration: BoxDecoration(
                                      color: c.surface,
                                      borderRadius: BorderRadius.circular(
                                        ZhRadius.poster,
                                      ),
                                    ),
                                    child: Text(
                                      badge!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: ZhTypography.caption(c),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (progress != null)
                            Align(
                              alignment: Alignment.bottomCenter,
                              child: SizedBox(
                                height: ZhSpace.xs,
                                width: double.infinity,
                                child: ColoredBox(
                                  color: c.elevated,
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: FractionallySizedBox(
                                      widthFactor: progress!.clamp(0, 1),
                                      child: ColoredBox(
                                        color: c.brand,
                                        child: const SizedBox.expand(),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(ZhSpace.sm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: ZhTypography.body(c),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: ZhSpace.xs),
                          Text(
                            subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ZhTypography.caption(c),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // 独立的透明墨水层保证图片不会遮住按压和键盘焦点反馈。
            Positioned.fill(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onTap,
                  customBorder: shape,
                  excludeFromSemantics: true,
                  focusColor: c.divider,
                  hoverColor: c.divider,
                  highlightColor: c.divider,
                  splashColor: c.divider,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
