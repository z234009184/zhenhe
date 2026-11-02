import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/colors/color_font.dart';
import '../controllers/music_browse_controller.dart';
import '../controllers/music_player_controller.dart';
import '../models/music_navigation.dart';
import '../widgets/music_image_widget.dart';
import '../widgets/music_visuals.dart';

class MiniPlayerWidget extends StatefulWidget {
  const MiniPlayerWidget({super.key, this.onOpen});

  final VoidCallback? onOpen;

  @override
  State<MiniPlayerWidget> createState() => _MiniPlayerWidgetState();
}

class _MiniPlayerWidgetState extends State<MiniPlayerWidget> {
  bool _hovered = false;

  MusicPlayerController get controller => Get.find<MusicPlayerController>();

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final track = controller.currentTrack;
      if (track == null) return const SizedBox.shrink();

      return MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Semantics(
          button: true,
          label: '正在播放 ${track.title}，${track.artist}，打开全屏播放器',
          child: GestureDetector(
            onTap: widget.onOpen ?? controller.openFullPlayer,
            onVerticalDragEnd: (details) {
              if ((details.primaryVelocity ?? 0) < -260) {
                (widget.onOpen ?? controller.openFullPlayer)();
              }
            },
            child: AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              margin: MusicLayout.isWide(context)
                  ? EdgeInsets.zero
                  : const EdgeInsets.fromLTRB(12, 4, 12, 6),
              decoration: BoxDecoration(
                color: MusicVisuals.surface(context, alpha: 0.94),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: _hovered
                      ? AppColors.primary.withValues(alpha: 0.34)
                      : AppColors.divider.withValues(alpha: 0.2),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.mask.withValues(
                      alpha: _hovered ? 0.15 : 0.09,
                    ),
                    blurRadius: _hovered ? 22 : 16,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 9, 8, 7),
                    child: Row(
                      children: [
                        MusicImageWidget(
                          url: track.cover,
                          source: track.source,
                          width: 48,
                          height: 48,
                          borderRadius: 14,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                track.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyle.bodyMedium.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                track.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyle.bodySmall.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (MusicLayout.isWide(context))
                          IconButton(
                            tooltip: '播放队列',
                            onPressed: () => Get.find<MusicBrowseController>()
                                .openCollection(MusicCollectionKind.queue),
                            icon: const Icon(
                              CupertinoIcons.music_note_list,
                              size: 21,
                            ),
                          ),
                        IconButton(
                          tooltip: controller.isPlaying ? '暂停' : '播放',
                          onPressed: controller.togglePlayPause,
                          icon: controller.isLoading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(
                                  controller.isPlaying
                                      ? CupertinoIcons.pause_fill
                                      : CupertinoIcons.play_fill,
                                  size: 22,
                                ),
                        ),
                        IconButton(
                          tooltip: '下一首',
                          onPressed: controller.playNext,
                          icon: const Icon(
                            CupertinoIcons.forward_end_fill,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _MiniProgressBar(controller: controller),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}

class _MiniProgressBar extends StatelessWidget {
  const _MiniProgressBar({required this.controller});

  final MusicPlayerController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      // 必须在 Obx 回调内读取响应式进度，不能延后到 LayoutBuilder 回调，
      // 否则 GetX 无法收集依赖并会在运行时抛出 improper use 断言。
      if (controller.currentTrack == null) return const SizedBox.shrink();
      final progress = controller.progressPercent.clamp(0.0, 1.0);
      return LayoutBuilder(
        builder: (context, constraints) {
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (details) {
              final percent = (details.localPosition.dx / constraints.maxWidth)
                  .clamp(0.0, 1.0);
              controller.seekToPercent(percent);
            },
            child: SizedBox(
              height: 7,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(22),
                  ),
                  child: LinearProgressIndicator(
                    minHeight: 3,
                    value: progress,
                    backgroundColor: AppColors.divider.withValues(alpha: 0.2),
                    valueColor: AlwaysStoppedAnimation(AppColors.primary),
                  ),
                ),
              ),
            ),
          );
        },
      );
    });
  }
}
