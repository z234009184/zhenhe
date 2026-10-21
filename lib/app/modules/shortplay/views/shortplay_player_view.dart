import 'shortplay_desktop_player_view.dart';
import '../../../services/shortplay/shortplay_features.dart';
import '../../../services/shortplay/shortplay_platform_policy.dart';
import 'package:flutter/foundation.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../common/liquid_glass_widget.dart';
import '../../../data/shortplay/shortplay_models.dart';
import '../controllers/shortplay_player_route_controller.dart';
import '../models/shortplay_player_layout.dart';
import 'shortplay_episode_panel.dart';
import 'shortplay_episode_pager.dart';
import 'shortplay_gesture_layer.dart';
import 'shortplay_loading_indicator.dart';
import 'shortplay_player_controls.dart';
import 'shortplay_settings_panel.dart';
import 'shortplay_download_panel.dart';
import 'shortplay_danmaku_layer.dart';

class ShortplayPlayerView extends StatelessWidget {
  const ShortplayPlayerView({super.key});
  @override
  Widget build(BuildContext context) =>
      ShortplayPlatformPolicy.isDesktop(
        platform: defaultTargetPlatform,
        isWeb: kIsWeb,
      )
      ? ShortplayDesktopPlayerView(
          controller: Get.find<ShortplayPlayerRouteController>(),
        )
      : const _MobileShortplayPlayerView();
}

class _MobileShortplayPlayerView extends StatefulWidget {
  const _MobileShortplayPlayerView();
  @override
  State<_MobileShortplayPlayerView> createState() =>
      _ShortplayPlayerViewState();
}

