import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../design/colors/color_font.dart';
import '../controllers/music_player_controller.dart';
import '../models/music_navigation.dart';
import '../models/track_model.dart';
import '../services/music_audio_service.dart';
import '../widgets/music_image_widget.dart';
import '../widgets/music_player_controls.dart';
import '../widgets/music_lyrics_panel.dart';
import '../widgets/music_track_tile.dart';
import '../widgets/music_visuals.dart';

class MusicFullPlayerView extends StatefulWidget {
  const MusicFullPlayerView({super.key});

  @override
  State<MusicFullPlayerView> createState() => _MusicFullPlayerViewState();
}

class _MusicFullPlayerViewState extends State<MusicFullPlayerView> {
  MusicPlayerController get controller => Get.find<MusicPlayerController>();

  @override
  Widget build(BuildContext context) => Obx(() {
    final track = controller.currentTrack;
    if (track == null) return const SizedBox.shrink();
    final lyrics = controller.showFullLyrics.value;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemStatusBarContrastEnforced: false,
      ),
      child: Theme(
        data: ThemeData.dark(useMaterial3: true).copyWith(
          iconTheme: const IconThemeData(color: MusicPlayerColors.primary),
          iconButtonTheme: IconButtonThemeData(
            style: IconButton.styleFrom(
              foregroundColor: MusicPlayerColors.primary,
              minimumSize: const Size(44, 44),
            ),
          ),
        ),
        child: Material(
          color: MusicPlayerColors.background,
          child: MusicAmbientBackground(
            coverUrl: track.cover,
            immersive: true,
            intensity: 1.1,
            child: SafeArea(
              child: Column(
                children: [
                  _header(context, track, lyrics),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        if (lyrics) return _fullLyrics(track);
                        if (constraints.maxWidth >= 820) {
                          return _widePlayer(context, track, constraints);
                        }
                        return _mobilePlayer(context, track, constraints);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  });

  Widget _header(BuildContext context, Track track, bool lyrics) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    child: Row(
      children: [
        IconButton(
          tooltip: lyrics ? '返回播放页' : '收起播放器',
          onPressed: lyrics
              ? controller.closeLyrics
              : controller.closeFullPlayer,
          icon: Icon(
            lyrics ? CupertinoIcons.back : CupertinoIcons.chevron_down,
            size: 22,
          ),
        ),
        Expanded(
          child: Text(
            lyrics ? '歌词' : '正在播放 · ${track.sourceDisplayName}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              color: MusicPlayerColors.secondary,
            ),
          ),
        ),
        IconButton(
          tooltip: '更多操作',
          onPressed: () => MusicTrackActions.show(
            context,
            track,
            onPlay: controller.togglePlayPause,
          ),
          icon: const Icon(CupertinoIcons.ellipsis, size: 24),
        ),
      ],
    ),
  );

  Widget _mobilePlayer(
    BuildContext context,
    Track track,
    BoxConstraints constraints,
  ) {
    final cover = math
        .min(
          constraints.maxWidth - 40,
          math.max(140.0, constraints.maxHeight - 320),
        )
        .clamp(100.0, 440.0);
    return SingleChildScrollView(
      key: const PageStorageKey('music-player-content'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: math.max(0, constraints.maxHeight - 24),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: _cover(track, cover)),
            const SizedBox(height: 20),
            _lyricPreview(),
            const SizedBox(height: 22),
            _identity(track),
            const SizedBox(height: 12),
            _status(),
            MusicPlayerProgress(
              key: ValueKey('progress-${track.uid}'),
              controller: controller,
            ),
            const SizedBox(height: 12),
            _controls(context),
          ],
        ),
      ),
    );
  }

