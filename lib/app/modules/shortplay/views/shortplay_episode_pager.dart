import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/shortplay_player_route_controller.dart';
import '../models/shortplay_player_layout.dart';

/// 分页负责拖动和吸附；当前表面跟随所属页，下一页可展示静音预备首帧。
class ShortplayEpisodePager extends StatefulWidget {
  const ShortplayEpisodePager({
    super.key,
    required this.controller,
    required this.layout,
    required this.enabled,
    required this.video,
    required this.overlay,
    required this.metadata,
    required this.onTap,
    required this.onBoundary,
  });
  final ShortplayPlayerRouteController controller;
  final ShortplayPlayerLayout layout;
  final bool enabled;
  final Widget video, overlay, metadata;
  final VoidCallback onTap;
  final ValueChanged<String> onBoundary;

  @override
  State<ShortplayEpisodePager> createState() => _ShortplayEpisodePagerState();
}

class _ShortplayEpisodePagerState extends State<ShortplayEpisodePager> {
  late final PageController _pages;
  late final Worker _selection;
  late final ShortplayAutoPageAdvance _autoAdvance = _advanceToPage;
  bool _selectingFromPage = false;
  bool _aligningPage = false;
  bool Function()? _automaticCurrent;
  Future<void>? _pageSelection;
  int? _pageSelectionIndex;
  int get _selected => widget.controller.selectedEpisodeIndex;

