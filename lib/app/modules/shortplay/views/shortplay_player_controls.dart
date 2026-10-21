import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/shortplay_player_route_controller.dart';

class ShortplayPlayerControls extends StatefulWidget {
  const ShortplayPlayerControls({
    super.key,
    required this.controller,
    required this.onEpisodes,
    required this.enabled,
    this.floating = false,
    this.onPlayback,
  });
  final ShortplayPlayerRouteController controller;
  final VoidCallback onEpisodes;
  final bool enabled;
  final bool floating;
  final VoidCallback? onPlayback;
  @override
  State<ShortplayPlayerControls> createState() =>
      _ShortplayPlayerControlsState();
}

class _ShortplayPlayerControlsState extends State<ShortplayPlayerControls> {
  void _operation(Future<void> future) {
    future.catchError((Object error) {
      if (mounted) {
        widget.controller.playback.value?.message.value = '播放操作失败，请重试';
      }
    });
  }

  String _time(int ms) {
    final seconds = (ms ~/ 1000).clamp(0, 0x7fffffff);
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final c = widget.controller, player = c.playback.value;
    final preview = c.interactions.seekPreviewMs.value?.toDouble();
    final duration = player?.durationMs.value ?? 0,
        position = player?.positionMs.value ?? 0,
        buffered = player?.bufferedMs.value ?? 0;
    final ready =
        widget.enabled &&
        (player?.firstFrame.value ?? false) &&
        !(player?.isBusy.value ?? false) &&
        !(player?.cleanupPending.value ?? false);
    final current = c.selectedEpisodeIndex;
    final safe = MediaQuery.paddingOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: widget.floating ? null : const Color(0xFF161616),
        gradient: widget.floating
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.black54, Colors.black87],
                stops: [0, .55, 1],
              )
            : null,
      ),
      child: Padding(
        padding: EdgeInsets.only(
          top: widget.floating ? 16 : 0,
          left: 12 + (widget.floating ? safe.left : 0),
          right: 12 + (widget.floating ? safe.right : 0),
          bottom: safe.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 2,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                activeTrackColor: Colors.white,
                inactiveTrackColor: Colors.white24,
                secondaryActiveTrackColor: Colors.white38,
                thumbColor: Colors.white,
              ),
              child: SizedBox(
                height: 22,
                child: Slider(
                  key: const ValueKey('shortplay-progress'),
                  value: (preview ?? position.toDouble()).clamp(
                    0,
                    duration <= 0 ? 1 : duration.toDouble(),
                  ),
                  max: duration <= 0 ? 1 : duration.toDouble(),
                  secondaryTrackValue: buffered.toDouble().clamp(
                    0,
                    duration <= 0 ? 1 : duration.toDouble(),
                  ),
                  semanticFormatterCallback: (v) => '播放进度 ${_time(v.round())}',
                  onChangeStart: ready && duration > 0
                      ? (_) => c.interactions.beginSeek(1)
                      : null,
                  onChanged: ready && duration > 0
                      ? (v) => c.interactions.previewSeek(v.round())
                      : null,
                  onChangeEnd: ready && duration > 0
                      ? (v) {
                          _operation(c.interactions.finishSeek());
                        }
                      : null,
                ),
              ),
            ),
            SizedBox(
              height: 48,
              child: Row(
                children: [
                  if (widget.floating)
                    IconButton(
                      key: const ValueKey('shortplay-toggle-playback'),
                      tooltip: player?.ended.value == true
                          ? '重新播放本集'
                          : player?.playing.value == true
                          ? '暂停'
                          : '继续播放',
                      color: Colors.white,
                      iconSize: 25,
                      icon: Icon(
                        player?.ended.value == true
                            ? Icons.replay_rounded
                            : player?.playing.value == true
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                      ),
                      onPressed: ready ? widget.onPlayback : null,
                    ),
                  Expanded(
                    child: TextButton(
                      key: const ValueKey('shortplay-open-episodes'),
                      onPressed: widget.enabled && c.episodes.isNotEmpty
                          ? widget.onEpisodes
                          : null,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        alignment: Alignment.centerLeft,
                        minimumSize: const Size(44, 44),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.video_library_outlined, size: 20),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  const TextSpan(
                                    text: '选集',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                  TextSpan(
                                    text:
                                        ' · ${current >= 0 ? '第${current + 1}集 / ' : ''}全${c.episodes.length}集',
                                    style: const TextStyle(
                                      color: Colors.white54,
                                    ),
                                  ),
                                ],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: Colors.white38,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 96,
                    child: Text(
                      '${_time((preview ?? position.toDouble()).round())} / ${_time(duration)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('shortplay-fullscreen'),
                    tooltip: c.interactions.isLandscape.value ? '退出横屏' : '横屏播放',
                    color: Colors.white70,
                    iconSize: 22,
                    icon: Icon(
                      c.interactions.isLandscape.value
                          ? Icons.fullscreen_exit_rounded
                          : Icons.fullscreen_rounded,
                    ),
                    onPressed: widget.enabled
                        ? () => _operation(
                            c.interactions.setLandscape(
                              !c.interactions.isLandscape.value,
                            ),
                          )
                        : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  });
}

class ShortplayVideoMetadata extends StatelessWidget {
  const ShortplayVideoMetadata({super.key, required this.controller});
  final ShortplayPlayerRouteController controller;
  @override
  Widget build(BuildContext context) => Obx(() {
    final series = controller.selectedSeries.value ?? controller.seriesToPlay;
    final safe = MediaQuery.paddingOf(context);
    return IgnorePointer(
      child: Container(
        padding: EdgeInsets.fromLTRB(16 + safe.left, 38, 16 + safe.right, 16),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.black54],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              series?.title ?? '短剧播放',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w700,
                height: 1.25,
                shadows: [Shadow(color: Colors.black45, blurRadius: 8)],
              ),
            ),
            if (series?.tags.isNotEmpty ?? false) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final tag in series!.tags.take(4))
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        tag,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          height: 1.15,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  });
}
