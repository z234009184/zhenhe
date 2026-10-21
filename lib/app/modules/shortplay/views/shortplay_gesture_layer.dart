import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/shortplay_interaction_controller.dart';
import '../controllers/shortplay_playback_settings_controller.dart';

class ShortplayGestureLayer extends StatelessWidget {
  const ShortplayGestureLayer({
    super.key,
    required this.interactions,
    required this.settings,
    required this.enabled,
    required this.child,
  });
  final ShortplayInteractionController interactions;
  final ShortplayPlaybackSettingsController settings;
  final bool enabled;
  final Widget child;
  String _time(int ms) {
    final seconds = ms ~/ 1000;
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final c = interactions;
      return Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onLongPressStart: enabled
                ? (_) => unawaited(settings.beginTemporarySpeed())
                : null,
            onLongPressEnd: (_) => unawaited(settings.endTemporarySpeed()),
            onLongPressCancel: () => unawaited(settings.endTemporarySpeed()),
            onHorizontalDragStart: enabled
                ? (_) => c.beginSeek(bounds.maxWidth)
                : null,
            onHorizontalDragUpdate: enabled
                ? (details) => c.updateSeek(details.delta.dx)
                : null,
            onHorizontalDragEnd: enabled
                ? (_) => unawaited(c.finishSeek())
                : null,
            onHorizontalDragCancel: c.endGesture,
            child: child,
          ),
          IgnorePointer(
            child: Center(
              child: Obx(() {
                final seek = c.seekPreviewMs.value, kind = c.levelKind.value;
                final notice = c.notice.value;
                if (settings.temporarySpeed.value) {
                  return const SizedBox.shrink();
                }
                if (seek == null && kind == null && notice.isEmpty) {
                  return const SizedBox.shrink();
                }
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: .64),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        seek != null
                            ? Icons.fast_forward_rounded
                            : kind == '亮度'
                            ? Icons.brightness_6_rounded
                            : kind == '音量'
                            ? Icons.volume_up_rounded
                            : Icons.info_outline_rounded,
                        color: Colors.white70,
                        size: 26,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        seek != null
                            ? _time(seek)
                            : kind != null
                            ? '$kind ${(c.levelValue.value * 100).round()}%'
                            : notice,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 14,
            left: 16,
            right: 16,
            child: IgnorePointer(
              child: Obx(
                () => settings.temporarySpeed.value
                    ? Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: .56),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            '2 倍速播放',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ),
        ],
      );
    },
  );
}