  @override
  void initState() {
    super.initState();
    _pages = PageController(initialPage: _selected < 0 ? 0 : _selected);
    widget.controller.attachEpisodePager(_autoAdvance);
    _selection = ever(widget.controller.selectedEpisode, (_) {
      if (!_selectingFromPage &&
          _selected >= 0 &&
          _selected != _pageSelectionIndex) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _pages.hasClients && _selected >= 0) {
            _jumpToPage(_selected);
          }
        });
      }
    });
  }

  void _jumpToPage(int index) {
    // jumpTo 会同步结束旧滚动；对齐期间不能再次按旧页位置触发切集。
    _aligningPage = true;
    try {
      _pages.jumpToPage(index);
    } finally {
      _aligningPage = false;
    }
    widget.controller.interactions.setPaging(false);
  }

  Future<bool> _advanceToPage(int index, bool Function() isCurrent) async {
    if (!mounted || !widget.enabled || !_pages.hasClients) return false;
    _automaticCurrent = isCurrent;
    try {
      if (MediaQuery.disableAnimationsOf(context)) {
        _jumpToPage(index);
      } else {
        await _pages.animateToPage(
          index,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
      }
      if (!mounted) return true;
      if (!widget.enabled && isCurrent()) return false;
      await _settled();
      return true;
    } finally {
      _automaticCurrent = null;
    }
  }

  @override
  void didUpdateWidget(ShortplayEpisodePager oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 选集打开时先停住翻页，再缩放；面板滚动不会改变播放目标。
    if (oldWidget.enabled &&
        !widget.enabled &&
        _pages.hasClients &&
        _selected >= 0) {
      _jumpToPage(_selected);
    }
  }

  Future<void> _settled() async {
    if (!widget.enabled || !_pages.hasClients) return;
    final index = (_pages.page ?? 0).round();
    if (index == _selected || index >= widget.controller.episodes.length) {
      return;
    }
    if (_pageSelectionIndex == index && _pageSelection != null) {
      await _pageSelection;
      return;
    }
    if (_automaticCurrent != null && !_automaticCurrent!()) {
      _jumpToPage(_selected);
      return;
    }
    if (!widget.controller.canPlayEpisode(index)) {
      widget.onBoundary('本集尚未缓存，联网后可继续播放');
      _pages.animateToPage(
        _selected,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
      return;
    }
    _selectingFromPage = true;
    final switching = widget.controller.selectEpisode(index);
    _selectingFromPage = false;
    _pageSelectionIndex = index;
    _pageSelection = switching;
    try {
      await switching;
    } finally {
      if (identical(_pageSelection, switching)) {
        _pageSelection = null;
        _pageSelectionIndex = null;
      }
    }
  }

  bool _onScroll(ScrollNotification notification) {
    if (_aligningPage || notification.depth != 0) return false;
    if (!widget.enabled) {
      if (notification is ScrollEndNotification) {
        widget.controller.interactions.setPaging(false);
      }
      return false;
    }
    if (notification is ScrollStartNotification) {
      widget.controller.interactions.setPaging(true);
    }
    if (notification is ScrollEndNotification) {
      unawaited(_settled());
      widget.controller.interactions.setPaging(false);
    } else if (notification is OverscrollNotification &&
        notification.dragDetails != null) {
      widget.onBoundary(notification.overscroll < 0 ? '已经是第一集' : '已经是最后一集');
    }
    return false;
  }

  @override
  void dispose() {
    widget.controller.detachEpisodePager(_autoAdvance);
    _selection.dispose();
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final episodes = widget.controller.episodes;
    final count = episodes.length;
    final selected = _selected >= 0
        ? _selected
        : (_pages.hasClients && _pages.position.hasContentDimensions
                  ? _pages.page ?? _pages.initialPage.toDouble()
                  : _pages.initialPage.toDouble())
              .round();
    final ownerId = widget.controller.playback.value?.renderEpisodeId.value;
    final owner = ownerId == null
        ? selected
        : episodes.indexWhere((episode) => episode.videoId == ownerId);
    final renderIndex = owner < 0 ? selected : owner;
    final prepared = widget.controller.prepared.preview.value;
    final preparedId = prepared?.renderEpisodeId.value;
    final preparedTexture = prepared?.firstFrame.value == true
        ? prepared?.textureId.value
        : null;
    final preparedAspect = prepared?.aspectRatio.value ?? 9 / 16;
    final viewport = widget.layout.viewport;
    final frame = widget.layout.video.shift(-viewport.topLeft);
    final pager = NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: GestureDetector(
        key: const ValueKey('shortplay-video-gesture'),
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: PageView.builder(
          controller: _pages,
          scrollDirection: Axis.vertical,
          physics: widget.enabled && count > 0
              ? const ClampingScrollPhysics()
              : const NeverScrollableScrollPhysics(),
          itemCount: count == 0 ? 1 : count,
          itemBuilder: (context, index) => Stack(
            key: ValueKey('shortplay-page-$index'),
            fit: StackFit.expand,
            children: [
              // 旧会话清理完会暂时清空 ownerId；此时目标预备纹理仍须留在页上。
              if (index != renderIndex ||
                  preparedTexture != null &&
                      episodes[index].videoId == preparedId) ...[
                const ColoredBox(color: Colors.black),
                if (preparedTexture != null &&
                    episodes[index].videoId == preparedId)
                  Positioned.fill(
                    child: ClipRect(
                      child: FittedBox(
                        fit: widget.layout.landscape || preparedAspect >= 1
                            ? BoxFit.contain
                            : BoxFit.cover,
                        child: SizedBox(
                          width: preparedAspect,
                          height: 1,
                          child: Texture(
                            key: const ValueKey('shortplay-prepared-frame'),
                            textureId: preparedTexture,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (preparedTexture == null ||
                    episodes[index].videoId != preparedId)
                  Center(
                    child: Text(
                      '第 ${index + 1} 集',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
              ],
              // 旧画面留在旧页，切集/退出失败及重试操作始终在可视目标页。
              if (index == selected) ...[
                Positioned.fromRect(rect: frame, child: widget.overlay),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: widget.metadata,
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return AnimatedBuilder(
      animation: _pages,
      child: pager,
      builder: (context, child) {
        final page = _pages.hasClients && _pages.position.hasContentDimensions
            ? _pages.page ?? _pages.initialPage.toDouble()
            : _pages.initialPage.toDouble();
        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned.fromRect(
              rect: frame.shift(
                Offset(0, (renderIndex - page) * viewport.height),
              ),
              child: IgnorePointer(
                child: SizedBox(
                  key: const ValueKey('shortplay-video-frame'),
                  child: widget.video,
                ),
              ),
            ),
            Positioned.fill(child: child!),
          ],
        );
      },
    );
  });
}
