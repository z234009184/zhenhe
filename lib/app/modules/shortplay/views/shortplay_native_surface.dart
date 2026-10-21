import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/shortplay_playback_controller.dart';
import 'shortplay_loading_indicator.dart';

class ShortplayNativeSurface extends StatefulWidget {
  const ShortplayNativeSurface({
    super.key,
    required this.controller,
    required this.onStop,
    this.showDiagnostics = true,
  });
  final ShortplayPlaybackController controller;
  final Future<void> Function() onStop;
  final bool showDiagnostics;
  @override
  State<ShortplayNativeSurface> createState() => _ShortplayNativeSurfaceState();
}

class _ShortplayNativeSurfaceState extends State<ShortplayNativeSurface> {
  double? _drag;
  void _operation(Future<void> future) {
    future.catchError((Object error) {
      widget.controller.message.value = '播放操作失败，请重试';
    });
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final c = widget.controller;
    final id = c.textureId.value;
    final duration = c.durationMs.value;
    final enabled = c.firstFrame.value && !c.isBusy.value;
    return Column(
      children: [
        const SizedBox(height: 12),
        if (id != null || c.isBusy.value)
          SizedBox(
            height: 360,
            child: Center(
              child: AspectRatio(
                aspectRatio: c.aspectRatio.value,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const ColoredBox(color: Colors.black),
                    if (id != null) Texture(textureId: id),
                    if (!c.firstFrame.value || c.buffering.value)
                      const ColoredBox(
                        color: Colors.black54,
                        child: Center(
                          child: ShortplayLoadingIndicator(
                            label: '等待视频画面',
                            color: Colors.white70,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        if (c.message.value.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(c.message.value, textAlign: TextAlign.center),
          ),
        if (id != null) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: c.playing.value ? '暂停' : '继续播放',
                onPressed: enabled
                    ? () => _operation(c.playing.value ? c.pause() : c.play())
                    : null,
                icon: Icon(c.playing.value ? Icons.pause : Icons.play_arrow),
              ),
              Text('${(c.positionMs.value ~/ 1000)} / ${duration ~/ 1000} 秒'),
            ],
          ),
          Slider(
            value: (_drag ?? c.positionMs.value.toDouble()).clamp(
              0,
              duration <= 0 ? 1 : duration.toDouble(),
            ),
            max: duration <= 0 ? 1 : duration.toDouble(),
            semanticFormatterCallback: (v) => '播放进度 ${v ~/ 1000} 秒',
            onChanged: enabled && duration > 0
                ? (v) => setState(() => _drag = v)
                : null,
            onChangeEnd: enabled && duration > 0
                ? (v) {
                    setState(() => _drag = null);
                    _operation(c.seek(Duration(milliseconds: v.round())));
                  }
                : null,
          ),
        ],
        if (c.hasSession)
          TextButton.icon(
            onPressed: () => _operation(widget.onStop()),
            icon: const Icon(Icons.stop),
            label: const Text('停止播放并释放'),
          ),
        if (widget.showDiagnostics)
          ExpansionTile(
            title: const Text('原生资源统计'),
            children: [
              for (final entry in c.resourceStats.entries)
                Text('${entry.key}：${entry.value}'),
              TextButton(
                onPressed: () => _operation(c.refreshResourceStats()),
                child: const Text('刷新资源统计'),
              ),
            ],
          ),
      ],
    );
  });
}