  Widget _widePlayer(
    BuildContext context,
    Track track,
    BoxConstraints constraints,
  ) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1180),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(36, 12, 36, 24),
        child: Row(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, left) {
                  final size = math
                      .min(
                        left.maxWidth,
                        math.max(140.0, constraints.maxHeight - 290),
                      )
                      .clamp(100.0, 410.0);
                  return SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(child: _cover(track, size)),
                        const SizedBox(height: 22),
                        _identity(track),
                        const SizedBox(height: 12),
                        _status(),
                        MusicPlayerProgress(
                          key: ValueKey('progress-${track.uid}'),
                          controller: controller,
                        ),
                        const SizedBox(height: 12),
                        _controls(context),
                        const SizedBox(height: 8),
                        _volume(),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 48),
            Expanded(
              child: Column(
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          '同步歌词',
                          style: TextStyle(
                            color: MusicPlayerColors.secondary,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: '展开歌词',
                        onPressed: controller.openLyrics,
                        icon: const Icon(
                          CupertinoIcons.arrow_up_left_arrow_down_right,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                  Expanded(
                    child: MusicLyricsPanel(
                      key: ValueKey('wide-${track.uid}'),
                      controller: controller,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _fullLyrics(Track track) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 960),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
            child: Row(
              children: [
                _cover(track, 64),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: MusicPlayerColors.primary,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        track.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: MusicPlayerColors.secondary,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                MusicPlayButton(controller: controller, compact: true),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: _status(),
          ),
          Expanded(
            child: MusicLyricsPanel(
              key: ValueKey('full-${track.uid}'),
              topAligned: true,
              controller: controller,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _cover(Track track, double size) => MusicImageWidget(
    url: track.cover,
    source: track.source,
    width: size,
    height: size,
    borderRadius: size > 100 ? 12 : 8,
    placeholderColor: MusicPlayerColors.surface,
    placeholderIconColor: MusicPlayerColors.secondary,
  );

  Widget _lyricPreview() => Obx(() {
    final lines = controller.lyrics;
    final index = lines.isEmpty
        ? -1
        : controller.currentLyricIndex.value.clamp(0, lines.length - 1);
    final first = index < 0
        ? (controller.isPreparingTrack ? '正在加载歌词…' : '暂无歌词')
        : lines[index].text;
    final next = index >= 0 && index + 1 < lines.length
        ? lines[index + 1].text
        : '点击展开歌词';
    return Tooltip(
      message: '展开歌词',
      child: Semantics(
        button: true,
        label: '展开歌词',
        child: InkWell(
          onTap: controller.openLyrics,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  first,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: MusicPlayerColors.primary,
                    fontSize: 22,
                    height: 1.4,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  next,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: MusicPlayerColors.secondary,
                    fontSize: 16,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  });

  Widget _identity(Track track) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              track.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: MusicPlayerColors.primary,
                fontSize: 23,
                height: 1.25,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              track.artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: MusicPlayerColors.secondary,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(width: 12),
      Obx(
        () => IconButton(
          tooltip: controller.isCurrentTrackFavorite ? '取消收藏' : '收藏',
          onPressed: controller.toggleCurrentFavorite,
          icon: Icon(
            controller.isCurrentTrackFavorite
                ? CupertinoIcons.heart_fill
                : CupertinoIcons.heart,
            color: controller.isCurrentTrackFavorite
                ? MusicPlayerColors.accent
                : MusicPlayerColors.primary,
            size: 25,
          ),
        ),
      ),
    ],
  );

  Widget _status() => Obx(() {
    final error = controller.playbackError.value;
    if (error == null) return const SizedBox.shrink();
    return Row(
      children: [
        Expanded(
          child: Text(
            error,
            style: const TextStyle(
              color: MusicPlayerColors.secondary,
              fontSize: 13,
            ),
          ),
        ),
        TextButton(
          onPressed: controller.retryCurrentTrack,
          child: const Text(
            '重试',
            style: TextStyle(color: MusicPlayerColors.primary),
          ),
        ),
      ],
    );
  });

  Widget _controls(BuildContext context) => Obx(
    () => Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          tooltip: controller.playModeName,
          onPressed: controller.togglePlayMode,
          icon: Icon(switch (controller.playMode) {
            PlayMode.listLoop => CupertinoIcons.repeat,
            PlayMode.singleLoop => CupertinoIcons.repeat_1,
            PlayMode.shuffle => CupertinoIcons.shuffle,
          }, size: 22),
        ),
        IconButton(
          tooltip: '上一首',
          onPressed: controller.playPrevious,
          icon: const Icon(CupertinoIcons.backward_end_fill, size: 26),
        ),
        MusicPlayButton(controller: controller),
        IconButton(
          tooltip: '下一首',
          onPressed: controller.playNext,
          icon: const Icon(CupertinoIcons.forward_end_fill, size: 26),
        ),
        IconButton(
          tooltip: '播放队列',
          onPressed: () => _showQueue(context),
          icon: const Icon(CupertinoIcons.music_note_list, size: 23),
        ),
      ],
    ),
  );

  Widget _volume() => Obx(
    () => Row(
      children: [
        const Icon(
          CupertinoIcons.volume_down,
          size: 18,
          color: MusicPlayerColors.secondary,
        ),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 2,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4),
            ),
            child: Slider(
              value: controller.volume.clamp(0, 1),
              onChanged: controller.setVolume,
              activeColor: MusicPlayerColors.secondary,
              semanticFormatterCallback: (value) =>
                  '音量 ${(value * 100).round()}%',
            ),
          ),
        ),
        const Icon(
          CupertinoIcons.volume_up,
          size: 18,
          color: MusicPlayerColors.secondary,
        ),
      ],
    ),
  );
  Future<void> _showQueue(BuildContext _) async {
    final context = this.context;
    final queue = List<Track>.from(controller.playlist);
    final content = queue.isEmpty
        ? const MusicEmptyState(
            icon: CupertinoIcons.music_note_list,
            title: '播放队列为空',
            message: '从发现、搜索或资料库选择歌曲后会出现在这里。',
          )
        : Obx(
            () => ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              itemCount: controller.playlist.length,
              itemBuilder: (context, index) {
                final track = controller.playlist[index];
                return Obx(() {
                  final isCurrent = controller.currentIndex.value == index;
                  return MusicTrackTile(
                    track: track,
                    index: index,
                    dense: true,
                    isPlaying: isCurrent,
                    isLoading: controller.isTrackLoading(track),
                    isPlaybackActive: isCurrent && controller.isPlaying,
                    onTap: () {
                      controller.playCollection(
                        MusicCollectionKind.queue,
                        controller.playlist,
                        index,
                      );
                      if (!MusicLayout.isWide(context)) Get.back();
                    },
                  );
                });
              },
            ),
          );

    if (MusicLayout.isWide(context)) {
      await showDialog<void>(
        context: context,
        builder: (_) => Dialog(
          child: SizedBox(
            width: 520,
            height: 600,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 18, 12, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text('播放队列', style: AppTextStyle.headlineSmall),
                      ),
                      IconButton(
                        tooltip: '关闭',
                        onPressed: Get.back,
                        icon: const Icon(CupertinoIcons.xmark),
                      ),
                    ],
                  ),
                ),
                Expanded(child: content),
              ],
            ),
          ),
        ),
      );
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      builder: (_) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.72,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('播放队列', style: AppTextStyle.headlineSmall),
                    ),
                    Text(
                      '${controller.playlist.length} 首',
                      style: AppTextStyle.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(child: content),
            ],
          ),
        ),
      ),
    );
  }
}