class _ShortplayPlayerViewState extends State<_MobileShortplayPlayerView>
    with SingleTickerProviderStateMixin {
  final controller = Get.find<ShortplayPlayerRouteController>();
  late final _panelAnimation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );
  bool _canPop = false,
      _leaving = false,
      _panelOpen = false,
      _settingsPanel = false,
      _downloadPanel = false;
  String _exitError = '', _gestureHint = '';
  Timer? _hintTimer;
  ShortplaySeries? _downloadSeries;
  List<ShortplayEpisode> _downloadEpisodes = const [];
  List<String> _downloadDefinitions = const [];
  String _downloadDefinition = '';
  int _downloadIndex = 0;

  @override
  void dispose() {
    _hintTimer?.cancel();
    _panelAnimation.dispose();
    super.dispose();
  }

  void _openEpisodes() {
    if (_leaving || _exitError.isNotEmpty || controller.episodes.isEmpty) {
      return;
    }
    FocusScope.of(context).unfocus();
    controller.interactions.showControls(keep: true);
    controller.interactions.setPaging(false);
    setState(() {
      _panelOpen = true;
      _settingsPanel = false;
      _downloadPanel = false;
    });
    if (MediaQuery.disableAnimationsOf(context)) {
      _panelAnimation.value = 1;
    } else {
      _panelAnimation.forward();
    }
  }

  void _closeEpisodes() {
    FocusScope.of(context).unfocus();
    controller.interactions.showControls();
    setState(() => _panelOpen = false);
    if (MediaQuery.disableAnimationsOf(context)) {
      _panelAnimation.value = 0;
    } else {
      _panelAnimation.reverse();
    }
  }

  Future<void> _selectEpisode(int index) async {
    if (_leaving) return;
    _closeEpisodes();
    final player = controller.playback.value;
    if (controller.selectedEpisodeIndex == index &&
        (player?.firstFrame.value ?? false) &&
        !(player?.cleanupPending.value ?? false)) {
      return;
    }
    await controller.selectEpisode(index);
  }

  Future<void> _retry() async {
    if (_leaving) return;
    if (controller.selectedEpisodeIndex >= 0) {
      await controller.retrySelectedEpisode();
    } else {
      await controller.open();
    }
  }

  void _back() {
    if (_panelOpen || _panelAnimation.value > 0) {
      _closeEpisodes();
      return;
    }
    if (controller.interactions.isLandscape.value ||
        controller.interactions.changingOrientation.value) {
      unawaited(controller.interactions.setLandscape(false));
      return;
    }
    unawaited(_leave());
  }

  Future<void> _leave() async {
    if (_leaving || !mounted) return;
    setState(() {
      _leaving = true;
      _exitError = '';
    });
    try {
      await controller.close();
      if (!mounted) return;
      setState(() => _canPop = true);
      await WidgetsBinding.instance.endOfFrame;
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (mounted) setState(() => _exitError = '播放资源释放失败，请再次点击返回');
    } finally {
      if (mounted) setState(() => _leaving = false);
    }
  }

  void _hint(String message) {
    _hintTimer?.cancel();
    setState(() => _gestureHint = message);
    _hintTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _gestureHint = '');
    });
  }

  void _tapVideo() {
    if (_panelOpen || _panelAnimation.value > 0) {
      _closeEpisodes();
    } else if (ShortplayPlayerLayout.usesLandscapeLayout(
      MediaQuery.sizeOf(context),
    )) {
      controller.interactions.toggleControls();
    } else {
      controller.interactions.showControls();
      unawaited(_togglePlayback());
    }
  }

  Future<void> _togglePlayback() async {
    final player = controller.playback.value;
    if (_leaving ||
        _exitError.isNotEmpty ||
        _panelOpen ||
        player == null ||
        !player.firstFrame.value ||
        player.isBusy.value ||
        player.cleanupPending.value) {
      return;
    }
    try {
      if (player.playing.value) {
        await player.pause();
      } else {
        await player.play();
      }
      controller.interactions.showControls(keep: !player.playing.value);
    } catch (_) {
      if (mounted && !_leaving) player.message.value = '播放操作失败，请重试';
    }
  }

  Future<void> _showMenu() async {
    if (_leaving || _panelOpen) return;
    await controller.settings.endTemporarySpeed();
    if (!mounted || _leaving) return;
    unawaited(controller.refreshAvailableQualities());
    controller.interactions.showControls(keep: true);
    controller.interactions.setPaging(false);
    setState(() {
      _panelOpen = true;
      _settingsPanel = true;
      _downloadPanel = false;
    });
    if (MediaQuery.disableAnimationsOf(context)) {
      _panelAnimation.value = 1;
    } else {
      _panelAnimation.forward();
    }
  }

  void _settingsAction(String action) {
    if (_leaving) return;
    switch (action) {
      case 'cache':
        final source = controller.playback.value?.source.value;
        if (controller.cache == null ||
            controller.selectedSeries.value == null ||
            source == null ||
            source.definition.isEmpty ||
            source.definitions.isEmpty) {
          _hint('请等待本集解析完成');
          return;
        }
        setState(() {
          // 仅保留选择面板需要的元数据，不保留临时地址或密钥。
          _downloadSeries = controller.selectedSeries.value;
          _downloadEpisodes = List.unmodifiable(controller.episodes);
          _downloadDefinitions = List.unmodifiable(source.definitions);
          _downloadDefinition = source.definition;
          _downloadIndex = controller.selectedEpisodeIndex;
          _downloadPanel = true;
          _settingsPanel = false;
        });
        break;
      case 'episodes':
        _openEpisodes();
        break;
      case 'retry':
        _closeEpisodes();
        unawaited(_retry());
        break;
      case 'exit':
        _closeEpisodes();
        unawaited(_leave());
        break;
      default:
        _closeEpisodes();
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _canPop,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _back();
    },
    child: AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.black,
      ),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: LayoutBuilder(
          builder: (context, constraints) => Obx(() {
            final player = controller.playback.value;
            final aspect = player?.aspectRatio.value ?? 9 / 16;
            final media = MediaQuery.of(context);
            final danmaku = controller.danmaku;
            final comments = danmaku.comments.toList();
            final showDanmaku =
                ShortplayFeatures.danmaku &&
                danmaku.enabled.value &&
                comments.isNotEmpty &&
                player != null &&
                player.firstFrame.value &&
                !player.isBusy.value &&
                !player.cleanupPending.value &&
                !controller.isSwitchingEpisode.value &&
                player.renderEpisodeId.value ==
                    controller.selectedEpisode.value?.videoId &&
                !controller.interactions.gestureActive.value;
            final footerExtent = 70 + media.padding.bottom;
            final busy =
                controller.opening.value ||
                controller.isSwitchingEpisode.value ||
                (player?.isBusy.value ?? false);
            final hasError =
                _exitError.isNotEmpty ||
                controller.openError.value.isNotEmpty ||
                (!busy && (player?.message.value.isNotEmpty ?? false));
            final controlsVisible =
                !ShortplayPlayerLayout.usesLandscapeLayout(media.size) ||
                controller.interactions.controlsVisible.value && !hasError;
            final showFullscreenWatch =
                aspect.isFinite &&
                aspect > 1 &&
                !ShortplayPlayerLayout.usesLandscapeLayout(media.size) &&
                !controller.interactions.isLandscape.value &&
                !controller.interactions.changingOrientation.value &&
                !controller.interactions.gestureActive.value &&
                !busy &&
                !hasError &&
                !_leaving &&
                (player?.firstFrame.value ?? false) &&
                !(player?.cleanupPending.value ?? true);
            return AnimatedBuilder(
              animation: _panelAnimation,
              child: _PlayerTexture(controller: controller),
              builder: (context, video) {
                final progress = Curves.easeOutCubic.transform(
                  _panelAnimation.value,
                );
                final layout = ShortplayPlayerLayout.calculate(
                  size: constraints.biggest,
                  aspectRatio: aspect,
                  panelProgress: progress,
                  footerExtent: footerExtent,
                  topInset: media.padding.top,
                  landscapeLayout: ShortplayPlayerLayout.usesLandscapeLayout(
                    media.size,
                  ),
                  panelExtent: _settingsPanel
                      ? math.min(
                          media.size.height * .57,
                          math.max(
                            0,
                            constraints.maxHeight - media.padding.top - 112,
                          ),
                        )
                      : null,
                );
                return Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    if (_panelOpen)
                      Positioned.fill(
                        key: const ValueKey('shortplay-panel-dismiss-layer'),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _closeEpisodes,
                          child: const ColoredBox(color: Colors.transparent),
                        ),
                      ),
                    Positioned.fromRect(
                      key: const ValueKey('shortplay-video-placement'),
                      rect: layout.viewport,
                      child: ClipRRect(
                        key: const ValueKey('shortplay-video-viewport'),
                        borderRadius: BorderRadius.vertical(
                          bottom: Radius.circular(
                            layout.landscape ? 0 : 18 * (1 - progress),
                          ),
                        ),
                        child: ShortplayGestureLayer(
                          interactions: controller.interactions,
                          settings: controller.settings,
                          enabled:
                              progress == 0 &&
                              !_panelOpen &&
                              !_leaving &&
                              _exitError.isEmpty,
                          child: ShortplayEpisodePager(
                            controller: controller,
                            layout: layout,
                            enabled:
                                progress == 0 &&
                                !_panelOpen &&
                                !_leaving &&
                                _exitError.isEmpty,
                            video: video!,
                            overlay: _PlayerVideo(
                              controller: controller,
                              leaving: _leaving,
                              exitError: _exitError,
                              onRetry: _retry,
                              onExitRetry: _leave,
                              onTogglePlayback: _togglePlayback,
                              landscape: layout.landscape,
                              opacity: layout.landscape && !controlsVisible
                                  ? 0
                                  : (1 - progress * 2).clamp(0.0, 1.0),
                            ),
                            metadata: IgnorePointer(
                              child: AnimatedOpacity(
                                duration: const Duration(milliseconds: 180),
                                opacity: layout.landscape && !controlsVisible
                                    ? 0
                                    : (1 - progress * 2).clamp(0.0, 1.0),
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    bottom: layout.landscape ? footerExtent : 0,
                                  ),
                                  child: ShortplayVideoMetadata(
                                    controller: controller,
                                  ),
                                ),
                              ),
                            ),
                            onTap: _tapVideo,
                            onBoundary: _hint,
                          ),
                        ),
                      ),
                    ),
                    if (showFullscreenWatch && !_panelOpen && progress == 0)
                      Positioned(
                        left: layout.video.left,
                        width: layout.video.width,
                        top: layout.video.bottom + 12,
                        child: Center(
                          child: OutlinedButton.icon(
                            key: const ValueKey('shortplay-fullscreen-watch'),
                            onPressed: () => unawaited(
                              controller.interactions.setLandscape(true),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              textStyle: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                letterSpacing: .2,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              side: const BorderSide(color: Colors.white24),
                              minimumSize: const Size(44, 30),
                              tapTargetSize: MaterialTapTargetSize.padded,
                              shape: const StadiumBorder(),
                            ),
                            icon: const Icon(
                              Icons.fullscreen_rounded,
                              size: 16,
                            ),
                            label: const Text('全屏观看'),
                          ),
                        ),
                      ),
                    if (showDanmaku &&
                        !_panelOpen &&
                        progress == 0 &&
                        !_leaving)
                      Positioned.fromRect(
                        key: const ValueKey('shortplay-danmaku-placement'),
                        rect: layout.viewport,
                        child: Padding(
                          padding: EdgeInsets.only(top: media.padding.top + 68),
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: SizedBox(
                              height:
                                  MediaQuery.textScalerOf(
                                        context,
                                      ).scale(ShortplayDanmakuLayer.fontSize) *
                                      3 +
                                  30,
                              width: double.infinity,
                              child: ShortplayDanmakuLayer(
                                player: player,
                                comments: comments,
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      left: media.padding.left + 12,
                      top: media.padding.top + 6,
                      child: _leaving
                          ? const SizedBox(
                              width: 44,
                              height: 44,
                              child: Center(
                                child: ShortplayLoadingIndicator(
                                  label: '正在返回',
                                  color: Colors.white70,
                                ),
                              ),
                            )
                          : LiquidGlassButton(
                              isNavigationAction: true,
                              icon: Icons.arrow_back_ios_new,
                              iconColor: Colors.white,
                              semanticLabel: '返回短剧目录',
                              onTap: _back,
                            ),
                    ),
                    if (progress == 0 && controlsVisible)
                      Positioned(
                        right: media.padding.right + 12,
                        top: media.padding.top + 6,
                        child: LiquidGlassButton(
                          isNavigationAction: true,
                          icon: Icons.more_horiz_rounded,
                          iconColor: Colors.white,
                          semanticLabel: '播放菜单',
                          onTap: _showMenu,
                        ),
                      ),
                    if (!layout.landscape || !hasError)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: IgnorePointer(
                          ignoring:
                              _panelOpen ||
                              progress > 0 ||
                              _leaving ||
                              !controlsVisible,
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 180),
                            opacity: controlsVisible
                                ? (1 - progress * 2).clamp(0.0, 1.0)
                                : 0,
                            child: ShortplayPlayerControls(
                              controller: controller,
                              onEpisodes: _openEpisodes,
                              enabled: !_leaving && _exitError.isEmpty,
                              floating: layout.landscape,
                              onPlayback: () => unawaited(_togglePlayback()),
                            ),
                          ),
                        ),
                      ),
                    if (controller.settings.sleepStopped.value && !_leaving)
                      Center(
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: .7),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                '定时已结束',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                ),
                              ),
                              TextButton(
                                onPressed: _retry,
                                child: const Text('继续播放'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (_gestureHint.isNotEmpty && progress == 0)
                      Positioned(
                        left: 0,
                        right: 0,
                        top: media.padding.top + 64,
                        child: IgnorePointer(
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                _gestureHint,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (_panelOpen || progress > 0)
                      Positioned.fromRect(
                        rect: layout.panel,
                        child: SafeArea(
                          top: false,
                          bottom: !_settingsPanel && !_downloadPanel,
                          left: false,
                          right: layout.landscape,
                          child: _downloadPanel
                              ? ShortplayDownloadPanel(
                                  key: const ValueKey(
                                    'shortplay-download-panel',
                                  ),
                                  series: _downloadSeries!,
                                  episodes: _downloadEpisodes,
                                  currentIndex: _downloadIndex,
                                  definitions: _downloadDefinitions,
                                  definition: _downloadDefinition,
                                  cache: controller.cache!,
                                  landscape: layout.landscape,
                                  onClose: _closeEpisodes,
                                  onQueued: (count) {
                                    _closeEpisodes();
                                    _hint('已加入$count集缓存');
                                  },
                                )
                              : _settingsPanel
                              ? ShortplaySettingsPanel(
                                  key: const ValueKey(
                                    'shortplay-settings-panel',
                                  ),
                                  settings: controller.settings,
                                  mobilePrewarm: controller.mobilePrewarm.value,
                                  onMobilePrewarmChanged: controller.offlineOnly
                                      ? null
                                      : controller.setMobilePrewarm,
                                  danmaku: controller.danmaku,
                                  cacheLabel: controller.cache == null
                                      ? null
                                      : controller
                                            .cache!
                                            .notice
                                            .value
                                            .isNotEmpty
                                      ? controller.cache!.notice.value
                                      : '保存当前集，退出播放页仍可继续缓存',
                                  canCache:
                                      !controller.offlineOnly &&
                                      (controller
                                              .playback
                                              .value
                                              ?.firstFrame
                                              .value ??
                                          false) &&
                                      !(controller
                                              .playback
                                              .value
                                              ?.isBusy
                                              .value ??
                                          true),
                                  landscape: layout.landscape,
                                  onAction: _settingsAction,
                                )
                              : ShortplayEpisodePanel(
                                  key: const ValueKey(
                                    'shortplay-episode-panel',
                                  ),
                                  controller: controller,
                                  landscape: layout.landscape,
                                  onClose: _closeEpisodes,
                                  onSelect: _selectEpisode,
                                ),
                        ),
                      ),
                  ],
                );
              },
            );
          }),
        ),
      ),
    ),
  );
}

