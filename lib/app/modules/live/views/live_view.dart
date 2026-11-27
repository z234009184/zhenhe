import 'dart:async';

import 'package:zhenhe/app/common/cached_network_image_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:video_player/video_player.dart';

import '../../../common/loading_widget.dart';
import '../../../design/colors/color_font.dart';
import '../../../design/theme/theme_manager.dart';
import '../../../design/components/zh_icon_button.dart';
import '../../../design/tokens/zh_colors.dart';
import '../../../design/tokens/zh_metrics.dart';
import '../../../design/tokens/zh_typography.dart';
import '../../../design/typography/app_text_styles.dart';
import '../controllers/live_controller.dart';
import '../data/live_channel.dart';
import '../utils/live_ui_policy.dart';

enum LiveViewPresentation { tab, standalone }

class LiveView extends StatefulWidget {
  final LiveViewPresentation presentation;

  const LiveView({
    super.key,
    this.presentation = LiveViewPresentation.standalone,
  });

  @override
  State<LiveView> createState() => _LiveViewState();
}

class _LiveViewState extends State<LiveView> {
  late final LiveController controller;
  late final PageController _groupPageController;
  late final ScrollController _groupScrollController;
  final Map<int, ScrollController> _channelScrollControllers = {};
  Worker? _selectedGroupWorker;
  Worker? _selectedChannelWorker;
  double _verticalDragDistance = 0;

  bool get _isTabPresentation =>
      widget.presentation == LiveViewPresentation.tab;

  @override
  void initState() {
    super.initState();
    controller = Get.find<LiveController>();
    _groupPageController = PageController(
      initialPage: controller.selectedGroupIndex.value,
    );
    _groupScrollController = ScrollController();
    _selectedGroupWorker = ever<int>(controller.selectedGroupIndex, (
      groupIndex,
    ) {
      _syncGroupPage(groupIndex);
    });
    _selectedChannelWorker = ever<int>(controller.selectedChannelIndex, (_) {
      _scrollSelectedChannelIntoView();
    });
  }

  @override
  void dispose() {
    _selectedGroupWorker?.dispose();
    _selectedChannelWorker?.dispose();
    _groupPageController.dispose();
    _groupScrollController.dispose();
    for (final scrollController in _channelScrollControllers.values) {
      scrollController.dispose();
    }
    super.dispose();
  }

