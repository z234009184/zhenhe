import 'dart:ui';

import 'package:zhenhe/app/common/video_player/playback_sleep_settings.dart';
import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/modules/short_video/controllers/short_drama_player_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';
import 'package:video_player/video_player.dart';

List<List<int>> shortDramaEpisodeGroups(
  int episodeCount, {
  int groupSize = 30,
}) {
  if (episodeCount <= 0 || groupSize <= 0) return const [];
  return List.generate(
    (episodeCount / groupSize).ceil(),
    (group) => List.generate(
      (episodeCount - group * groupSize).clamp(0, groupSize),
      (offset) => group * groupSize + offset,
    ),
  );
}

class ShortDramaPlayerWidget extends StatelessWidget {
  const ShortDramaPlayerWidget({
    super.key,
    required this.drama,
    required this.controller,
    this.onWatchFull,
    this.onFollow,
    this.onShare,
    this.onEpisodeSelected,
    this.isFollowing = false,
    this.showBackButton = false,
    this.onBack,
  });

  final MovieDetailEntity drama;
  final ShortDramaPlayerController controller;
  final VoidCallback? onWatchFull;
  final VoidCallback? onFollow;
  final VoidCallback? onShare;
  final ValueChanged<int>? onEpisodeSelected;
  final bool isFollowing;
  final bool showBackButton;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 720;
          final playerWidth = isWide
              ? (constraints.maxHeight * 9 / 16).clamp(360.0, 620.0)
              : constraints.maxWidth;
          return Stack(
            fit: StackFit.expand,
            children: [
              _PosterBackdrop(url: drama.vodPic ?? ''),
              Center(
                child: SizedBox(
                  width: playerWidth,
                  height: constraints.maxHeight,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _buildVideo(),
                      _buildInteractionLayer(),
                      _buildBottomOverlay(context),
                      _buildActionRail(context),
                      _buildTopBar(context),
                      _buildCenterState(),
                      _buildSpeedIndicator(),
                    ],
                  ),
                ),
              ),
              if (isWide)
                Positioned(
                  left: constraints.maxWidth / 2 + playerWidth / 2 + 24,
                  right: 24,
                  bottom: 40,
                  child: _WideDramaInfo(drama: drama),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildVideo() {
    return Obx(() {
      controller.playerState.value;
      final videoController = controller.videoController;
      if (videoController == null || !videoController.value.isInitialized) {
        return const ColoredBox(color: Colors.transparent);
      }
      return ColoredBox(
        color: Colors.black.withValues(alpha: 0.45),
        child: Center(
          child: AspectRatio(
            aspectRatio: videoController.value.aspectRatio,
            child: VideoPlayer(videoController),
          ),
        ),
      );
    });
  }

  Widget _buildInteractionLayer() => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: controller.togglePlayPause,
    onLongPressStart: (_) => controller.onLongPressStart(),
    onLongPressEnd: (_) => controller.onLongPressEnd(),
    child: const SizedBox.expand(),
  );

