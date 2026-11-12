import 'package:flutter/material.dart';

import '../../../design/tokens/zh_colors.dart';
import '../../../design/tokens/zh_metrics.dart';
import '../../../design/tokens/zh_typography.dart';

class ProfileLibraryBento extends StatelessWidget {
  const ProfileLibraryBento({
    super.key,
    required this.continueCount,
    required this.favoriteCount,
    required this.downloadCount,
    required this.activeDownloadCount,
    required this.isLoading,
    required this.onContinueTap,
    required this.onFavoriteTap,
    required this.onDownloadTap,
  });

  final int continueCount;
  final int favoriteCount;
  final int downloadCount;
  final int activeDownloadCount;
  final bool isLoading;
  final VoidCallback onContinueTap;
  final VoidCallback onFavoriteTap;
  final VoidCallback onDownloadTap;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(
          title: '我的片库',
          trailing: isLoading
              ? SizedBox.square(
                  dimension: ZhSpace.lg,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: c.amber,
                    semanticsLabel: '正在更新片库',
                  ),
                )
              : null,
        ),
        const SizedBox(height: ZhSpace.md),
        LayoutBuilder(
          builder: (context, constraints) {
            final fontSize = ZhTypography.body(c).fontSize!;
            final scale =
                MediaQuery.textScalerOf(context).scale(fontSize) / fontSize;
            final stacked = constraints.maxWidth / scale < ZhSize.button * 6;
            final tiles = [
              _LibraryTile(
                icon: Icons.play_circle_fill_rounded,
                title: '继续看',
                value: '$continueCount',
                subtitle: continueCount > 0 ? '等待续播' : '暂无待续内容',
                color: c.blue,
                onTap: onContinueTap,
              ),
              _LibraryTile(
                icon: Icons.favorite_rounded,
                title: '想看',
                value: '$favoriteCount',
                subtitle: favoriteCount > 0 ? '收藏影片' : '先收藏片单',
                color: c.coral,
                onTap: onFavoriteTap,
              ),
              _LibraryTile(
                icon: Icons.downloading_rounded,
                title: '离线',
                value: '$downloadCount',
                subtitle: activeDownloadCount > 0
                    ? '$activeDownloadCount 个进行中'
                    : '缓存任务',
                color: c.teal,
                onTap: onDownloadTap,
              ),
            ];
            return Wrap(
              spacing: ZhSpace.sm,
              runSpacing: ZhSpace.sm,
              children: [
                for (final tile in tiles)
                  SizedBox(
                    width: stacked
                        ? constraints.maxWidth
                        : (constraints.maxWidth - ZhSpace.sm * 2) / 3,
                    child: tile,
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class ProfileServiceItem {
  const ProfileServiceItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;
}

class ProfileServiceSections extends StatelessWidget {
  const ProfileServiceSections({
    super.key,
    required this.primaryTitle,
    required this.primaryItems,
    this.secondaryTitle = '支持与关于',
    this.secondaryItems = const [],
  });

  final String primaryTitle;
  final List<ProfileServiceItem> primaryItems;
  final String secondaryTitle;
  final List<ProfileServiceItem> secondaryItems;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(title: primaryTitle),
        const SizedBox(height: ZhSpace.md),
        LayoutBuilder(
          builder: (context, constraints) {
            final fontSize = ZhTypography.body(c).fontSize!;
            final scale =
                MediaQuery.textScalerOf(context).scale(fontSize) / fontSize;
            final columns = constraints.maxWidth / scale < ZhSize.button * 6
                ? 1
                : 2;
            final width =
                (constraints.maxWidth - ZhSpace.md * (columns - 1)) / columns;
            return Wrap(
              spacing: ZhSpace.md,
              runSpacing: ZhSpace.md,
              children: [
                for (final item in primaryItems)
                  SizedBox(
                    width: width,
                    child: _ServiceTile(item: item),
                  ),
              ],
            );
          },
        ),
        if (secondaryItems.isNotEmpty) ...[
          const SizedBox(height: ZhSpace.xl),
          _SectionTitle(title: secondaryTitle),
          const SizedBox(height: ZhSpace.md),
          for (final item in secondaryItems)
            Padding(
              padding: const EdgeInsets.only(bottom: ZhSpace.sm),
              child: _ServiceTile(item: item, compact: true),
            ),
        ],
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return Row(
      children: [
        Expanded(child: Text(title, style: ZhTypography.headline(c))),
        if (trailing != null) ...[const SizedBox(width: ZhSpace.sm), trailing!],
      ],
    );
  }
}

class _LibraryTile extends StatelessWidget {
  const _LibraryTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String value;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return _InteractiveSurface(
      semanticLabel: '$title，$value，$subtitle',
      accent: color,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(ZhSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: ZhSpace.xl),
            const SizedBox(height: ZhSpace.md),
            SizedBox(
              height:
                  MediaQuery.textScalerOf(
                    context,
                  ).scale(ZhTypography.display(c).fontSize!) *
                  ZhTypography.display(c).height!,
              width: double.infinity,
              child: FittedBox(
                alignment: Alignment.centerLeft,
                fit: BoxFit.scaleDown,
                child: Text(value, style: ZhTypography.display(c)),
              ),
            ),
            const SizedBox(height: ZhSpace.xs),
            Text(title, style: ZhTypography.body(c)),
            const SizedBox(height: ZhSpace.xs),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ZhTypography.caption(c),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({required this.item, this.compact = false});

  final ProfileServiceItem item;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    final icon = Container(
      width: ZhSize.minTap,
      height: ZhSize.minTap,
      decoration: BoxDecoration(
        color: item.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(ZhRadius.card),
      ),
      child: Icon(item.icon, color: item.color, size: ZhSpace.xl),
    );
    final copy = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(item.title, style: ZhTypography.body(c)),
        const SizedBox(height: ZhSpace.xs),
        Text(item.subtitle, style: ZhTypography.caption(c)),
      ],
    );
    return _InteractiveSurface(
      semanticLabel: '${item.title}，${item.subtitle}',
      accent: item.color,
      subtle: compact,
      onTap: item.onTap,
      child: Padding(
        padding: const EdgeInsets.all(ZhSpace.lg),
        child: compact
            ? Row(
                children: [
                  icon,
                  const SizedBox(width: ZhSpace.md),
                  Expanded(child: copy),
                  const SizedBox(width: ZhSpace.sm),
                  Icon(Icons.chevron_right_rounded, color: c.textTertiary),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      icon,
                      Icon(
                        Icons.north_east_rounded,
                        color: item.color,
                        size: ZhSpace.lg,
                      ),
                    ],
                  ),
                  const SizedBox(height: ZhSpace.md),
                  copy,
                ],
              ),
      ),
    );
  }
}

class _InteractiveSurface extends StatelessWidget {
  const _InteractiveSurface({
    required this.semanticLabel,
    required this.onTap,
    required this.accent,
    required this.child,
    this.subtle = false,
  });

  final String semanticLabel;
  final VoidCallback onTap;
  final Color accent;
  final Widget child;
  final bool subtle;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(ZhRadius.sheet),
      side: BorderSide(color: accent.withValues(alpha: subtle ? 0.12 : 0.2)),
    );
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        color: c.surface,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                accent.withValues(alpha: subtle ? 0.025 : 0.09),
                accent.withValues(alpha: 0),
              ],
            ),
          ),
          child: InkWell(
            onTap: onTap,
            customBorder: shape,
            hoverColor: accent.withValues(alpha: 0.06),
            focusColor: accent.withValues(alpha: 0.12),
            child: child,
          ),
        ),
      ),
    );
  }
}
