import 'package:flutter/material.dart';

import '../../../design/colors/app_colors.dart';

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
    return _EntryReveal(
      delay: const Duration(milliseconds: 80),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(
            title: '我的片库',
            trailing: isLoading
                ? SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      color: AppColors.textSecondary,
                    ),
                  )
                : null,
          ),
          const SizedBox(height: 11),
          SizedBox(
            height: 154,
            child: Row(
              children: [
                Expanded(
                  flex: 11,
                  child: _PrimaryLibraryTile(
                    icon: Icons.play_circle_fill_rounded,
                    title: '继续看',
                    value: '$continueCount',
                    subtitle: continueCount > 0 ? '还有内容等待续播' : '暂无待续内容',
                    color: AppColors.primary,
                    onTap: onContinueTap,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 10,
                  child: Column(
                    children: [
                      Expanded(
                        child: _CompactLibraryTile(
                          icon: Icons.favorite_rounded,
                          title: '想看',
                          value: '$favoriteCount',
                          subtitle: favoriteCount > 0 ? '收藏影片' : '先收藏片单',
                          color: AppColors.error,
                          onTap: onFavoriteTap,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: _CompactLibraryTile(
                          icon: Icons.downloading_rounded,
                          title: '离线',
                          value: '$downloadCount',
                          subtitle: activeDownloadCount > 0
                              ? '$activeDownloadCount 个进行中'
                              : '缓存任务',
                          color: AppColors.success,
                          onTap: onDownloadTap,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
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
    return _EntryReveal(
      delay: const Duration(milliseconds: 140),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(title: primaryTitle),
          const SizedBox(height: 11),
          LayoutBuilder(
            builder: (context, constraints) {
              return GridView.builder(
                shrinkWrap: true,
                primary: false,
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: primaryItems.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  mainAxisExtent: constraints.maxWidth < 360 ? 90 : 96,
                ),
                itemBuilder: (context, index) {
                  return _ServiceGridTile(item: primaryItems[index]);
                },
              );
            },
          ),
          if (secondaryItems.isNotEmpty) ...[
            const SizedBox(height: 22),
            _SectionTitle(title: secondaryTitle),
            const SizedBox(height: 11),
            _SecondaryServiceGroup(items: secondaryItems),
          ],
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
          ),
        ),
        const Spacer(),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _PrimaryLibraryTile extends StatelessWidget {
  const _PrimaryLibraryTile({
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
    return _InteractiveSurface(
      semanticLabel: '$title，$value，$subtitle',
      onTap: onTap,
      borderRadius: 20,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: 0.24),
            color.withValues(alpha: 0.08),
            AppColors.cardBackground.withValues(alpha: 0.72),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 37,
              height: 37,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 21),
            ),
            const Spacer(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                SizedBox(
                  width: 58,
                  height: 25,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.bottomRight,
                    child: Text(
                      value,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 28,
                        height: 0.9,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactLibraryTile extends StatelessWidget {
  const _CompactLibraryTile({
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
    return _InteractiveSurface(
      semanticLabel: '$title，$value，$subtitle',
      onTap: onTap,
      borderRadius: 17,
      decoration: BoxDecoration(
        color: AppColors.cardBackground.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: color, size: 19),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 34,
                        height: 18,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            value,
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 18,
                              height: 1,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServiceGridTile extends StatelessWidget {
  const _ServiceGridTile({required this.item});

  final ProfileServiceItem item;

  @override
  Widget build(BuildContext context) {
    return _InteractiveSurface(
      semanticLabel: '${item.title}，${item.subtitle}',
      onTap: item.onTap,
      borderRadius: 18,
      decoration: BoxDecoration(
        color: AppColors.cardBackground.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: item.color.withValues(alpha: 0.14)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 39,
              height: 39,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    item.color.withValues(alpha: 0.22),
                    item.color.withValues(alpha: 0.08),
                  ],
                ),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(item.icon, color: item.color, size: 21),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 10,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SecondaryServiceGroup extends StatelessWidget {
  const _SecondaryServiceGroup({required this.items});

  final List<ProfileServiceItem> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: AppColors.textSecondary.withValues(alpha: 0.1),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var index = 0; index < items.length; index++) ...[
            _SecondaryServiceRow(item: items[index]),
            if (index != items.length - 1)
              Divider(
                height: 1,
                indent: 58,
                color: AppColors.divider.withValues(alpha: 0.65),
              ),
          ],
        ],
      ),
    );
  }
}

class _SecondaryServiceRow extends StatelessWidget {
  const _SecondaryServiceRow({required this.item});

  final ProfileServiceItem item;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${item.title}，${item.subtitle}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: item.onTap,
          hoverColor: item.color.withValues(alpha: 0.05),
          focusColor: item.color.withValues(alpha: 0.08),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: item.color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(item.icon, color: item.color, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: AppColors.textSecondary.withValues(alpha: 0.6),
                  size: 14,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InteractiveSurface extends StatelessWidget {
  const _InteractiveSurface({
    required this.semanticLabel,
    required this.onTap,
    required this.borderRadius,
    required this.decoration,
    required this.child,
  });

  final String semanticLabel;
  final VoidCallback onTap;
  final double borderRadius;
  final Decoration decoration;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(borderRadius),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: decoration,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(borderRadius),
            mouseCursor: SystemMouseCursors.click,
            hoverColor: Colors.white.withValues(alpha: 0.045),
            focusColor: AppColors.primary.withValues(alpha: 0.08),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _EntryReveal extends StatelessWidget {
  const _EntryReveal({required this.delay, required this.child});

  final Duration delay;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 520),
      curve: Curves.easeOutCubic,
      tween: Tween(begin: 0, end: 1),
      child: child,
      builder: (context, value, child) {
        final delayedValue = reduceMotion
            ? 1.0
            : ((value - delay.inMilliseconds / 1000) * 1.25).clamp(0.0, 1.0);
        return Opacity(
          opacity: delayedValue,
          child: Transform.translate(
            offset: Offset(0, 10 * (1 - delayedValue)),
            child: child,
          ),
        );
      },
    );
  }
}