  Widget _buildTopBar(BuildContext context) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              if (showBackButton)
                _GlassIconButton(
                  tooltip: '返回',
                  icon: Icons.arrow_back_ios_new_rounded,
                  onTap: onBack ?? Get.back,
                ),
              const Spacer(),
              AnimatedBuilder(
                animation: controller.sleepTimer,
                builder: (_, __) => _GlassIconButton(
                  key: const ValueKey('shortDramaPlaybackSettings'),
                  tooltip: controller.sleepTimer.isActive
                      ? '播放设置，${controller.sleepTimer.statusText}'
                      : '播放设置',
                  icon: Icons.tune_rounded,
                  showDot: controller.sleepTimer.isActive,
                  onTap: () => _showPlaybackSettings(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionRail(BuildContext context) {
    return Positioned(
      right: 12,
      bottom: 154,
      child: SafeArea(
        top: false,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.32),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _RailButton(
                    icon: isFollowing
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    label: isFollowing ? '已追' : '追剧',
                    active: isFollowing,
                    onTap: onFollow,
                  ),
                  _RailButton(
                    icon: Icons.ios_share_rounded,
                    label: '分享',
                    onTap: onShare,
                  ),
                  _RailButton(
                    icon: Icons.video_library_rounded,
                    label: '选集',
                    onTap: () => _showEpisodeSheet(context),
                  ),
                  _RailButton(
                    icon: Icons.speed_rounded,
                    label: '倍速',
                    onTap: () => _showPlaybackSettings(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCenterState() {
    return Obx(() {
      final state = controller.playerState.value;
      if (state == ShortDramaPlayerState.loading ||
          state == ShortDramaPlayerState.idle) {
        return Center(
          child: LoadingAnimationWidget.flickr(
            leftDotColor: AppColors.primary,
            rightDotColor: Colors.white70,
            size: 40,
          ),
        );
      }
      if (state == ShortDramaPlayerState.error) {
        return Center(
          child: _GlassPanel(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.wifi_off_rounded,
                  color: Colors.white,
                  size: 34,
                ),
                const SizedBox(height: 10),
                Text(
                  controller.errorMessage.value.isEmpty
                      ? '播放失败'
                      : controller.errorMessage.value,
                  style: const TextStyle(color: Colors.white),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => controller.initialize(
                    drama: drama,
                    episodeIndex: controller.currentEpisodeIndex.value,
                  ),
                  child: const Text('重新解析并播放'),
                ),
              ],
            ),
          ),
        );
      }
      if (controller.isBuffering.value) {
        return Center(
          child: LoadingAnimationWidget.flickr(
            leftDotColor: AppColors.primary,
            rightDotColor: Colors.white70,
            size: 34,
          ),
        );
      }
      return AnimatedOpacity(
        opacity: state == ShortDramaPlayerState.paused ? 1 : 0,
        duration: const Duration(milliseconds: 180),
        child: Center(
          child: _GlassIconButton(
            tooltip: '继续播放',
            icon: Icons.play_arrow_rounded,
            size: 68,
            iconSize: 42,
            onTap: controller.togglePlayPause,
          ),
        ),
      );
    });
  }

  Widget _buildSpeedIndicator() => Obx(
    () => AnimatedOpacity(
      opacity: controller.isSpeedUp.value ? 1 : 0,
      duration: const Duration(milliseconds: 150),
      child: const SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: EdgeInsets.only(top: 14),
            child: _GlassPanel(
              child: Text('长按 2x 播放中', style: TextStyle(color: Colors.white)),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _buildBottomOverlay(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: IgnorePointer(
        ignoring: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 70, 74, 14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                Colors.black.withValues(alpha: 0.88),
              ],
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Obx(
                  () => Text(
                    '${drama.vodName ?? '短剧'} · 第${controller.currentEpisodeIndex.value + 1}/${drama.getEpisodeList().length}集',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 5),
                if ((drama.vodClass ?? drama.typeName ?? '').isNotEmpty)
                  Text(
                    drama.vodClass ?? drama.typeName ?? '',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.72),
                      fontSize: 12,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                const SizedBox(height: 4),
                Text(
                  drama.vodBlurb ?? drama.vodContent ?? '暂无简介',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.84),
                    height: 1.3,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (onWatchFull != null) ...[
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: onWatchFull,
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    icon: const Icon(Icons.open_in_full_rounded, size: 16),
                    label: const Text('进入完整播放页'),
                  ),
                ],
                _buildProgressBar(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProgressBar() {
    return Obx(() {
      final progress = controller.progressPercent.clamp(0.0, 1.0);
      return Semantics(
        label: '播放进度 ${controller.formatDuration(controller.displayPosition)}',
        slider: true,
        child: SliderTheme(
          data: SliderThemeData(
            trackHeight: controller.isDragging.value ? 4 : 2,
            thumbShape: RoundSliderThumbShape(
              enabledThumbRadius: controller.isDragging.value ? 6 : 3,
            ),
            activeTrackColor: AppColors.primary,
            inactiveTrackColor: Colors.white24,
            thumbColor: Colors.white,
          ),
          child: Slider(
            value: progress,
            onChangeStart: controller.onDragStart,
            onChanged: controller.onDragUpdate,
            onChangeEnd: controller.onDragEnd,
          ),
        ),
      );
    });
  }

  Future<void> _showPlaybackSettings(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBackground,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('播放设置', style: Theme.of(sheetContext).textTheme.titleLarge),
            const SizedBox(height: 18),
            Text('播放速度', style: Theme.of(sheetContext).textTheme.titleSmall),
            const SizedBox(height: 10),
            Obx(
              () => Wrap(
                spacing: 8,
                runSpacing: 8,
                children: const <double>[0.5, 0.75, 1, 1.25, 1.5, 2]
                    .map(
                      (speed) => ChoiceChip(
                        label: Text('${speed}x'),
                        selected: controller.playbackSpeed.value == speed,
                        onSelected: (_) => controller.setPlaybackSpeed(speed),
                      ),
                    )
                    .toList(),
              ),
            ),
            const Divider(height: 30),
            PlaybackSleepSettings(
              timer: controller.sleepTimer,
              onDurationSelected: controller.startSleepDuration,
              onEndOfEpisodeSelected: controller.startSleepAtEpisodeEnd,
              onCancel: controller.cancelSleepTimer,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEpisodeSheet(BuildContext context) async {
    final episodes = drama.getEpisodeList();
    final groups = shortDramaEpisodeGroups(episodes.length);
    if (groups.isEmpty) return;
    var selectedGroup = controller.currentEpisodeIndex.value ~/ 30;
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBackground,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setState) {
          final indexes = groups[selectedGroup];
          return SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.64,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    '选集',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: List.generate(groups.length, (index) {
                      final first = groups[index].first + 1;
                      final last = groups[index].last + 1;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text('$first-$last'),
                          selected: selectedGroup == index,
                          onSelected: (_) =>
                              setState(() => selectedGroup = index),
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 82,
                          mainAxisExtent: 46,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                        ),
                    itemCount: indexes.length,
                    itemBuilder: (_, itemIndex) {
                      final index = indexes[itemIndex];
                      return Obx(
                        () => FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            backgroundColor:
                                controller.currentEpisodeIndex.value == index
                                ? AppColors.primary
                                : null,
                            foregroundColor:
                                controller.currentEpisodeIndex.value == index
                                ? Colors.white
                                : AppColors.textPrimary,
                          ),
                          onPressed: () {
                            Navigator.of(sheetContext).pop();
                            if (onEpisodeSelected != null) {
                              onEpisodeSelected!(index);
                            } else {
                              controller.changeEpisode(index);
                            }
                          },
                          child: Text('${index + 1}'),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PosterBackdrop extends StatelessWidget {
  const _PosterBackdrop({required this.url});
  final String url;

  @override
  Widget build(BuildContext context) {
    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.black,
            AppColors.primary.withValues(alpha: 0.32),
            Colors.black,
          ],
        ),
      ),
    );
    if (url.isEmpty) return fallback;
    return Stack(
      fit: StackFit.expand,
      children: [
        fallback,
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Image.network(
            url,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
        ),
        ColoredBox(color: Colors.black.withValues(alpha: 0.48)),
      ],
    );
  }
}

class _WideDramaInfo extends StatelessWidget {
  const _WideDramaInfo({required this.drama});
  final MovieDetailEntity drama;

  @override
  Widget build(BuildContext context) => _GlassPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          drama.vodName ?? '短剧',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          drama.vodBlurb ?? drama.vodContent ?? '暂无简介',
          style: const TextStyle(color: Colors.white70, height: 1.5),
          maxLines: 6,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    ),
  );
}

class _GlassPanel extends StatelessWidget {
  const _GlassPanel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.42),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
        ),
        child: child,
      ),
    ),
  );
}

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.showDot = false,
    this.size = 44,
    this.iconSize = 22,
  });
  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final bool showDot;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tooltip,
    child: Tooltip(
      message: tooltip,
      child: Stack(
        children: [
          ClipOval(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: Material(
                color: Colors.black.withValues(alpha: 0.34),
                child: InkWell(
                  onTap: onTap,
                  child: SizedBox(
                    width: size,
                    height: size,
                    child: Icon(icon, color: Colors.white, size: iconSize),
                  ),
                ),
              ),
            ),
          ),
          if (showDot)
            Positioned(
              right: 4,
              top: 4,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _RailButton extends StatelessWidget {
  const _RailButton({
    required this.icon,
    required this.label,
    this.onTap,
    this.active = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool active;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
        child: Column(
          children: [
            Icon(
              icon,
              color: active ? AppColors.primary : Colors.white,
              size: 25,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(color: Colors.white, fontSize: 10),
            ),
          ],
        ),
      ),
    ),
  );
}
