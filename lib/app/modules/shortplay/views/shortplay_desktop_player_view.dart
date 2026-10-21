import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:window_manager/window_manager.dart';
import '../../../common/liquid_glass_widget.dart';
import '../../../services/shortplay/shortplay_desktop_fullscreen.dart';
import '../../../services/shortplay/shortplay_features.dart';
import '../../../services/shortplay/shortplay_library_service.dart';
import '../controllers/shortplay_player_route_controller.dart';
import 'shortplay_episode_panel.dart';
import 'shortplay_danmaku_layer.dart';
import 'shortplay_loading_indicator.dart';

class ShortplayDesktopPlayerView extends StatefulWidget {
  const ShortplayDesktopPlayerView({
    super.key,
    required this.controller,
    this.fullscreen,
  });
  final ShortplayPlayerRouteController controller;
  final ShortplayDesktopFullscreen? fullscreen;
  @override
  State<ShortplayDesktopPlayerView> createState() =>
      _ShortplayDesktopPlayerViewState();
}

class _ShortplayDesktopPlayerViewState extends State<ShortplayDesktopPlayerView>
    with WindowListener {
  ShortplayPlayerRouteController get c => widget.controller;
  late final _window = widget.fullscreen ?? ShortplayDesktopFullscreen();
  final _focus = FocusNode();
  bool _leaving = false,
      _canPop = false,
      _changingWindow = false,
      _episodes = false;
  String _notice = '';
  double? _seek;
  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    unawaited(_syncFullscreen());
  }

  Future<void> _syncFullscreen() async {
    try {
      await _window.synchronize();
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => _notice = '窗口状态读取失败，请重试全屏');
    }
  }

  @override
  void onWindowEnterFullScreen() => unawaited(_syncFullscreen());
  @override
  void onWindowLeaveFullScreen() => unawaited(_syncFullscreen());
  Future<void> _operation(Future<void> Function() action) async {
    if (_leaving) return;
    try {
      await action();
    } catch (_) {
      if (mounted) setState(() => _notice = '操作失败，请重试');
    }
  }

  Future<void> _toggle() async {
    final player = c.playback.value;
    if (player == null || !player.firstFrame.value || player.isBusy.value) {
      return;
    }
    c.settings.resumeManually();
    await (player.playing.value ? player.pause() : player.play());
  }

  Future<void> _fullscreen() async {
    if (_changingWindow || _leaving) return;
    setState(() => _changingWindow = true);
    try {
      await _window.synchronize();
      await _window.set(!_window.fullscreen);
    } catch (_) {
      _notice = '全屏切换失败，请重试';
    } finally {
      if (mounted) setState(() => _changingWindow = false);
    }
  }

  Future<void> _back() async {
    if (_episodes) {
      setState(() => _episodes = false);
      return;
    }
    if (_window.fullscreen) {
      await _fullscreen();
      return;
    }
    await _leave();
  }

  Future<void> _leave() async {
    if (_leaving) return;
    setState(() {
      _leaving = true;
      _notice = '';
    });
    try {
      await c.close();
      await _window.restore();
      if (!mounted) return;
      setState(() => _canPop = true);
      await WidgetsBinding.instance.endOfFrame;
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (mounted) setState(() => _notice = '退出清理失败，请重试返回');
    } finally {
      if (mounted) setState(() => _leaving = false);
    }
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (_leaving ||
        event is! KeyDownEvent ||
        ModalRoute.of(context)?.isCurrent != true) {
      return KeyEventResult.ignored;
    }
    final input = FocusManager.instance.primaryFocus?.context;
    if (input?.widget is EditableText ||
        input?.findAncestorWidgetOfExactType<EditableText>() != null) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      unawaited(_back());
      return KeyEventResult.handled;
    }
    if (_episodes) return KeyEventResult.ignored;
    if (HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final player = c.playback.value;
    if (key == LogicalKeyboardKey.keyF) {
      unawaited(_fullscreen());
      return KeyEventResult.handled;
    }
    if (player == null || !player.firstFrame.value || player.isBusy.value) {
      return KeyEventResult.ignored;
    }
    Future<void> Function()? action;
    if (key == LogicalKeyboardKey.space) action = _toggle;
    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight) {
      action = () => player.seek(
        Duration(
          milliseconds:
              player.positionMs.value +
              (key == LogicalKeyboardKey.arrowLeft ? -5000 : 5000),
        ),
      );
    }
    if (key == LogicalKeyboardKey.arrowUp) action = c.previousEpisode;
    if (key == LogicalKeyboardKey.arrowDown) action = c.nextEpisode;
    if (key == LogicalKeyboardKey.keyM) action = player.toggleMuted;
    if (action == null) return KeyEventResult.ignored;
    unawaited(_operation(action));
    return KeyEventResult.handled;
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    _focus.dispose();
    // 非返回键导致的路由移除也必须恢复窗口；正常路径已经 await 完成。
    unawaited(_window.restore().catchError((Object _) {}));
    super.dispose();
  }

  String _time(int ms) =>
      '${ms ~/ 60000}:${((ms ~/ 1000) % 60).toString().padLeft(2, '0')}';
  Widget _button(
    String tooltip,
    IconData icon,
    VoidCallback? action, {
    Key? key,
  }) => IconButton(
    key: key,
    tooltip: tooltip,
    onPressed: action,
    icon: Icon(icon),
    color: Colors.white,
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _canPop,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) unawaited(_back());
    },
    child: Focus(
      autofocus: true,
      focusNode: _focus,
      onKeyEvent: _key,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, bounds) {
              final side = bounds.maxWidth >= 960 && !_window.fullscreen;
              return Stack(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            SizedBox(
                              height: 56,
                              child: Row(
                                children: [
                                  const SizedBox(width: 8),
                                  LiquidGlassButton(
                                    isNavigationAction: true,
                                    icon: Icons.arrow_back,
                                    iconColor: Colors.white,
                                    semanticLabel: '返回',
                                    onTap: () => unawaited(_back()),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Obx(
                                      () => Text(
                                        '${c.selectedSeries.value?.title ?? c.seriesToPlay?.title ?? '短剧'}${c.selectedEpisodeIndex < 0 ? '' : ' · 第${c.selectedEpisodeIndex + 1}集'}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (!side)
                                    _button(
                                      '选集',
                                      Icons.playlist_play,
                                      _leaving
                                          ? null
                                          : () => setState(
                                              () => _episodes = !_episodes,
                                            ),
                                    ),
                                  _button(
                                    _window.fullscreen ? '退出全屏 (F)' : '全屏 (F)',
                                    _window.fullscreen
                                        ? Icons.fullscreen_exit
                                        : Icons.fullscreen,
                                    _changingWindow || _leaving
                                        ? null
                                        : () => unawaited(_fullscreen()),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: Obx(() {
                                final p = c.playback.value;
                                final surface = p?.renderSurface.value;
                                final texture = p?.textureId.value;
                                final error = c.openError.value.isNotEmpty
                                    ? c.openError.value
                                    : p?.message.value ?? '';
                                final busy =
                                    c.opening.value ||
                                    c.isSwitchingEpisode.value ||
                                    (p?.isBusy.value ?? false);
                                final comments = c.danmaku.comments.toList();
                                return GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    _focus.requestFocus();
                                    unawaited(_operation(_toggle));
                                  },
                                  onDoubleTap: () => unawaited(_fullscreen()),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Center(
                                        child: AspectRatio(
                                          aspectRatio:
                                              p?.aspectRatio.value ?? 9 / 16,
                                          child: surface?.video != null
                                              ? Video(
                                                  key: ObjectKey(
                                                    surface!.video,
                                                  ),
                                                  controller: surface.video!,
                                                  fit: BoxFit.contain,
                                                  controls: NoVideoControls,
                                                )
                                              : texture != null
                                              ? Texture(textureId: texture)
                                              : const SizedBox.shrink(),
                                        ),
                                      ),
                                      if (p != null &&
                                          p.firstFrame.value &&
                                          !busy &&
                                          error.isEmpty &&
                                          c.danmaku.enabled.value &&
                                          comments.isNotEmpty)
                                        Positioned(
                                          left: 0,
                                          right: 0,
                                          top: 8,
                                          height: 130,
                                          child: IgnorePointer(
                                            child: ShortplayDanmakuLayer(
                                              player: p,
                                              comments: comments,
                                            ),
                                          ),
                                        ),
                                      if (busy || (p?.buffering.value ?? false))
                                        const Center(
                                          child: ShortplayLoadingIndicator(
                                            label: '正在准备播放',
                                            color: Colors.white70,
                                          ),
                                        ),
                                      if (!busy && error.isNotEmpty)
                                        Center(
                                          child: SingleChildScrollView(
                                            child: Padding(
                                              padding: const EdgeInsets.all(24),
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    error,
                                                    textAlign: TextAlign.center,
                                                    style: const TextStyle(
                                                      color: Colors.white70,
                                                    ),
                                                  ),
                                                  TextButton(
                                                    onPressed: _leaving
                                                        ? null
                                                        : () => unawaited(
                                                            _operation(
                                                              c.selectedEpisodeIndex >=
                                                                      0
                                                                  ? c.retrySelectedEpisode
                                                                  : c.open,
                                                            ),
                                                          ),
                                                    child: const Text('重新播放'),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              }),
                            ),
                            Obx(() => _controls()),
                            if (_notice.isNotEmpty)
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _notice,
                                      style: const TextStyle(
                                        color: Colors.orange,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () => unawaited(_leave()),
                                    child: const Text('重试返回'),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                      if (side)
                        SizedBox(
                          key: const ValueKey('shortplay-desktop-sidebar'),
                          width: 320,
                          child: ShortplayEpisodePanel(
                            controller: c,
                            landscape: true,
                            persistent: true,
                            onClose: () {},
                            onSelect: (i) =>
                                _operation(() => c.selectEpisode(i)),
                          ),
                        ),
                    ],
                  ),
                  if (_episodes) ...[
                    Positioned.fill(
                      child: GestureDetector(
                        onTap: () => setState(() => _episodes = false),
                        child: const ColoredBox(color: Colors.black54),
                      ),
                    ),
                    Positioned(
                      top: 0,
                      right: 0,
                      bottom: 0,
                      width: math.min(360, bounds.maxWidth),
                      child: ShortplayEpisodePanel(
                        controller: c,
                        landscape: true,
                        onClose: () => setState(() => _episodes = false),
                        onSelect: (i) async {
                          setState(() => _episodes = false);
                          await _operation(() => c.selectEpisode(i));
                        },
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    ),
  );

  Widget _controls() {
    final p = c.playback.value;
    final ready =
        !_leaving &&
        (p?.firstFrame.value ?? false) &&
        !(p?.isBusy.value ?? true) &&
        !c.isSwitchingEpisode.value;
    final duration = p?.durationMs.value ?? 0;
    final position = p?.positionMs.value ?? 0;
    final definitions = c.settings.definitions;
    return Theme(
      data: Theme.of(context).copyWith(
        brightness: Brightness.dark,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      child: ColoredBox(
        color: const Color(0xff161616),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Text(
                    _time(position),
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  Expanded(
                    child: Slider(
                      key: const ValueKey('shortplay-desktop-progress'),
                      value: (_seek ?? position.toDouble()).clamp(
                        0,
                        math.max(1, duration).toDouble(),
                      ),
                      max: math.max(1, duration).toDouble(),
                      semanticFormatterCallback: (v) =>
                          '播放进度 ${_time(v.round())}',
                      onChanged: ready && duration > 0
                          ? (v) => setState(() => _seek = v)
                          : null,
                      onChangeEnd: ready
                          ? (v) {
                              setState(() => _seek = null);
                              unawaited(
                                _operation(
                                  () => p!.seek(
                                    Duration(milliseconds: v.round()),
                                  ),
                                ),
                              );
                            }
                          : null,
                    ),
                  ),
                  Text(
                    _time(duration),
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                children: [
                  _button(
                    '上一集 (↑)',
                    Icons.skip_previous,
                    ready && c.canSelectPrevious
                        ? () => unawaited(_operation(c.previousEpisode))
                        : null,
                  ),
                  _button(
                    p?.playing.value == true ? '暂停 (空格)' : '播放 (空格)',
                    p?.playing.value == true ? Icons.pause : Icons.play_arrow,
                    ready ? () => unawaited(_operation(_toggle)) : null,
                  ),
                  _button(
                    '下一集 (↓)',
                    Icons.skip_next,
                    ready && c.canSelectNext
                        ? () => unawaited(_operation(c.nextEpisode))
                        : null,
                  ),
                  _button(
                    '静音 (M)',
                    (p?.volume.value ?? 1) == 0
                        ? Icons.volume_off
                        : Icons.volume_up,
                    ready ? () => unawaited(_operation(p!.toggleMuted)) : null,
                  ),
                  SizedBox(
                    width: 100,
                    child: Slider(
                      value: p?.volume.value ?? 1,
                      semanticFormatterCallback: (v) =>
                          '音量 ${(v * 100).round()}%',
                      onChanged: ready
                          ? (v) => unawaited(_operation(() => p!.setVolume(v)))
                          : null,
                    ),
                  ),
                  PopupMenuButton<double>(
                    tooltip: '播放速度',
                    enabled: ready,
                    onSelected: (v) =>
                        unawaited(_operation(() => c.settings.setSpeed(v))),
                    itemBuilder: (_) => [
                      for (final v in ShortplayLibraryService.speeds)
                        PopupMenuItem(value: v, child: Text('$v 倍速')),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        '${c.settings.speed.value}×',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: '清晰度',
                    enabled:
                        ready &&
                        definitions.isNotEmpty &&
                        !c.settings.changingQuality.value,
                    onOpened: () =>
                        unawaited(_operation(c.refreshAvailableQualities)),
                    onSelected: (v) => unawaited(
                      _operation(() => c.settings.changeQuality(v)),
                    ),
                    itemBuilder: (_) => [
                      for (final v in definitions)
                        PopupMenuItem(value: v, child: Text(v)),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        c.settings.definition.isEmpty
                            ? '清晰度'
                            : c.settings.definition,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                  if (ShortplayFeatures.danmaku)
                    _button(
                      c.danmaku.enabled.value ? '关闭弹幕' : '开启弹幕',
                      c.danmaku.enabled.value
                          ? Icons.subtitles
                          : Icons.subtitles_off,
                      () => unawaited(
                        _operation(
                          () => c.danmaku.setEnabled(!c.danmaku.enabled.value),
                        ),
                      ),
                    ),
                ],
              ),
              if (c.settings.notice.value.isNotEmpty)
                Text(
                  c.settings.notice.value,
                  style: const TextStyle(color: Colors.orange),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
