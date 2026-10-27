import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/colors/color_font.dart';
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
                wide ? 28 : 16,
                18,
                wide ? 28 : 16,
                0,
              ),
              sliver: SliverToBoxAdapter(child: _buildHero(context)),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                wide ? 28 : 16,
                18,
                wide ? 28 : 16,
                0,
              ),
              sliver: SliverToBoxAdapter(child: _buildQuickActions(context)),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                wide ? 28 : 16,
                28,
                wide ? 28 : 16,
                12,
              ),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(
                      child: Text('正在流行', style: AppTextStyle.headlineLarge),
                    ),
                    Text(
                      '四大地区榜单',
                      style: AppTextStyle.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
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
                  index,
                  bottomPadding: index == charts.length - 1 ? 140 : 8,
                ),
              ),
          ],
        ),
      );
    });
  }

  Widget _buildHero(BuildContext context) {
    return Obx(() {
      final current = player.currentTrack;
      final recent = controller.playHistory.firstOrNull;
      final track = current ?? recent;
      final isCurrent = current != null;

      return MusicGlassSurface(
        padding: EdgeInsets.all(MusicLayout.isWide(context) ? 24 : 18),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontal = constraints.maxWidth >= 620;
            final cover = MusicImageWidget(
              url: track?.cover,
              source: track?.source,
              width: horizontal ? 150 : 104,
              height: horizontal ? 150 : 104,
              borderRadius: horizontal ? 28 : 22,
            );
            final details = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  isCurrent ? 'NOW PLAYING' : 'ZHENHE MUSIC',
                  style: AppTextStyle.labelSmall.copyWith(
                    color: AppColors.primary,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  track?.title ?? '让音乐接管这一刻',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.displaySmall.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  track?.artist ?? '从真实榜单、收藏和你的歌单中开始播放',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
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
            );

            if (horizontal) {
              return Row(
                children: [
                  cover,
                  const SizedBox(width: 24),
                  Expanded(child: details),
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                cover,
                const SizedBox(width: 16),
                Expanded(child: details),
              ],
            );
          },
        ),
      );
    });
  }

  Widget _buildQuickActions(BuildContext context) {
    final actions = [
      (CupertinoIcons.search, '搜索', controller.openSearch),
      (
        CupertinoIcons.heart_fill,
        '收藏',
        () => controller.openCollection(MusicCollectionKind.favorites),
      ),
      (
        CupertinoIcons.time_solid,
        '最近播放',
        () => controller.openCollection(MusicCollectionKind.history),
      ),
      (
        CupertinoIcons.cloud_download_fill,
        '下载',
        () => Get.to(() => const MusicDownloadView()),
      ),
    ];
    return Row(
      children: actions.indexed.map((entry) {
        final (index, action) = entry;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(
              right: index == actions.length - 1 ? 0 : 8,
            ),
            child: _QuickAction(
              icon: action.$1,
              label: action.$2,
              onTap: action.$3,
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildWideChart(BuildContext context, Map<String, dynamic> chart) {
    final songs = (chart['songs'] as List? ?? []).take(5).toList();
    return MusicGlassSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            chart['name']?.toString() ?? '音乐榜单',
            style: AppTextStyle.headlineSmall,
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
    Map<String, dynamic> chart,
    int chartIndex, {
    required double bottomPadding,
  }) {
    final songs = (chart['songs'] as List? ?? []).take(12).toList();
    const gradients = [
      [Color(0xFFFF6B6B), Color(0xFF845EC2)],
      [Color(0xFF00C9A7), Color(0xFF4D8076)],
      [Color(0xFF4D96FF), Color(0xFF845EC2)],
      [Color(0xFFFF9671), Color(0xFFFFC75F)],
    ];
    return Padding(
      padding: EdgeInsets.only(bottom: bottomPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: Text(
              chart['name']?.toString() ?? '音乐榜单',
              style: AppTextStyle.headlineSmall,
            ),
          ),
          SizedBox(
            height: 214,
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
                  fallbackColors: gradients[chartIndex % gradients.length],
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
  });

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
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          decoration: BoxDecoration(
            color: MusicVisuals.surface(context, alpha: 0.66),
            borderRadius: MusicVisuals.compactRadius,
            border: MusicVisuals.cardBorder(context),
          ),
          child: Column(
            children: [
              Icon(icon, color: AppColors.primary, size: 21),
              const SizedBox(height: 7),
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
            color: AppColors.textTertiary,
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
    required this.fallbackColors,
    required this.onTap,
  });

  final Map<String, dynamic> song;
  final int rank;
  final List<Color> fallbackColors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cover = song['cover']?.toString();
    return SizedBox(
      width: 148,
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
                    width: 148,
                    height: 148,
                    borderRadius: 18,
                  )
                else
                  Container(
                    width: 148,
                    height: 148,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: fallbackColors),
                      borderRadius: BorderRadius.circular(18),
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
                      color: Colors.black.withValues(alpha: 0.54),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      '#$rank',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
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
                fontWeight: FontWeight.w700,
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