  void _syncGroupPage(int groupIndex) {
    if (!mounted || groupIndex < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_groupPageController.hasClients ||
          groupIndex >= controller.groupList.length) {
        return;
      }
      final currentPage = _groupPageController.page?.round();
      if (currentPage == groupIndex) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _groupPageController.jumpToPage(groupIndex);
      } else {
        _groupPageController.animateToPage(
          groupIndex,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        );
      }
      _scrollSelectedChannelIntoView();
    });
  }

  ScrollController _channelScrollControllerFor(int groupIndex) {
    return _channelScrollControllers.putIfAbsent(
      groupIndex,
      ScrollController.new,
    );
  }

  void _scrollSelectedChannelIntoView() {
    if (!mounted || controller.selectedChannelIndex.value < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final scrollController =
          _channelScrollControllers[controller.selectedGroupIndex.value];
      if (scrollController == null || !scrollController.hasClients) return;

      const itemExtent = 76.0;
      final targetOffset =
          controller.selectedChannelIndex.value * itemExtent -
          (scrollController.position.viewportDimension - itemExtent) / 2;
      final safeOffset = targetOffset.clamp(
        0.0,
        scrollController.position.maxScrollExtent,
      );
      if (MediaQuery.disableAnimationsOf(context)) {
        scrollController.jumpTo(safeOffset);
      } else {
        unawaited(
          scrollController.animateTo(
            safeOffset,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final child = FocusableActionDetector(
        autofocus: true,
        shortcuts: {
          const SingleActivator(LogicalKeyboardKey.arrowUp): VoidCallbackIntent(
            () => controller.handleRemoteControl(19),
          ),
          const SingleActivator(LogicalKeyboardKey.arrowDown):
              VoidCallbackIntent(() => controller.handleRemoteControl(20)),
          const SingleActivator(LogicalKeyboardKey.select): VoidCallbackIntent(
            () => controller.handleRemoteControl(66),
          ),
        },
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: LayoutBuilder(
            builder: (context, constraints) {
              return Obx(() {
                final mode = LiveUiPolicy.layoutMode(
                  width: constraints.maxWidth,
                  height: constraints.maxHeight,
                  isMobile: GetPlatform.isMobile,
                  isFullScreen: controller.isFullScreen.value,
                );
                final overlayStyle = mode == LiveLayoutMode.immersive
                    ? ThemeManager.systemUiOverlayStyleWithStatusBarForeground(
                        Brightness.light,
                      )
                    : ThemeManager.systemUiOverlayStyle;

                return AnnotatedRegion<SystemUiOverlayStyle>(
                  value: overlayStyle,
                  child: _buildBody(mode),
                );
              });
            },
          ),
        ),
      );

      if (_isTabPresentation && !controller.isFullScreen.value) return child;
      return PopScope(
        canPop: !controller.isFullScreen.value,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) controller.handleBackPressed();
        },
        child: child,
      );
    });
  }

  Widget _buildBody(LiveLayoutMode mode) {
    if (controller.liveMapList.isEmpty) {
      return _buildDataState(mode);
    }

    switch (mode) {
      case LiveLayoutMode.mobilePortrait:
        return _buildMobilePortrait();
      case LiveLayoutMode.wide:
        return _buildWideLayout();
      case LiveLayoutMode.immersive:
        return _buildImmersiveLayout();
    }
  }

  Widget _buildDataState(LiveLayoutMode mode) {
    final isImmersive = mode == LiveLayoutMode.immersive;
    return SafeArea(
      bottom: !_isTabPresentation,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: _isTabPresentation && !isImmersive ? 92 : 0,
        ),
        child: Column(
          children: [
            if (!isImmersive) _buildPageHeader(),
            Expanded(
              child: Center(
                child: controller.isLoading.value
                    ? _buildLoadingState()
                    : _buildEmptyState(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobilePortrait() {
    return SafeArea(
      bottom: false,
      child: Padding(
        key: ValueKey(
          _isTabPresentation ? 'live-tab-safe-padding' : 'live-route-padding',
        ),
        padding: EdgeInsets.only(bottom: _isTabPresentation ? 92 : 12),
        child: Column(
          key: const ValueKey('live-mobile-layout'),
          children: [
            _buildPageHeader(),
            if (controller.errorMessage.isNotEmpty) _buildErrorBanner(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: _buildPlayerSurface(rounded: true, enableSwipe: true),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _buildNowPlayingCard(),
            ),
            const SizedBox(height: 10),
            Expanded(child: _buildChannelDirectory()),
          ],
        ),
      ),
    );
  }

  Widget _buildWideLayout() {
    return SafeArea(
      child: Column(
        key: const ValueKey('live-wide-layout'),
        children: [
          _buildPageHeader(),
          if (controller.errorMessage.isNotEmpty) _buildErrorBanner(),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      children: [
                        Expanded(
                          child: Center(
                            child: AspectRatio(
                              aspectRatio: 16 / 9,
                              child: _buildPlayerSurface(rounded: true),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildNowPlayingCard(),
                      ],
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    flex: 2,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.cardBackground,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AppColors.divider),
                      ),
                      child: _buildChannelDirectory(compact: true),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImmersiveLayout() {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final drawerWidth = (screenWidth * 0.84).clamp(300.0, 420.0);

    return Stack(
      key: const ValueKey('live-immersive-layout'),
      fit: StackFit.expand,
      children: [
        _buildPlayerSurface(
          rounded: false,
          immersive: true,
          enableSwipe: GetPlatform.isMobile,
        ),
        if (controller.errorMessage.isNotEmpty)
          Positioned(top: 12, left: 16, right: 16, child: _buildErrorBanner()),
        if (controller.isShowChannelList.value) ...[
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: controller.toggleIsShowChannelList,
              child: ColoredBox(color: Colors.black.withValues(alpha: 0.28)),
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            bottom: 0,
            width: drawerWidth,
            child: SafeArea(
              left: false,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.background,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 24,
                      offset: const Offset(-6, 0),
                    ),
                  ],
                ),
                child: _buildChannelDirectory(
                  compact: true,
                  showCloseButton: true,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPageHeader() {
    final c = ZhColors.of(context);
    return Padding(
      key: const ValueKey('live-page-header'),
      padding: const EdgeInsets.symmetric(
        horizontal: ZhSpace.lg,
        vertical: ZhSpace.sm,
      ),
      child: Row(
        children: [
          if (!_isTabPresentation) ...[
            ZhIconButton(
              key: const ValueKey('live-back-button'),
              icon: Icons.arrow_back_rounded,
              tooltip: '返回',
              onPressed: () => Get.back(),
            ),
            const SizedBox(width: ZhSpace.xs),
          ],
          Container(
            width: ZhSize.minTap,
            height: ZhSize.minTap,
            decoration: BoxDecoration(
              color: c.blue.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(ZhRadius.sheet),
            ),
            child: Icon(Icons.live_tv_rounded, color: c.blue),
          ),
          const SizedBox(width: ZhSpace.md),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('电视直播', style: ZhTypography.title(c)),
                if (controller.liveMapList.isNotEmpty) ...[
                  const SizedBox(height: ZhSpace.xs),
                  Text(
                    '${_totalChannelCount()} 个频道 · ${controller.groupList.length} 个分组',
                    style: ZhTypography.caption(c),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: ZhSpace.sm),
          ZhIconButton(
            icon: Icons.add_circle_outline_rounded,
            tooltip: '添加订阅源',
            onPressed: controller.onJumpAddM3u,
          ),
        ],
      ),
    );
  }

  int _totalChannelCount() {
    return controller.liveMapList.values.fold<int>(
      0,
      (total, channels) => total + channels.length,
    );
  }

  Widget _buildPlayerSurface({
    required bool rounded,
    bool immersive = false,
    bool enableSwipe = false,
  }) {
    final borderRadius = BorderRadius.circular(rounded ? 20 : 0);

    return ClipRRect(
      key: const ValueKey('live-player'),
      borderRadius: borderRadius,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: controller.onTapScreen,
        onDoubleTap: controller.toggleFullScreen,
        onVerticalDragStart: enableSwipe
            ? (_) => _verticalDragDistance = 0
            : null,
        onVerticalDragUpdate: enableSwipe
            ? (details) => _verticalDragDistance += details.delta.dy
            : null,
        onVerticalDragEnd: enableSwipe
            ? (details) {
                final distance = _verticalDragDistance;
                _verticalDragDistance = 0;
                unawaited(
                  controller.handleVerticalSwipe(
                    distance: distance,
                    velocity: details.primaryVelocity ?? 0,
                  ),
                );
              }
            : null,
        child: ColoredBox(
          color: Colors.black,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildVideoFrame(),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0, 0.42, 1],
                    colors: [
                      Color(0x8A000000),
                      Colors.transparent,
                      Color(0xA6000000),
                    ],
                  ),
                ),
              ),
              if (controller.showControls.value)
                _buildMediaControls(immersive: immersive),
              Obx(
                () => controller.channelSwitchMessage.isEmpty
                    ? const SizedBox.shrink()
                    : _buildChannelSwitchHint(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVideoFrame() {
    return GetBuilder<LiveController>(
      builder: (controller) {
        final videoController = controller.videoController;
        if (videoController != null &&
            videoController.value.isInitialized &&
            !controller.isLoading.value) {
          return Center(
            child: AspectRatio(
              aspectRatio: videoController.value.aspectRatio,
              child: VideoPlayer(videoController),
            ),
          );
        }

        return Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Color(0xFF09090B)),
            Center(
              child: Icon(
                Icons.live_tv_rounded,
                color: Colors.white.withValues(alpha: 0.28),
                size: 58,
              ),
            ),
            if (controller.isLoading.value)
              ColoredBox(
                color: Colors.black.withValues(alpha: 0.52),
                child: const Center(child: LoadingWidget()),
              ),
          ],
        );
      },
    );
  }

  Widget _buildMediaControls({required bool immersive}) {
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            bottom: false,
            top: immersive,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 0),
              child: Row(
                children: [
                  Expanded(child: _buildPlayerChannelInfo()),
                  if (immersive)
                    _buildOverlayIconButton(
                      icon: Icons.add_link_rounded,
                      label: '订阅源',
                      onTap: controller.onJumpAddM3u,
                    ),
                  if (controller.isFullScreen.value) ...[
                    const SizedBox(width: 8),
                    _buildOverlayIconButton(
                      icon: Icons.close_rounded,
                      label: '退出全屏',
                      onTap: controller.toggleFullScreen,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (controller.shouldShowPlaybackControls)
          Center(child: _buildPlayPauseButton()),
        Positioned(
          left: 12,
          right: 12,
          bottom: 10,
          child: SafeArea(
            top: false,
            bottom: immersive,
            child: _buildCompactControlBar(),
          ),
        ),
        if (GetPlatform.isMobile && immersive)
          Positioned(
            right: 12,
            top: 0,
            bottom: 0,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.38),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.keyboard_arrow_up,
                        color: Colors.white,
                        size: 18,
                      ),
                      Text(
                        '换台',
                        style: TextStyle(color: Colors.white, fontSize: 10),
                      ),
                      Icon(
                        Icons.keyboard_arrow_down,
                        color: Colors.white,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildPlayerChannelInfo() {
    final channel = controller.currentChannel;
    if (channel == null) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          channel.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.bodyLarge.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            _buildLiveBadge(),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                channel.groupTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.bodySmall.copyWith(
                  color: Colors.white.withValues(alpha: 0.78),
                ),
              ),
            ),
            if (channel.sourceCount > 1) ...[
              const SizedBox(width: 7),
              Text(
                '源 ${channel.currentSourceIndex + 1}/${channel.sourceCount}',
                style: AppTextStyle.bodySmall.copyWith(
                  color: Colors.white.withValues(alpha: 0.78),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildLiveBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFE5484D),
        borderRadius: BorderRadius.circular(6),
      ),
      child: const Text(
        'LIVE',
        style: TextStyle(
          color: Colors.white,
          fontSize: 9,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildCompactControlBar() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GetBuilder<LiveController>(
          builder: (controller) {
            final videoController = controller.videoController;
            if (videoController == null ||
                !controller.shouldShowPlaybackControls) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ValueListenableBuilder<VideoPlayerValue>(
                valueListenable: videoController,
                builder: (context, value, child) =>
                    _buildProgressBar(videoController),
              ),
            );
          },
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildOverlayIconButton(
              icon: Icons.skip_previous_rounded,
              label: '上一频道',
              onTap: controller.switchToPreviousChannel,
            ),
            const SizedBox(width: 8),
            _buildOverlayIconButton(
              icon: Icons.view_list_rounded,
              label: '频道',
              onTap: controller.toggleIsShowChannelList,
              showLabel: MediaQuery.sizeOf(context).width >= 360,
            ),
            if (GetPlatform.isMobile) ...[
              const SizedBox(width: 8),
              _buildOverlayIconButton(
                icon: Icons.cast_rounded,
                label: '投屏',
                onTap: controller.startDLNAProjection,
              ),
            ],
            const SizedBox(width: 8),
            _buildOverlayIconButton(
              icon: controller.isFullScreen.value
                  ? Icons.fullscreen_exit_rounded
                  : Icons.fullscreen_rounded,
              label: controller.isFullScreen.value ? '退出全屏' : '全屏',
              onTap: controller.toggleFullScreen,
            ),
            const SizedBox(width: 8),
            _buildOverlayIconButton(
              icon: Icons.skip_next_rounded,
              label: '下一频道',
              onTap: controller.switchToNextChannel,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildOverlayIconButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool showLabel = false,
  }) {
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              HapticFeedback.lightImpact();
              onTap();
            },
            borderRadius: BorderRadius.circular(13),
            child: Container(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              padding: EdgeInsets.symmetric(horizontal: showLabel ? 12 : 9),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.48),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: Colors.white, size: 21),
                  if (showLabel) ...[
                    const SizedBox(width: 5),
                    Text(
                      label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlayPauseButton() {
    final label = controller.isPlaying.value ? '暂停直播' : '播放直播';
    return _buildOverlayIconButton(
      icon: controller.isPlaying.value
          ? Icons.pause_rounded
          : Icons.play_arrow_rounded,
      label: label,
      onTap: controller.togglePlayPause,
    );
  }

  Widget _buildChannelSwitchHint() {
    return Center(
      child: IgnorePointer(
        child: Container(
          key: const ValueKey('live-channel-switch-hint'),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.live_tv_rounded, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  controller.channelSwitchMessage.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNowPlayingCard() {
    final channel = controller.currentChannel;
    if (channel == null) return const SizedBox.shrink();

    return Container(
      key: const ValueKey('live-now-playing'),
      constraints: const BoxConstraints(minHeight: 72),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          _buildChannelLogo(channel, size: 46),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        channel.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodyLarge.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _buildLiveBadge(),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${channel.groupTitle}${channel.sourceCount > 1 ? ' · ${channel.sourceCount} 个播放源' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          _buildThemeIconButton(
            icon: Icons.keyboard_arrow_up_rounded,
            label: '上一频道',
            onTap: controller.switchToPreviousChannel,
          ),
          const SizedBox(width: 4),
          _buildThemeIconButton(
            icon: Icons.keyboard_arrow_down_rounded,
            label: '下一频道',
            onTap: controller.switchToNextChannel,
          ),
        ],
      ),
    );
  }

  Widget _buildThemeIconButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: label,
      child: IconButton(
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        padding: EdgeInsets.zero,
        onPressed: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        icon: Icon(icon, color: AppColors.textPrimary),
      ),
    );
  }

  Widget _buildChannelDirectory({
    bool compact = false,
    bool showCloseButton = false,
  }) {
    final c = ZhColors.of(context);
    return Column(
      key: const ValueKey('live-channel-directory'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            ZhSpace.lg,
            ZhSpace.sm,
            ZhSpace.lg,
            ZhSpace.sm,
          ),
          child: Row(
            children: [
              Icon(Icons.dashboard_outlined, color: c.blue, size: ZhSpace.lg),
              const SizedBox(width: ZhSpace.sm),
              Expanded(child: Text('频道', style: ZhTypography.headline(c))),
              Text('${_totalChannelCount()} 个', style: ZhTypography.caption(c)),
              if (showCloseButton) ...[
                const SizedBox(width: ZhSpace.xs),
                _buildThemeIconButton(
                  icon: Icons.close_rounded,
                  label: '关闭频道列表',
                  onTap: controller.toggleIsShowChannelList,
                ),
              ],
            ],
          ),
        ),
        SizedBox(
          height:
              (MediaQuery.textScalerOf(
                            context,
                          ).scale(ZhTypography.callout(c).fontSize!) *
                          ZhTypography.callout(c).height! +
                      ZhSpace.lg)
                  .clamp(ZhSize.minTap, double.infinity),
          child: _buildGroupSelector(),
        ),
        const SizedBox(height: ZhSpace.sm),
        Expanded(
          child: PageView.builder(
            key: const ValueKey('live-group-pages'),
            controller: _groupPageController,
            itemCount: controller.groupList.length,
            onPageChanged: controller.selectBrowseGroup,
            itemBuilder: (context, groupIndex) {
              return _buildChannelList(groupIndex, compact: compact);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildGroupSelector() {
    final c = ZhColors.of(context);
    return ListView.separated(
      controller: _groupScrollController,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: ZhSpace.lg),
      itemCount: controller.groupList.length,
      separatorBuilder: (_, __) => const SizedBox(width: ZhSpace.sm),
      itemBuilder: (context, index) {
        final selected = controller.selectedGroupIndex.value == index;
        return Semantics(
          selected: selected,
          button: true,
          label: '频道分组 ${controller.groupList[index]}',
          child: InkWell(
            key: ValueKey('live-group-$index'),
            onTap: () {
              HapticFeedback.selectionClick();
              controller.selectBrowseGroup(index);
            },
            borderRadius: BorderRadius.circular(ZhRadius.card),
            child: AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : ZhMotion.fast,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: ZhSpace.lg),
              decoration: BoxDecoration(
                color: selected ? c.blue.withValues(alpha: 0.12) : c.surface,
                borderRadius: BorderRadius.circular(ZhRadius.card),
                border: Border.all(
                  color: selected ? c.blue.withValues(alpha: 0.5) : c.divider,
                ),
              ),
              child: Text(
                controller.groupList[index],
                style: ZhTypography.callout(c).copyWith(
                  color: selected ? c.blue : c.textSecondary,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildChannelList(int groupIndex, {required bool compact}) {
    final groupName = controller.groupList[groupIndex];
    final channels = controller.liveMapList[groupName] ?? const <LiveChannel>[];
    return ListView.separated(
      key: PageStorageKey<String>('live-channel-list-$groupName'),
      controller: _channelScrollControllerFor(groupIndex),
      padding: EdgeInsets.fromLTRB(compact ? 12 : 14, 4, compact ? 12 : 14, 16),
      itemCount: channels.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, channelIndex) {
        final channel = channels[channelIndex];
        final isPlaying =
            controller.currentGroupIndex.value == groupIndex &&
            controller.currentChannelIndex.value == channelIndex;
        return _buildChannelCard(
          channel,
          groupIndex,
          channelIndex,
          isPlaying,
          compact: compact,
        );
      },
    );
  }

  Widget _buildChannelCard(
    LiveChannel channel,
    int groupIndex,
    int channelIndex,
    bool isPlaying, {
    required bool compact,
  }) {
    final c = ZhColors.of(context);
    return Semantics(
      selected: isPlaying,
      button: true,
      label: '${channel.name}${isPlaying ? '，正在播放' : ''}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('live-channel-$groupIndex-$channelIndex'),
          onTap: () {
            HapticFeedback.mediumImpact();
            unawaited(controller.playChannel(groupIndex, channelIndex));
            if (controller.isShowChannelList.value) {
              controller.toggleIsShowChannelList();
            }
          },
          borderRadius: BorderRadius.circular(ZhRadius.sheet),
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 200),
            constraints: const BoxConstraints(minHeight: 68),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 12,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: isPlaying ? c.blue.withValues(alpha: 0.1) : c.surface,
              borderRadius: BorderRadius.circular(ZhRadius.sheet),
              border: Border.all(
                color: isPlaying ? c.blue : c.divider,
                width: isPlaying ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                _buildChannelLogo(
                  channel,
                  size: compact ? 40 : 44,
                  accent: c.blue,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        channel.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ZhTypography.body(c).copyWith(
                          color: isPlaying ? c.blue : c.textPrimary,
                          fontWeight: isPlaying
                              ? FontWeight.w700
                              : FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        channel.sourceCount > 1
                            ? '${channel.sourceCount} 个播放源'
                            : channel.groupTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ZhTypography.caption(
                          c,
                        ).copyWith(color: c.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (isPlaying)
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: c.blue.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.graphic_eq_rounded,
                      color: c.blue,
                      size: ZhSpace.lg,
                    ),
                  )
                else
                  Icon(
                    Icons.play_arrow_rounded,
                    color: c.textTertiary,
                    size: 24,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildChannelLogo(
    LiveChannel channel, {
    required double size,
    Color? accent,
  }) {
    final placeholder = _buildChannelLogoPlaceholder(
      channel,
      size,
      accent: accent,
    );
    final logoUrl = channel.logoUrl;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      clipBehavior: Clip.antiAlias,
      child: logoUrl == null
          ? placeholder
          : CachedNetworkImageWidget(
              logoUrl,
              width: size,
              height: size,
              fit: BoxFit.contain,
              borderRadius: 0,
              customPlaceholder: placeholder,
              customErrorWidget: placeholder,
            ),
    );
  }

  Widget _buildChannelLogoPlaceholder(
    LiveChannel channel,
    double size, {
    Color? accent,
  }) {
    final foreground = accent ?? AppColors.primary;
    final trimmedName = channel.name.trim();
    final firstCharacter = trimmedName.isEmpty
        ? ''
        : trimmedName.substring(0, 1);
    return KeyedSubtree(
      key: ValueKey('live-logo-placeholder-${channel.tvgId}'),
      child: ColoredBox(
        color: foreground.withValues(alpha: 0.1),
        child: Center(
          child: firstCharacter.isEmpty
              ? Icon(Icons.live_tv_rounded, color: foreground, size: size * 0.5)
              : Text(
                  firstCharacter,
                  style: TextStyle(
                    color: foreground,
                    fontSize: size * 0.38,
                    fontWeight: FontWeight.w800,
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return Container(
      key: const ValueKey('live-loading-state'),
      margin: const EdgeInsets.all(24),
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 30),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const LoadingWidget(),
          const SizedBox(height: 18),
          Text(
            '正在加载频道…',
            style: AppTextStyles.bodyLarge.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      key: const ValueKey('live-empty-state'),
      constraints: const BoxConstraints(maxWidth: 440),
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.divider),
        boxShadow: [
          BoxShadow(
            color: AppColors.mask.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.tv_off_rounded,
              color: AppColors.primary,
              size: 36,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            controller.errorMessage.isNotEmpty
                ? controller.errorMessage.value
                : '暂无直播源',
            textAlign: TextAlign.center,
            style: AppTextStyles.headlineSmall.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '添加订阅源后即可观看频道，也可以重新加载默认源。',
            textAlign: TextAlign.center,
            style: AppTextStyle.bodyMedium.copyWith(
              color: AppColors.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 22),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [
              OutlinedButton.icon(
                onPressed: controller.reloadData,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('重新加载'),
              ),
              FilledButton.icon(
                onPressed: controller.onJumpAddM3u,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('订阅源'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.onPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner() {
    return Container(
      key: const ValueKey('live-error-banner'),
      margin: const EdgeInsets.fromLTRB(16, 2, 16, 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.32)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: AppColors.error, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              controller.errorMessage.value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.bodySmall.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ),
          TextButton(
            onPressed: controller.retryCurrentChannel,
            child: const Text('重试'),
          ),
          IconButton(
            tooltip: '关闭错误提示',
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            onPressed: () => controller.errorMessage.value = '',
            icon: Icon(Icons.close_rounded, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressBar(VideoPlayerController videoController) {
    final position = videoController.value.position;
    final duration = videoController.value.duration;
    final durationMs = duration.inMilliseconds;
    if (durationMs <= 0) return const SizedBox.shrink();
    final positionMs = position.inMilliseconds.clamp(0, durationMs);

    return Row(
      children: [
        Text(
          _formatDuration(position),
          style: const TextStyle(color: Colors.white, fontSize: 11),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: AppColors.primary,
              inactiveTrackColor: Colors.white.withValues(alpha: 0.3),
              thumbColor: AppColors.primary,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
              trackHeight: 3,
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 11),
            ),
            child: Slider(
              value: positionMs.toDouble(),
              max: durationMs.toDouble(),
              onChanged: (value) {
                videoController.seekTo(Duration(milliseconds: value.toInt()));
              },
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          _formatDuration(duration),
          style: const TextStyle(color: Colors.white, fontSize: 11),
        ),
      ],
    );
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:'
          '${minutes.toString().padLeft(2, '0')}:'
          '${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }
}
