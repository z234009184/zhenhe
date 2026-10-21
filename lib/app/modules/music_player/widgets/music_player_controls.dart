import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/music_player_controller.dart';
import '../models/lyric_model.dart';

/// 播放页局部颜色，不依赖应用全局深浅色。
abstract final class MusicPlayerColors {
  static const background = Color(0xFF15161A);
  static const primary = Color(0xFFF5F5F7);
  static const secondary = Color(0xFFB0B1BA);
  static const surface = Color(0xFF303138);
  static const accent = Color(0xFFFF557A);
}

class MusicPlayButton extends StatelessWidget {
  const MusicPlayButton({
    super.key,
    required this.controller,
    this.compact = false,
  });
  final MusicPlayerController controller;
  final bool compact;

  @override
  Widget build(BuildContext context) => Obx(() {
    final loading = controller.isLoading;
    final error = controller.playbackError.value != null;
    return SizedBox.square(
      dimension: compact ? 44 : 52,
      child: IconButton.outlined(
        tooltip: error
            ? '重试播放'
            : controller.isPlaying
            ? '暂停'
            : '播放',
        onPressed: loading ? null : controller.togglePlayPause,
        style: IconButton.styleFrom(
          foregroundColor: MusicPlayerColors.primary,
          side: BorderSide(
            color: MusicPlayerColors.primary.withValues(alpha: 0.8),
            width: 1.4,
          ),
          padding: EdgeInsets.zero,
        ),
        icon: loading
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: MusicPlayerColors.primary,
                ),
              )
            : Icon(
                error
                    ? CupertinoIcons.arrow_clockwise
                    : controller.isPlaying
                    ? CupertinoIcons.pause_fill
                    : CupertinoIcons.play_fill,
                size: compact ? 22 : 26,
              ),
      ),
    );
  });
}

/// 拖动期间仅预览，松手后向播放器提交一次跳转。
class MusicPlayerProgress extends StatefulWidget {
  const MusicPlayerProgress({super.key, required this.controller});
  final MusicPlayerController controller;

  @override
  State<MusicPlayerProgress> createState() => _MusicPlayerProgressState();
}

class _MusicPlayerProgressState extends State<MusicPlayerProgress> {
  double? _preview;
  String? _dragTrackUid;

  @override
  Widget build(BuildContext context) => Obx(() {
    final controller = widget.controller;
    final uid = controller.currentTrack?.uid;
    final preparing = controller.isPreparingTrack;
    final enabled = controller.canSeek;
    final preview = _dragTrackUid == uid && enabled ? _preview : null;
    final progress = preparing || !enabled
        ? 0.0
        : (preview ?? controller.progressPercent).clamp(0.0, 1.0);
    final time = preview != null
        ? LrcParser.formatTime(
            controller.duration.inMilliseconds * preview / 1000,
          )
        : preparing || !enabled
        ? '00:00'
        : controller.positionText;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 2,
            activeTrackColor: MusicPlayerColors.primary,
            inactiveTrackColor: Colors.white24,
            disabledActiveTrackColor: Colors.white24,
            disabledInactiveTrackColor: Colors.white24,
            thumbColor: MusicPlayerColors.primary,
            thumbShape: const RoundSliderThumbShape(
              enabledThumbRadius: 4,
              disabledThumbRadius: 0,
            ),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            trackShape: const RectangularSliderTrackShape(),
          ),
          child: SizedBox(
            height: 32,
            child: Slider(
              key: const ValueKey('player-progress'),
              semanticFormatterCallback: (value) => LrcParser.formatTime(
                controller.duration.inMilliseconds * value / 1000,
              ),
              value: progress,
              onChangeStart: enabled
                  ? (value) => setState(() {
                      _dragTrackUid = uid;
                      _preview = value;
                    })
                  : null,
              onChanged: enabled
                  ? (value) => setState(() => _preview = value)
                  : null,
              onChangeEnd: enabled
                  ? (value) async {
                      final targetUid = _dragTrackUid;
                      setState(() {
                        _preview = null;
                        _dragTrackUid = null;
                      });
                      if (targetUid == controller.currentTrack?.uid &&
                          controller.canSeek) {
                        await controller.seekToPercent(value);
                      }
                    }
                  : null,
            ),
          ),
        ),
        Row(
          children: [
            Text(
              time,
              style: const TextStyle(
                fontSize: 11,
                color: MusicPlayerColors.secondary,
              ),
            ),
            const Spacer(),
            Text(
              preparing || !enabled ? '00:00' : controller.durationText,
              style: const TextStyle(
                fontSize: 11,
                color: MusicPlayerColors.secondary,
              ),
            ),
          ],
        ),
      ],
    );
  });
}
