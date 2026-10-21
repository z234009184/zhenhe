import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/colors/color_font.dart';
import '../controllers/music_browse_controller.dart';
import '../controllers/music_player_controller.dart';
import '../models/music_navigation.dart';
import '../models/playlist_model.dart';
import '../models/track_model.dart';
import '../services/music_download_service.dart';
import '../services/music_storage_service.dart';
import '../widgets/music_track_tile.dart';
import '../widgets/music_visuals.dart';
import 'music_download_view.dart';

class MusicLibraryView extends GetView<MusicBrowseController> {
  const MusicLibraryView({super.key});

  MusicPlayerController get player => Get.find<MusicPlayerController>();
  MusicStorageService get storage => Get.find<MusicStorageService>();

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final selected = controller.selectedCollection.value;
      if (selected != null) {
        return _buildCollection(context, selected);
      }
      return _buildOverview(context);
    });
  }

  Widget _buildOverview(BuildContext context) {
    final wide = MusicLayout.isWide(context);
    final downloadService = MusicDownloadService.to;

    return Obx(
      () => CustomScrollView(
        key: const PageStorageKey('music-library'),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              wide ? 28 : 16,
              20,
              wide ? 28 : 16,
              12,
            ),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('我的资料库', style: AppTextStyle.displaySmall),
                        const SizedBox(height: 5),
                        Text(
                          '收藏、歌单与离线音乐都在这里',
                          style: AppTextStyle.bodyMedium.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => _createPlaylist(context),
                    icon: const Icon(CupertinoIcons.add, size: 18),
                    label: const Text('新建歌单'),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(wide ? 28 : 16, 16, wide ? 28 : 16, 0),
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: wide ? 4 : 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                mainAxisExtent: wide ? 126 : 116,
              ),
              delegate: SliverChildListDelegate([
                _LibraryMetricCard(
                  icon: CupertinoIcons.heart_fill,
                  title: '我的收藏',
                  count: '${storage.favorites.length} 首',
                  colors: const [Color(0xFFFF6B8A), Color(0xFF845EC2)],
                  onTap: () =>
                      controller.openCollection(MusicCollectionKind.favorites),
                ),
                _LibraryMetricCard(
                  icon: CupertinoIcons.time_solid,
                  title: '最近播放',
                  count: '${storage.playHistory.length} 首',
                  colors: const [Color(0xFF4D96FF), Color(0xFF00C9A7)],
                  onTap: () =>
                      controller.openCollection(MusicCollectionKind.history),
                ),
                _LibraryMetricCard(
                  icon: CupertinoIcons.music_albums_fill,
                  title: '我的歌单',
                  count: '${storage.playlists.length} 个',
                  colors: const [Color(0xFFFF9671), Color(0xFFFFC75F)],
                  onTap: () {},
                ),
                _LibraryMetricCard(
                  icon: CupertinoIcons.cloud_download_fill,
                  title: '离线音乐',
                  count: '${downloadService.downloadedRecords.length} 首',
                  colors: const [Color(0xFF00C9A7), Color(0xFF008F7A)],
                  onTap: () => Get.to(() => const MusicDownloadView()),
                ),
              ]),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              wide ? 28 : 16,
              30,
              wide ? 28 : 16,
              12,
            ),
            sliver: SliverToBoxAdapter(
              child: Text('自建歌单', style: AppTextStyle.headlineLarge),
            ),
          ),
          if (storage.playlists.isEmpty)
            SliverToBoxAdapter(
              child: MusicEmptyState(
                icon: CupertinoIcons.music_albums,
                title: '还没有歌单',
                message: '创建一个歌单，把喜欢的歌曲整理到一起。',
                actionLabel: '创建歌单',
                onAction: () => _createPlaylist(context),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                wide ? 28 : 16,
                0,
                wide ? 28 : 16,
                140,
              ),
              sliver: SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 360,
                  mainAxisExtent: 116,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemCount: storage.playlists.length,
                itemBuilder: (context, index) {
                  final playlist = storage.playlists[index];
                  return _PlaylistCard(
                    playlist: playlist,
                    onTap: () => controller.openCollection(
                      MusicCollectionKind.playlist,
                      playlistId: playlist.id,
                    ),
                    onRename: () => _renamePlaylist(context, playlist),
                    onDelete: () => _deletePlaylist(context, playlist),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCollection(BuildContext context, MusicCollectionKind kind) {
    return Obx(() {
      final String title;
      final List<Track> tracks;
      final Playlist? playlist;
      switch (kind) {
        case MusicCollectionKind.favorites:
          title = '我的收藏';
          tracks = List<Track>.from(storage.favorites);
          playlist = null;
        case MusicCollectionKind.history:
          title = '最近播放';
          tracks = List<Track>.from(storage.playHistory);
          playlist = null;
        case MusicCollectionKind.playlist:
          playlist = storage.playlists.firstWhereOrNull(
            (item) => item.id == controller.selectedPlaylistId.value,
          );
          title = playlist?.name ?? '歌单';
          tracks = List<Track>.from(playlist?.tracks ?? const []);
        case MusicCollectionKind.queue:
          title = '播放队列';
          tracks = List<Track>.from(player.playlist);
          playlist = null;
        case MusicCollectionKind.searchResults:
          title = '搜索结果';
          tracks = List<Track>.from(controller.searchResults);
          playlist = null;
      }

      return CustomScrollView(
        key: PageStorageKey('music-collection-${kind.name}'),
        slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: AppColors.background.withValues(alpha: 0.92),
            leading: IconButton(
              tooltip: '返回资料库',
              onPressed: controller.closeCollection,
              icon: const Icon(CupertinoIcons.back),
            ),
            title: Text(title),
            actions: [
              if (kind == MusicCollectionKind.history && tracks.isNotEmpty)
                TextButton(
                  onPressed: () => _clearHistory(context),
                  child: const Text('清空'),
                ),
              if (playlist != null)
                IconButton(
                  tooltip: '歌单设置',
                  onPressed: () => _showPlaylistActions(context, playlist!),
                  icon: const Icon(CupertinoIcons.ellipsis_circle),
                ),
            ],
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              MusicLayout.isWide(context) ? 28 : 12,
              12,
              MusicLayout.isWide(context) ? 28 : 12,
              140,
            ),
            sliver: tracks.isEmpty
                ? SliverFillRemaining(
                    hasScrollBody: false,
                    child: MusicEmptyState(
                      icon: kind == MusicCollectionKind.favorites
                          ? CupertinoIcons.heart
                          : CupertinoIcons.music_note_list,
                      title: '这里还是空的',
                      message: kind == MusicCollectionKind.favorites
                          ? '在歌曲菜单中点亮爱心，喜欢的音乐会出现在这里。'
                          : '从发现或搜索中选择歌曲，开始建立你的音乐轨迹。',
                      actionLabel: '去发现',
                      onAction: () {
                        controller.closeCollection();
                        controller.selectDestination(MusicDestination.discover);
                      },
                    ),
                  )
                : SliverList.builder(
                    itemCount: tracks.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
                          child: FilledButton.icon(
                            onPressed: () => player.playCollection(
                              kind,
                              tracks,
                              0,
                              playlistId: playlist?.id,
                            ),
                            icon: const Icon(CupertinoIcons.play_fill),
                            label: Text('播放全部 · ${tracks.length} 首'),
                          ),
                        );
                      }
                      final trackIndex = index - 1;
                      final track = tracks[trackIndex];
                      return Obx(() {
                        final isCurrent = player.currentTrack?.uid == track.uid;
                        return MusicTrackTile(
                          track: track,
                          index: trackIndex,
                          isPlaying: isCurrent,
                          isLoading: player.isTrackLoading(track),
                          isPlaybackActive: isCurrent && player.isPlaying,
                          onTap: () => player.playCollection(
                            kind,
                            tracks,
                            trackIndex,
                            playlistId: playlist?.id,
                          ),
                          onRemove: playlist == null
                              ? kind == MusicCollectionKind.favorites
                                    ? () => storage.removeFavorite(track)
                                    : null
                              : () => storage.removeTrackFromPlaylist(
                                  playlist!.id,
                                  track,
                                ),
                        );
                      });
                    },
                  ),
          ),
        ],
      );
    });
  }

  Future<void> _createPlaylist(BuildContext context) async {
    final name = await _askPlaylistName(context, title: '新建歌单');
    if (name != null) storage.createPlaylist(name);
  }

  Future<void> _renamePlaylist(BuildContext context, Playlist playlist) async {
    final name = await _askPlaylistName(
      context,
      title: '重命名歌单',
      initialValue: playlist.name,
    );
    if (name != null) storage.renamePlaylist(playlist.id, name);
  }

  Future<String?> _askPlaylistName(
    BuildContext context, {
    required String title,
    String initialValue = '',
  }) async {
    final input = TextEditingController(text: initialValue);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: input,
          autofocus: true,
          maxLength: 30,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(hintText: '输入歌单名称'),
          onSubmitted: (value) {
            final name = value.trim();
            if (name.isNotEmpty) Navigator.of(dialogContext).pop(name);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              final name = input.text.trim();
              if (name.isNotEmpty) Navigator.of(dialogContext).pop(name);
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
    input.dispose();
    return result;
  }

  Future<void> _deletePlaylist(BuildContext context, Playlist playlist) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除歌单？'),
        content: Text('「${playlist.name}」中的歌曲不会从收藏或下载中删除。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text('删除', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      storage.deletePlaylist(playlist.id);
      if (controller.selectedPlaylistId.value == playlist.id) {
        controller.closeCollection();
      }
    }
  }

  Future<void> _clearHistory(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('清空最近播放？'),
        content: const Text('此操作不会删除收藏、歌单或下载。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text('清空', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed == true) storage.clearPlayHistory();
  }

  void _showPlaylistActions(BuildContext context, Playlist playlist) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.background,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(CupertinoIcons.pencil),
              title: const Text('重命名'),
              onTap: () {
                Get.back();
                _renamePlaylist(context, playlist);
              },
            ),
            ListTile(
              leading: Icon(CupertinoIcons.delete, color: AppColors.error),
              title: Text('删除歌单', style: TextStyle(color: AppColors.error)),
              onTap: () {
                Get.back();
                _deletePlaylist(context, playlist);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _LibraryMetricCard extends StatelessWidget {
  const _LibraryMetricCard({
    required this.icon,
    required this.title,
    required this.count,
    required this.colors,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String count;
  final List<Color> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$title，$count',
      child: InkWell(
        onTap: onTap,
        borderRadius: MusicVisuals.cardRadius,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors
                  .map((color) => color.withValues(alpha: 0.22))
                  .toList(),
            ),
            borderRadius: MusicVisuals.cardRadius,
            border: MusicVisuals.cardBorder(context),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: colors.first, size: 25),
              const Spacer(),
              Text(
                title,
                style: AppTextStyle.bodyMedium.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                count,
                style: AppTextStyle.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaylistCard extends StatelessWidget {
  const _PlaylistCard({
    required this.playlist,
    required this.onTap,
    required this.onRename,
    required this.onDelete,
  });

  final Playlist playlist;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return MusicGlassSurface(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.primary,
                  AppColors.primary.withValues(alpha: 0.45),
                ],
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              CupertinoIcons.music_note_list,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  playlist.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.bodyLarge.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${playlist.trackCount} 首歌曲',
                  style: AppTextStyle.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: '歌单设置',
            onSelected: (value) => value == 'rename' ? onRename() : onDelete(),
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'rename', child: Text('重命名')),
              PopupMenuItem(
                value: 'delete',
                child: Text('删除', style: TextStyle(color: AppColors.error)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