class _PlayerTexture extends StatelessWidget {
  const _PlayerTexture({required this.controller});
  final ShortplayPlayerRouteController controller;
  @override
  Widget build(BuildContext context) => Obx(() {
    final player = controller.playback.value;
    final texture = player?.textureId.value;
    final frame = player?.firstFrame.value ?? false;
    final cover = controller.seriesToPlay?.cover;
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Colors.black),
        if (!frame &&
            controller.opening.value &&
            cover != null &&
            !controller.offlineOnly)
          Opacity(
            opacity: .35,
            child: Image.network(
              cover.toString(),
              fit: BoxFit.cover,
              cacheWidth: 480,
              errorBuilder: (_, _, _) => const SizedBox(),
            ),
          ),
        if (texture != null && frame) Texture(textureId: texture),
      ],
    );
  });
}

class _PlayerVideo extends StatelessWidget {
  const _PlayerVideo({
    required this.controller,
    required this.leaving,
    required this.exitError,
    required this.onRetry,
    required this.onExitRetry,
    required this.onTogglePlayback,
    required this.opacity,
    required this.landscape,
  });
  final ShortplayPlayerRouteController controller;
  final bool leaving;
  final String exitError;
  final Future<void> Function() onRetry;
  final Future<void> Function() onExitRetry;
  final Future<void> Function() onTogglePlayback;
  final double opacity;
  final bool landscape;
  @override
  Widget build(BuildContext context) => Obx(() {
    final player = controller.playback.value;
    final busy =
        controller.opening.value ||
        controller.isSwitchingEpisode.value ||
        (player?.isBusy.value ?? false);
    final buffering = player?.buffering.value ?? false;
    final frame = player?.firstFrame.value ?? false;
    final selectedId = controller.selectedEpisode.value?.videoId;
    final prepared = controller.prepared.preview.value;
    final targetFrameReady =
        selectedId != null &&
        (player?.renderEpisodeId.value == selectedId && frame ||
            prepared?.renderEpisodeId.value == selectedId &&
                prepared?.firstFrame.value == true &&
                prepared?.textureId.value != null);
    final playerMessage = player?.message.value ?? '';
    final error = exitError.isNotEmpty
        ? exitError
        : controller.openError.value.isNotEmpty
        ? controller.openError.value
        : !busy
        ? playerMessage
        : '';
    return Stack(
      fit: StackFit.expand,
      children: [
        if (!landscape &&
            opacity > 0 &&
            player != null &&
            frame &&
            !player.playing.value &&
            !buffering &&
            !busy &&
            !player.cleanupPending.value)
          Center(
            child: Semantics(
              button: true,
              label: player.ended.value ? '重新播放本集' : '继续播放',
              onTap: onTogglePlayback,
              child: IgnorePointer(
                child: Tooltip(
                  message: player.ended.value ? '重新播放本集' : '继续播放',
                  child: Opacity(
                    opacity: opacity,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image.asset(
                            'assets/images/play_icon.png',
                            width: 72,
                            height: 72,
                            fit: BoxFit.contain,
                            excludeFromSemantics: true,
                          ),
                          if (player.ended.value)
                            const Text(
                              '播放结束 · 点击重播',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (landscape && opacity > 0 && player?.ended.value == true && !busy)
          const Center(
            child: Text(
              '播放结束',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ),
        if (!leaving &&
            exitError.isEmpty &&
            (busy && !targetFrameReady || !busy && buffering))
          Center(
            child: ShortplayDelayedLoadingIndicator(
              key: ValueKey('shortplay-loading-$selectedId'),
              label: '正在加载视频',
              color: Colors.white70,
            ),
          ),
        if (!leaving && error.isNotEmpty && (exitError.isNotEmpty || !busy))
          Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: Colors.white54,
                    size: 30,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    error,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: exitError.isNotEmpty ? onExitRetry : onRetry,
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    icon: const Icon(Icons.refresh_rounded, size: 19),
                    label: Text(exitError.isNotEmpty ? '重试返回' : '重新播放'),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  });
}
