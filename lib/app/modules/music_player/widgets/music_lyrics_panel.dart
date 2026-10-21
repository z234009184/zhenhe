import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/music_player_controller.dart';
import '../models/lyric_model.dart';
import 'music_player_controls.dart';

/// 按真实文本高度定位，长行与系统字体缩放不会被固定行高裁切。
class MusicLyricsPanel extends StatefulWidget {
  const MusicLyricsPanel({
    super.key,
    required this.controller,
    this.topAligned = false,
  });

  /// 全屏歌词从顶部阅读，宽屏并排歌词仍在中部跟随。
  final bool topAligned;
  final MusicPlayerController controller;

  @override
  State<MusicLyricsPanel> createState() => _MusicLyricsPanelState();
}

class _MusicLyricsPanelState extends State<MusicLyricsPanel> {
  final _scrollController = ScrollController();
  List<LyricLine> _measuredLines = [];
  List<double> _heights = [];
  List<double> _offsets = [];
  bool? _topAligned;
  double? _width;
  double? _viewport;
  TextScaler? _scaler;
  TextDirection? _direction;
  int _lastIndex = -2;
  bool _scheduled = false;
  static const _style = TextStyle(
    fontSize: 24,
    height: 1.6,
    fontWeight: FontWeight.w700,
  );

  MusicPlayerController get controller => widget.controller;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _measure(
    List<LyricLine> lines,
    double width,
    double viewport,
    TextScaler scaler,
    TextDirection direction,
  ) {
    if (_topAligned == widget.topAligned &&
        _width == width &&
        _viewport == viewport &&
        _scaler == scaler &&
        _direction == direction &&
        _measuredLines.length == lines.length &&
        List.generate(
          lines.length,
          (i) => identical(lines[i], _measuredLines[i]),
        ).every((same) => same)) {
      return;
    }
    _topAligned = widget.topAligned;
    _width = width;
    _viewport = viewport;
    _scaler = scaler;
    _direction = direction;
    _measuredLines = List.of(lines);
    _heights = [];
    _offsets = [];
    double offset = 0;
    for (final line in lines) {
      final painter = TextPainter(
        text: TextSpan(text: line.text, style: _style),
        textDirection: direction,
        textScaler: scaler,
      )..layout(maxWidth: width);
      _offsets.add(offset);
      final height = painter.height + 32;
      _heights.add(height);
      offset += height;
      painter.dispose();
    }
    _lastIndex = -2;
  }

  void _followCurrentLine(int index, bool reduceMotion) {
    if (controller.isManualScrolling.value ||
        _lastIndex == index ||
        _scheduled) {
      return;
    }
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted ||
          !_scrollController.hasClients ||
          controller.isManualScrolling.value ||
          _offsets.isEmpty) {
        return;
      }
      final target = controller.currentLyricIndex.value.clamp(
        0,
        _offsets.length - 1,
      );
      final position = _scrollController.position;
      // 全屏将当前行起点移到顶部留白处；双栏仍将行中心对齐中部。
      final offset =
          (_offsets[target] + (widget.topAligned ? 0 : _heights[target] / 2))
              .clamp(0.0, position.maxScrollExtent);
      final animate = _lastIndex >= 0 && !reduceMotion;
      _lastIndex = target;
      if (animate) {
        _scrollController.animateTo(
          offset,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      } else {
        _scrollController.jumpTo(offset);
      }
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      return Obx(() {
        final lines = controller.lyrics;
        if (lines.isEmpty) {
          return Center(
            child: Text(
              controller.isPreparingTrack ? '正在加载歌词…' : '暂无歌词',
              style: const TextStyle(
                color: MusicPlayerColors.secondary,
                fontSize: 16,
              ),
            ),
          );
        }
        final manual = controller.isManualScrolling.value;
        final active = controller.currentLyricIndex.value;
        _measure(
          lines,
          (constraints.maxWidth - 40).clamp(1, double.infinity),
          constraints.maxHeight,
          MediaQuery.textScalerOf(context),
          Directionality.of(context),
        );
        if (!manual) {
          _followCurrentLine(
            active.clamp(0, lines.length - 1),
            MediaQuery.disableAnimationsOf(context),
          );
        }
        final highContrast = MediaQuery.highContrastOf(context);
        return ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: highContrast
                ? [Colors.white, Colors.white]
                : [
                    widget.topAligned ? Colors.white : Colors.transparent,
                    Colors.white,
                    Colors.white,
                    Colors.transparent,
                  ],
            stops: highContrast ? [0, 1] : [0, 0.08, 0.91, 1],
          ).createShader(bounds),
          child: Listener(
            onPointerSignal: (_) {
              _lastIndex = -2;
              controller.startManualScroll();
              controller.endManualScroll();
            },
            child: NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification is ScrollStartNotification &&
                    notification.dragDetails != null) {
                  _lastIndex = -2;
                  controller.startManualScroll();
                } else if (notification is ScrollEndNotification &&
                    controller.isManualScrolling.value) {
                  controller.endManualScroll();
                }
                return false;
              },
              child: ListView.builder(
                key: const ValueKey('lyrics-list'),
                controller: _scrollController,
                padding: widget.topAligned
                    ? EdgeInsets.fromLTRB(
                        20,
                        8,
                        20,
                        // 只在列表末尾补齐空间，末行也能靠上，不在开头留半屏。
                        (constraints.maxHeight - _heights.last - 8).clamp(
                          0.0,
                          double.infinity,
                        ),
                      )
                    : EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: constraints.maxHeight / 2,
                      ),
                itemCount: lines.length,
                itemExtentBuilder: (index, dimensions) => _heights[index],
                itemBuilder: (context, index) => Semantics(
                  button: true,
                  selected: index == active,
                  label: '跳转到歌词：${lines[index].text}',
                  child: InkWell(
                    onTap: controller.canSeek
                        ? () => controller.seekToLyric(index)
                        : null,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        lines[index].text,
                        style: _style.copyWith(
                          color: index == active
                              ? MusicPlayerColors.primary
                              : highContrast
                              ? MusicPlayerColors.secondary
                              : const Color(0xFF85858F),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      });
    },
  );
}
