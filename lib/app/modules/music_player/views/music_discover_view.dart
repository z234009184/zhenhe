import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/colors/color_font.dart';
import '../../../design/components/zh_ambient_surface.dart';
import '../../../design/tokens/zh_metrics.dart';
import '../../../design/tokens/zh_typography.dart';
import '../../../design/tokens/zh_colors.dart';
import '../controllers/music_browse_controller.dart';
import '../controllers/music_player_controller.dart';
import '../models/music_navigation.dart';
import '../widgets/music_image_widget.dart';
import '../widgets/music_visuals.dart';
import 'music_download_view.dart';

class MusicDiscoverView extends GetView<MusicBrowseController> {
  const MusicDiscoverView({super.key});

  MusicPlayerController get player => Get.find<MusicPlayerController>();

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final wide = MusicLayout.isWide(context);
      final charts = [
        controller.hotChart.value,
        controller.newChart.value,
        controller.soaringChart.value,
        controller.originalChart.value,
      ].whereType<Map<String, dynamic>>().toList();

      return RefreshIndicator(
        onRefresh: controller.loadCharts,
        child: CustomScrollView(
          key: const PageStorageKey('music-discover'),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                wide ? ZhSpace.pageWide : ZhSpace.pagePhone,
                18,
                wide ? ZhSpace.pageWide : ZhSpace.pagePhone,
                0,
              ),
              sliver: SliverToBoxAdapter(child: _buildHero(context)),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                wide ? ZhSpace.pageWide : ZhSpace.pagePhone,
                18,
                wide ? ZhSpace.pageWide : ZhSpace.pagePhone,
                0,
              ),
              sliver: SliverToBoxAdapter(child: _buildQuickActions(context)),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                wide ? ZhSpace.pageWide : ZhSpace.pagePhone,
                28,
                wide ? ZhSpace.pageWide : ZhSpace.pagePhone,
                12,
              ),
              sliver: SliverToBoxAdapter(
                child: _MusicSectionHeading(
                  title: '正在流行',
                  subtitle: '从榜单发现新的心动',
                  icon: CupertinoIcons.chart_bar_alt_fill,
                  accent: ZhColors.of(context).coral,
                ),
              ),
            ),
            if (controller.isChartsLoading.value && charts.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CupertinoActivityIndicator(radius: 16)),
              )
            else if (controller.chartsError.value != null && charts.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: MusicEmptyState(
                  icon: CupertinoIcons.wifi_exclamationmark,
                  title: '榜单暂时走神了',
                  message: controller.chartsError.value!,
                  actionLabel: '重新加载',
                  onAction: controller.loadCharts,
                ),
              )
            else if (charts.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: MusicEmptyState(
                  icon: CupertinoIcons.music_albums,
                  title: '暂时没有榜单',
                  message: '稍后再来看看新的音乐趋势。',
                ),
              )
            else if (wide)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(28, 0, 28, 140),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    mainAxisExtent: 410,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => _buildWideChart(context, charts[index]),
                    childCount: charts.length,
                  ),
                ),
              )
            else
              SliverList.builder(
                itemCount: charts.length,
                itemBuilder: (context, index) => _buildMobileChart(
                  context,
                  charts[index],
                  bottomPadding: index == charts.length - 1 ? 140 : 8,
                ),
              ),
          ],
        ),
      );
    });
  }

  Widget _buildHero(BuildContext context) {
    final c = ZhColors.of(context);
    return Obx(() {
      final current = player.currentTrack;
      final recent = controller.playHistory.firstOrNull;
      final track = current ?? recent;
      final isCurrent = current != null;

      return ZhAmbientSurface(
        accent: c.violet,
        secondaryAccent: c.blue,
        padding: const EdgeInsets.all(ZhSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isCurrent ? '正在聆听' : '留一段时间，给音乐',
                        style: ZhTypography.caption(c).copyWith(
                          color: c.violet,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: ZhSpace.sm),
                      Text(
                        track?.title ?? '发现喜欢的声音',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ZhTypography.title(c),
                      ),
                      const SizedBox(height: ZhSpace.sm),
                      Text(
                        track?.artist ?? '从榜单出发，把心动收进歌单。',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ZhTypography.callout(c),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: ZhSpace.lg),
                if (track != null)
                  MusicImageWidget(
                    url: track.cover,
                    source: track.source,
                    width: ZhSize.featureArt,
                    height: ZhSize.featureArt,
                    borderRadius: ZhRadius.sheet,
                  )
                else
                  Container(
                    width: ZhSize.featureArt,
                    height: ZhSize.featureArt,
                    decoration: BoxDecoration(
                      color: c.violet.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(ZhRadius.hero),
                      border: Border.all(
                        color: c.violet.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Icon(
                      CupertinoIcons.music_note_2,
                      size: ZhSize.featureIcon,
                      color: c.violet,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: ZhSpace.lg),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: c.violet.withValues(alpha: 0.14),
                foregroundColor: c.violet,
                minimumSize: const Size(ZhSize.minTap, ZhSize.button),
                padding: const EdgeInsets.symmetric(
                  horizontal: ZhSpace.lg,
                  vertical: ZhSpace.md,
                ),
                textStyle: ZhTypography.callout(
                  c,
                ).copyWith(fontWeight: FontWeight.w600),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ZhRadius.card),
                ),
              ),
              onPressed: track == null
                  ? controller.openSearch
                  : () async {
                      if (isCurrent) {
                        player.openFullPlayer();
                      } else {
                        await player.playCollection(
                          MusicCollectionKind.history,
                          controller.playHistory,
                          0,
                        );
                        player.openFullPlayer();
                      }
                    },
              icon: Icon(
                track == null
                    ? CupertinoIcons.search
                    : CupertinoIcons.play_fill,
              ),
              label: Text(
                track == null
                    ? '搜索音乐'
                    : isCurrent
                    ? '打开播放器'
                    : '继续聆听',
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildQuickActions(BuildContext context) {
    final c = ZhColors.of(context);
    final actions = [
      (CupertinoIcons.search, '搜索', c.violet, controller.openSearch),
      (
        CupertinoIcons.heart_fill,
        '收藏',
        c.coral,
        () => controller.openCollection(MusicCollectionKind.favorites),
      ),
      (
        CupertinoIcons.time_solid,
        '最近播放',
        c.amber,
        () => controller.openCollection(MusicCollectionKind.history),
      ),
      (
        CupertinoIcons.cloud_download_fill,
        '下载',
        c.blue,
        () => Get.to(() => const MusicDownloadView()),
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns =
            constraints.maxWidth < ZhSize.formMaxWidth &&
                MediaQuery.textScalerOf(context).scale(1) > 1.3
            ? 2
            : 4;
        final width =
            (constraints.maxWidth - ZhSpace.sm * (columns - 1)) / columns;
        return Wrap(
          spacing: ZhSpace.sm,
          runSpacing: ZhSpace.sm,
          children: [
            for (final action in actions)
              SizedBox(
                width: width,
                child: _QuickAction(
                  icon: action.$1,
                  label: action.$2,
                  accent: action.$3,
                  onTap: action.$4,
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildWideChart(BuildContext context, Map<String, dynamic> chart) {
    final songs = (chart['songs'] as List? ?? []).take(5).toList();
    return MusicGlassSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _MusicSectionHeading(
            title: chart['name']?.toString() ?? '音乐榜单',
            icon: CupertinoIcons.music_note_list,
            accent: ZhColors.of(context).violet,
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.builder(
              physics: const NeverScrollableScrollPhysics(),
              itemCount: songs.length,
              itemBuilder: (context, index) => _ChartSongRow(
                song: songs[index] as Map<String, dynamic>,
                index: index,
                onTap: () =>
                    _playChartSong(songs[index] as Map<String, dynamic>),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileChart(
    BuildContext context,
    Map<String, dynamic> chart, {
    required double bottomPadding,
  }) {
    final songs = (chart['songs'] as List? ?? []).take(12).toList();
    return Padding(
      padding: EdgeInsets.only(bottom: bottomPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: _MusicSectionHeading(
              title: chart['name']?.toString() ?? '音乐榜单',
              icon: CupertinoIcons.music_note_list,
              accent: ZhColors.of(context).violet,
            ),
          ),
          SizedBox(
            height:
                ZhSize.featureArt * 2 +
                ZhSpace.lg +
                MediaQuery.textScalerOf(context).scale(15) * 1.5 +
                MediaQuery.textScalerOf(context).scale(12) * 1.5,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: songs.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final song = songs[index] as Map<String, dynamic>;
                return _ChartSongCard(
                  song: song,
                  rank: index + 1,
                  onTap: () => _playChartSong(song),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _playChartSong(Map<String, dynamic> song) async {
    final title = song['title']?.toString() ?? '';
    final artist = song['artist']?.toString() ?? '';
    await controller.search('$title $artist');
    if (controller.searchResults.isEmpty) {
      Get.snackbar('未找到资源', '$title - $artist');
      return;
    }
    await player.playCollection(
      MusicCollectionKind.searchResults,
      controller.searchResults,
      0,
    );
    player.openFullPlayer();
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.accent,
  });

  final Color accent;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: MusicVisuals.compactRadius,
        child: Container(
          padding: const EdgeInsets.symmetric(
            vertical: ZhSpace.md,
            horizontal: ZhSpace.xs,
          ),
          decoration: BoxDecoration(
            color: ZhColors.of(context).surface,
            borderRadius: MusicVisuals.compactRadius,
            border: MusicVisuals.cardBorder(context),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(ZhSpace.sm),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(ZhRadius.card),
                ),
                child: Icon(icon, color: accent, size: ZhSpace.xl),
              ),
              const SizedBox(height: ZhSpace.sm),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.labelSmall.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChartSongRow extends StatelessWidget {
  const _ChartSongRow({
    required this.song,
    required this.index,
    required this.onTap,
  });

  final Map<String, dynamic> song;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      onTap: onTap,
      leading: SizedBox(
        width: 24,
        child: Text(
          '${index + 1}'.padLeft(2, '0'),
          style: AppTextStyle.dinBodyMedium.copyWith(
            color: index < 3
                ? ZhColors.of(context).violet
                : ZhColors.of(context).textTertiary,
          ),
        ),
      ),
      title: Text(
        song['title']?.toString() ?? '未知歌曲',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        song['artist']?.toString() ?? '未知歌手',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: const Icon(CupertinoIcons.play_circle, size: 22),
    );
  }
}

class _ChartSongCard extends StatelessWidget {
  const _ChartSongCard({
    required this.song,
    required this.rank,
    required this.onTap,
  });

  final Map<String, dynamic> song;
  final int rank;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cover = song['cover']?.toString();
    return SizedBox(
      width: ZhSize.featureArt * 2,
      child: InkWell(
        onTap: onTap,
        borderRadius: MusicVisuals.compactRadius,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                if (cover != null && cover.isNotEmpty)
                  MusicImageWidget(
                    url: cover,
                    width: ZhSize.featureArt * 2,
                    height: ZhSize.featureArt * 2,
                    borderRadius: ZhRadius.card,
                  )
                else
                  Container(
                    width: ZhSize.featureArt * 2,
                    height: ZhSize.featureArt * 2,
                    decoration: BoxDecoration(
                      color: ZhColors.of(context).surface,
                      borderRadius: BorderRadius.circular(ZhRadius.card),
                    ),
                  ),
                Positioned(
                  left: 10,
                  top: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: ZhColors.of(context).surface,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      '#$rank',
                      style: ZhTypography.caption(ZhColors.of(context))
                          .copyWith(
                            color: rank <= 3
                                ? ZhColors.of(context).violet
                                : ZhColors.of(context).textTertiary,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Text(
              song['title']?.toString() ?? '未知歌曲',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.bodyMedium.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              song['artist']?.toString() ?? '未知歌手',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MusicSectionHeading extends StatelessWidget {
  const _MusicSectionHeading({
    required this.title,
    required this.icon,
    required this.accent,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(ZhSpace.sm),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(ZhRadius.card),
          ),
          child: Icon(icon, color: accent, size: ZhSpace.xl),
        ),
        const SizedBox(width: ZhSpace.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: ZhTypography.headline(c)),
              if (subtitle != null)
                Text(subtitle!, style: ZhTypography.caption(c)),
            ],
          ),
        ),
      ],
    );
  }
}
