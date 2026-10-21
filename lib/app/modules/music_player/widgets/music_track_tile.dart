import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/colors/color_font.dart';
import '../../../utils/toast_util.dart';
import '../models/playlist_model.dart';
import '../models/track_model.dart';
import '../services/music_download_service.dart';
import '../services/music_storage_service.dart';
import 'music_image_widget.dart';
import 'music_visuals.dart';

class MusicTrackTile extends StatefulWidget {
  const MusicTrackTile({
    super.key,
    required this.track,
    required this.onTap,
    this.isPlaying = false,
    this.isLoading = false,
    this.isPlaybackActive = true,
    this.index,
    this.onRemove,
    this.dense = false,
  });

  final Track track;
  final VoidCallback onTap;
  final bool isPlaying;
  final bool isLoading;
  final bool isPlaybackActive;
  final int? index;
  final VoidCallback? onRemove;
  final bool dense;

  @override
  State<MusicTrackTile> createState() => _MusicTrackTileState();
}

class _MusicTrackTileState extends State<MusicTrackTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final highlighted = widget.isPlaying || widget.isLoading;
    final playbackLabel = widget.isLoading
        ? '正在加载'
        : widget.isPlaying
        ? widget.isPlaybackActive
              ? '正在播放'
              : '已暂停'
        : null;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Semantics(
        button: true,
        selected: highlighted,
        label:
            '${widget.track.title}，${widget.track.artist}'
            '${playbackLabel == null ? '' : '，$playbackLabel'}',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPress: () => MusicTrackActions.show(
            context,
            widget.track,
            onPlay: widget.onTap,
            onRemove: widget.onRemove,
          ),
          onSecondaryTap: () => MusicTrackActions.show(
            context,
            widget.track,
            onPlay: widget.onTap,
            onRemove: widget.onRemove,
          ),
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 160),
            margin: const EdgeInsets.only(bottom: 8),
            padding: EdgeInsets.symmetric(
              horizontal: widget.dense ? 10 : 12,
              vertical: widget.dense ? 8 : 10,
            ),
            decoration: BoxDecoration(
              color: highlighted
                  ? AppColors.primary.withValues(alpha: 0.12)
                  : _hovered
                  ? AppColors.cardBackground.withValues(alpha: 0.82)
                  : Colors.transparent,
              borderRadius: MusicVisuals.compactRadius,
              border: highlighted
                  ? Border.all(color: AppColors.primary.withValues(alpha: 0.28))
                  : null,
            ),
            child: InkWell(
              onTap: widget.onTap,
              borderRadius: MusicVisuals.compactRadius,
              child: Row(
                children: [
                  if (widget.index != null) ...[
                    SizedBox(
                      width: 28,
                      child: Text(
                        '${widget.index! + 1}'.padLeft(2, '0'),
                        style: AppTextStyle.dinBodyMedium.copyWith(
                          color: highlighted
                              ? AppColors.primary
                              : AppColors.textTertiary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                  MusicImageWidget(
                    url: widget.track.cover,
                    source: widget.track.source,
                    width: widget.dense ? 44 : 52,
                    height: widget.dense ? 44 : 52,
                    borderRadius: widget.dense ? 12 : 14,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.bodyMedium.copyWith(
                            color: highlighted
                                ? AppColors.primary
                                : AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [
                            if (playbackLabel != null) playbackLabel,
                            widget.track.artist,
                            widget.track.sourceDisplayName,
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.isLoading)
                    const Padding(
                      padding: EdgeInsets.only(right: 7),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  else if (widget.isPlaying)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Icon(
                        CupertinoIcons.waveform,
                        size: 18,
                        color: AppColors.primary,
                      ),
                    ),
                  IconButton(
                    tooltip: '更多操作',
                    onPressed: () => MusicTrackActions.show(
                      context,
                      widget.track,
                      onPlay: widget.onTap,
                      onRemove: widget.onRemove,
                    ),
                    icon: const Icon(CupertinoIcons.ellipsis),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

abstract final class MusicTrackActions {
  static Future<void> show(
    BuildContext context,
    Track track, {
    required VoidCallback onPlay,
    VoidCallback? onRemove,
  }) async {
    final storage = Get.find<MusicStorageService>();
    final actions = <Widget>[
      ListTile(
        leading: const Icon(CupertinoIcons.play_fill),
        title: const Text('立即播放'),
        onTap: () {
          Get.back();
          onPlay();
        },
      ),
      Obx(
        () => ListTile(
          leading: Icon(
            storage.isFavorite(track)
                ? CupertinoIcons.heart_fill
                : CupertinoIcons.heart,
          ),
          title: Text(storage.isFavorite(track) ? '取消收藏' : '收藏歌曲'),
          onTap: () {
            storage.toggleFavorite(track);
            Get.back();
          },
        ),
      ),
      ListTile(
        leading: const Icon(CupertinoIcons.music_note_list),
        title: const Text('加入歌单'),
        onTap: () {
          Get.back();
          _showPlaylistPicker(context, storage, track);
        },
      ),
      ListTile(
        leading: const Icon(CupertinoIcons.cloud_download),
        title: const Text('下载到本地'),
        onTap: () {
          Get.back();
          MusicDownloadService.to.startDownload(track);
        },
      ),
      if (onRemove != null)
        ListTile(
          leading: Icon(CupertinoIcons.delete, color: AppColors.error),
          title: Text('从列表移除', style: TextStyle(color: AppColors.error)),
          onTap: () {
            Get.back();
            onRemove();
          },
        ),
    ];

    if (MusicLayout.isWide(context)) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            track.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(mainAxisSize: MainAxisSize.min, children: actions),
          ),
        ),
      );
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.background,
      builder: (_) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: actions),
      ),
    );
  }

  static Future<void> _showPlaylistPicker(
    BuildContext context,
    MusicStorageService storage,
    Track track,
  ) async {
    if (storage.playlists.isEmpty) {
      ToastUtil.show('请先在资料库创建歌单');
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.background,
      builder: (_) => SafeArea(
        child: Obx(
          () => ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 12),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Text('加入歌单', style: AppTextStyle.headlineSmall),
              ),
              ...storage.playlists.map(
                (Playlist playlist) => ListTile(
                  leading: const Icon(CupertinoIcons.music_albums),
                  title: Text(playlist.name),
                  subtitle: Text('${playlist.trackCount} 首歌曲'),
                  onTap: () {
                    final added = storage.addTrackToPlaylist(
                      playlist.id,
                      track,
                    );
                    Get.back();
                    ToastUtil.show(added ? '已加入「${playlist.name}」' : '歌曲已在歌单中');
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
