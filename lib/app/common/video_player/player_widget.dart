import 'dart:async';
import 'dart:io';

import 'package:zhenhe/app/common/video_player/playback_sleep_settings.dart';
import 'package:zhenhe/app/common/video_player/player_controller.dart';
import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/design/typography/app_text_styles.dart';
import 'package:zhenhe/app/services/picture_in_picture_service.dart';
import 'package:zhenhe/app/utils/extension.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:video_player/video_player.dart';
import 'package:battery_plus/battery_plus.dart';
import 'package:canvas_danmaku/canvas_danmaku.dart';
import '../error_widget.dart';
import '../liquid_glass_widget.dart';

class PlayerWidgetFullPage extends StatelessWidget {
  const PlayerWidgetFullPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PlayerWidget();
  }
}

class PlayerSideControlLayout extends StatelessWidget {
  const PlayerSideControlLayout({
    super.key,
    required this.visible,
    required this.isLocked,
    required this.screenshotButton,
    required this.lockButton,
  });

  final bool visible;
  final bool isLocked;
  final Widget screenshotButton;
  final Widget lockButton;

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!isLocked) ...[screenshotButton, const SizedBox(height: 10)],
        lockButton,
      ],
    );
  }
}

class PlayerWidget extends StatelessWidget {
  const PlayerWidget({super.key});

  PlayerController get controller => Get.find<PlayerController>();

  bool get _isDesktopPlatform =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  bool _usesCompactFullscreenLayout({
    required double width,
    required double height,
  }) {
    if (!controller.isFullScreen || !GetPlatform.isMobile) return false;
    return height > width || width < 430;
  }

  Widget topBar({required bool useCompactLayout}) {
    return GetBuilder<PlayerController>(
      id: 'topBar',
      builder: (logic) {
        return Positioned(
          left: 0,
          top: 0,
          right: 0,
          child: TweenAnimationBuilder<double>(
            duration: const Duration(milliseconds: 300),
            tween: Tween(
              begin: 0.0,
              end: (controller.isControlBarVisible || !controller.isFullScreen)
                  ? 1.0
                  : 0.0,
            ),
            builder: (context, value, child) {
              return Transform.translate(
                offset: Offset(0, -20 * (1 - value)),
                child: Opacity(opacity: value, child: child),
              );
            },
            child: IgnorePointer(
              ignoring:
                  (!controller.isControlBarVisible && controller.isFullScreen),
              child: Container(
                height: useCompactLayout
                    ? null
                    : 60 + (controller.isFullScreen ? 20 : 0),
                constraints: useCompactLayout
                    ? const BoxConstraints(minHeight: 108)
                    : null,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.8),
                      Colors.black.withValues(alpha: 0.4),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  left: useCompactLayout,
                  right: useCompactLayout,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: useCompactLayout ? 12 : 16,
                    ),
                    child: useCompactLayout
                        ? _buildCompactFullscreenTopBarContent()
                        : _buildRegularTopBarContent(),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildRegularTopBarContent() {
    return Row(
      spacing: 4,
      children: [
        _buildTopActionButton(
          icon: Icons.arrow_back_ios_rounded,
          label: '返回',
          onPressed: controller.back,
        ),
        const SizedBox(width: 12),
        Expanded(child: _buildTopTitle(AppTextStyles.headlineSmall)),
        const SizedBox(width: 8),
        if (_isVideoLoading()) _buildLoadingIndicator(),
        if (controller.isFullScreen && GetPlatform.isMobile)
          _buildDeviceStatus(),
        _buildTopActionButton(
          icon: CupertinoIcons.globe,
          label: '网页播放',
          onPressed: controller.openWebPage,
        ),
        if (GetPlatform.isMobile)
          _buildTopActionButton(
            icon: Icons.cast_rounded,
            label: '投屏',
            onPressed: controller.startDLNAProjection,
          ),
      ],
    );
  }

  Widget _buildCompactFullscreenTopBarContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            _buildTopActionButton(
              icon: Icons.arrow_back_ios_rounded,
              label: '返回',
              onPressed: controller.back,
            ),
            const SizedBox(width: 10),
            Expanded(child: _buildTopTitle(AppTextStyles.bodyLarge)),
            const SizedBox(width: 8),
            if (_isVideoLoading()) _buildLoadingIndicator(),
            _buildTopActionButton(
              icon: CupertinoIcons.globe,
              label: '网页播放',
              onPressed: controller.openWebPage,
            ),
            const SizedBox(width: 6),
            _buildTopActionButton(
              icon: Icons.cast_rounded,
              label: '投屏',
              onPressed: controller.startDLNAProjection,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Align(alignment: Alignment.centerRight, child: _buildDeviceStatus()),
      ],
    );
  }

  Widget _buildTopTitle(TextStyle baseStyle) {
    return Obx(
      () => Text(
        controller.title.value,
        style: baseStyle.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  bool _isVideoLoading() {
    return controller.playerState.value == PlayerState.loading ||
        controller.playerValue?.isBuffering == true;
  }

  /// 构建顶部操作按钮（支持设备兼容性）
  Widget _buildTopActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    final buttonContent = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          onPressed();
        },
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: 42,
          height: 34,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.15),
                width: 1,
              ),
            ),
            child: Center(child: Icon(icon, color: Colors.white, size: 18)),
          ),
        ),
      ),
    );

    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: _buildShrinkWrappedGlass(buttonContent),
      ),
    );
  }

  /// 构建加载指示器
  Widget _buildLoadingIndicator() {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
          ),
        ),
      ),
    );
  }

  /// 构建设备状态显示（时间和电量）
  Widget _buildDeviceStatus() {
    return Obx(() {
      final time = controller.currentTime.value;
      final battery = controller.batteryLevel.value;
      final batteryState = controller.batteryState.value;

      // 根据电量选择电池图标
      IconData batteryIcon;
      Color batteryColor;

      if (batteryState == BatteryState.charging) {
        batteryIcon = Icons.battery_charging_full_rounded;
        batteryColor = Colors.greenAccent;
      } else if (battery >= 80) {
        batteryIcon = Icons.battery_full_rounded;
        batteryColor = Colors.greenAccent;
      } else if (battery >= 50) {
        batteryIcon = Icons.battery_5_bar_rounded;
        batteryColor = Colors.white;
      } else if (battery >= 20) {
        batteryIcon = Icons.battery_3_bar_rounded;
        batteryColor = Colors.orangeAccent;
      } else {
        batteryIcon = Icons.battery_1_bar_rounded;
        batteryColor = Colors.redAccent;
      }

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.15),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 当前时间
            Text(
              time,
              style: AppTextStyles.bodySmall.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
            // 电量图标
            Icon(batteryIcon, color: batteryColor, size: 16),
            const SizedBox(width: 2),
            // 电量百分比
            Text(
              '$battery%',
              style: AppTextStyles.bodySmall.copyWith(
                color: batteryColor,
                fontWeight: FontWeight.w500,
                fontSize: 11,
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget bottomBar({required bool useCompactLayout}) {
    return GetBuilder<PlayerController>(
      id: 'bottomBar',
      builder: (logic) {
        final bottomPadding = controller.isFullScreen
            ? MediaQuery.of(Get.context!).padding.bottom
            : 0.0;

        return Positioned(
          left: 0,
          bottom: 0,
          right: 0,
          child: IgnorePointer(
            ignoring: !controller.isControlBarVisible,
            child: TweenAnimationBuilder<double>(
              duration: const Duration(milliseconds: 300),
              tween: Tween(
                begin: 0.0,
                end: controller.isControlBarVisible ? 1.0 : 0.0,
              ),
              builder: (context, value, child) {
                return Transform.translate(
                  offset: Offset(0, 20 * (1 - value)),
                  child: Opacity(opacity: value, child: child),
                );
              },
              child: Container(
                constraints: useCompactLayout
                    ? const BoxConstraints(minHeight: 40)
                    : BoxConstraints(
                        minHeight: 40,
                        maxHeight: 86 + bottomPadding,
                      ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.8),
                      Colors.black.withValues(alpha: 0.4),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: SafeArea(
                  top: false,
                  left: false,
                  right: false,
                  bottom: false, // 统一设为false，避免SafeArea冲突
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: useCompactLayout ? 12 : 16,
                      right: useCompactLayout ? 12 : 16,
                      bottom: bottomPadding + 10,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // 进度条
                        if (!controller.isLive) ...[
                          _buildProgressSection(),
                          SizedBox(height: useCompactLayout ? 6 : 4),
                        ],
                        // 控制按钮
                        _buildControlButtons(
                          useCompactLayout: useCompactLayout,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// 构建进度条部分
  Widget _buildProgressSection() {
    // 安全检查：确保 vodController 存在且已初始化
    final vodController = controller.vodController;
    if (vodController == null || !vodController.value.isInitialized) {
      return const SizedBox.shrink();
    }

    return Row(
      children: [
        // 当前时间
        Text(
          controller.playerValue!.position.toFormatString(),
          style: AppTextStyles.bodySmall.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w500,
            fontSize: 10,
          ),
        ),
        const SizedBox(width: 6),
        // 进度条 - 增加触摸区域
        Expanded(
          child: Obx(() {
            // 再次检查控制器状态（响应式检查）
            final currentController = controller.vodController;
            if (currentController == null ||
                !currentController.value.isInitialized) {
              return const SizedBox.shrink();
            }

            // 进度条高度变化：响应进度条拖动 OR 屏幕滑动快进
            final isDragging =
                controller.isProgressBarDragging.value ||
                controller.isDragging.value ||
                controller.isSeekPreviewVisible.value;
            final value = currentController.value;
            final durationMs = value.duration.inMilliseconds;
            final previewPosition = controller.progressBarPreviewPosition.value;
            final positionMs =
                (previewPosition ?? value.position).inMilliseconds;
            final playedPercent = durationMs <= 0
                ? 0.0
                : (positionMs / durationMs).clamp(0.0, 1.0).toDouble();
            final bufferedPercent = durationMs <= 0 || value.buffered.isEmpty
                ? 0.0
                : (value.buffered.last.end.inMilliseconds / durationMs)
                      .clamp(0.0, 1.0)
                      .toDouble();

            return LayoutBuilder(
              builder: (context, constraints) {
                double percentFromLocalDx(double dx) {
                  if (constraints.maxWidth <= 0) return 0;
                  return (dx / constraints.maxWidth).clamp(0.0, 1.0).toDouble();
                }

                return GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTapDown: (details) {
                    controller.beginProgressBarSeek(
                      percentFromLocalDx(details.localPosition.dx),
                    );
                  },
                  onTapUp: (details) {
                    controller.endProgressBarSeek(
                      percentFromLocalDx(details.localPosition.dx),
                    );
                  },
                  onTapCancel: controller.cancelProgressBarSeek,
                  onHorizontalDragStart: (details) {
                    controller.beginProgressBarSeek(
                      percentFromLocalDx(details.localPosition.dx),
                    );
                  },
                  onHorizontalDragUpdate: (details) {
                    controller.updateProgressBarSeek(
                      percentFromLocalDx(details.localPosition.dx),
                    );
                  },
                  onHorizontalDragEnd: (_) =>
                      controller.finishProgressBarSeek(),
                  onHorizontalDragCancel: controller.cancelProgressBarSeek,
                  // 增大触摸区域，实际轨道在中间
                  child: SizedBox(
                    height: 32,
                    child: Center(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 120),
                        height: isDragging ? 10 : 4,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(
                            isDragging ? 5 : 2,
                          ),
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            FractionallySizedBox(
                              alignment: Alignment.centerLeft,
                              widthFactor: bufferedPercent,
                              child: ColoredBox(
                                color: Colors.white.withValues(alpha: 0.5),
                              ),
                            ),
                            FractionallySizedBox(
                              alignment: Alignment.centerLeft,
                              widthFactor: playedPercent,
                              child: ColoredBox(color: AppColors.primary),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          }),
        ),
        const SizedBox(width: 6),
        // 总时长
        Text(
          controller.playerValue!.duration.toFormatString(),
          style: AppTextStyles.bodySmall.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w500,
            fontSize: 10,
          ),
        ),
      ],
    );
  }

  /// 构建控制按钮
  Widget _buildControlButtons({required bool useCompactLayout}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (controller.isFullScreen &&
            GetPlatform.isMobile &&
            (useCompactLayout || constraints.maxWidth < 430)) {
          return _buildCompactFullscreenControlButtons();
        }

        final leftControls = _buildLeftControlButtons();
        final rightControls = _buildRightControlButtons();

        return Row(
          spacing: 4,
          mainAxisSize: MainAxisSize.max,
          children: [
            leftControls,
            if (_isDesktopPlatform)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: _buildDesktopSystemSliders(),
                ),
              )
            else
              const Spacer(),
            rightControls,
          ],
        );
      },
    );
  }

  Widget _buildCompactFullscreenControlButtons() {
    final secondaryControls = <Widget>[
      if (controller.isFullScreen && controller.episodes.isNotEmpty)
        _buildBottomActionButton(
          text: '选集',
          onPressed: () {
            HapticFeedback.lightImpact();
            controller.isShowEpisode.value = true;
          },
        ),
      if (controller.isFullScreen && !controller.isLive)
        Obx(
          () => _buildBottomActionButton(
            text: '${controller.speeds[controller.curSpeedIndex.value]}X',
            onPressed: () {
              HapticFeedback.lightImpact();
              controller.isShowSpeed.value = true;
            },
          ),
        ),
      if (controller.isFullScreen)
        Obx(
          () => _buildBottomActionButton(
            text: controller.fillModes[controller.curFillModeIndex.value],
            onPressed: () {
              HapticFeedback.lightImpact();
              controller.isShowFillMode.value = true;
            },
          ),
        ),
      if (controller.supportsDanmaku)
        Obx(
          () => _buildControlButton(
            icon: controller.isDanmakuEnabled.value
                ? Icons.subtitles_rounded
                : Icons.subtitles_off_rounded,
            label: controller.isDanmakuEnabled.value ? '关闭弹幕' : '开启弹幕',
            onPressed: () {
              HapticFeedback.lightImpact();
              controller.toggleDanmaku();
            },
          ),
        ),
      if (controller.isFullScreen &&
          controller.supportsDanmaku &&
          controller.hasDanmakuData.value)
        _buildControlButton(
          icon: Icons.send_rounded,
          label: '发送弹幕',
          onPressed: () {
            HapticFeedback.lightImpact();
            controller.isShowDanmakuInput.value = true;
          },
        ),
      if (controller.isFullScreen && !controller.isLive)
        GetBuilder<PlayerController>(
          id: 'sleepTimer',
          builder: (_) => _buildControlButton(
            icon: Icons.settings_rounded,
            label: controller.sleepTimer.isActive
                ? '播放设置，${controller.sleepTimer.statusText}'
                : '播放设置',
            onPressed: () {
              HapticFeedback.lightImpact();
              controller.isShowSkipSettings.value = true;
            },
          ),
        ),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (secondaryControls.isNotEmpty) ...[
          _buildEvenlyDistributedControlRow(secondaryControls),
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            _buildLeftControlButtons(),
            const Spacer(),
            if (controller.isPictureInPictureSupported.value) ...[
              _buildPictureInPictureControlButton(),
              const SizedBox(width: 4),
            ],
            _buildFullscreenToggleButton(),
          ],
        ),
      ],
    );
  }

  Widget _buildEvenlyDistributedControlRow(List<Widget> controls) {
    return Row(
      children: [
        for (var index = 0; index < controls.length; index++) ...[
          Expanded(
            child: Center(
              child: FittedBox(fit: BoxFit.scaleDown, child: controls[index]),
            ),
          ),
          if (index != controls.length - 1) const SizedBox(width: 6),
        ],
      ],
    );
  }

  Widget _buildLeftControlButtons() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        _buildControlButton(
          icon: controller.playerValue!.isPlaying
              ? Icons.pause_rounded
              : Icons.play_arrow_rounded,
          label: controller.playerValue!.isPlaying ? '暂停' : '播放',
          onPressed: () {
            HapticFeedback.lightImpact();
            if (controller.playerValue!.isPlaying) {
              controller.pause();
            } else {
              controller.play();
            }
            controller.update();
          },
        ),
        if (controller.isMoreEpisode && controller.playerValue!.aspectRatio > 1)
          _buildControlButton(
            icon: Icons.skip_next_rounded,
            label: '下一集',
            onPressed: () {
              HapticFeedback.lightImpact();
              controller.playNext();
            },
          ),
      ],
    );
  }

  Widget _buildRightControlButtons() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        // 选集按钮
        if (controller.isFullScreen && controller.episodes.isNotEmpty)
          _buildBottomActionButton(
            text: '选集',
            onPressed: () {
              HapticFeedback.lightImpact();
              controller.isShowEpisode.value = true;
            },
          ),
        // 倍速按钮
        if (controller.isFullScreen &&
            !controller.isLive &&
            controller.playerValue!.aspectRatio > 1)
          Obx(
            () => _buildBottomActionButton(
              text: '${controller.speeds[controller.curSpeedIndex.value]}X',
              onPressed: () {
                HapticFeedback.lightImpact();
                controller.isShowSpeed.value = true;
              },
            ),
          ),
        // 拉伸模式按钮
        if (controller.isFullScreen)
          Obx(
            () => _buildBottomActionButton(
              text: controller.fillModes[controller.curFillModeIndex.value],
              onPressed: () {
                HapticFeedback.lightImpact();
                controller.isShowFillMode.value = true;
              },
            ),
          ),
        // 弹幕开关按钮（仅支持弹幕时显示）
        if (controller.supportsDanmaku)
          Obx(
            () => _buildControlButton(
              icon: controller.isDanmakuEnabled.value
                  ? Icons.subtitles_rounded
                  : Icons.subtitles_off_rounded,
              label: controller.isDanmakuEnabled.value ? '关闭弹幕' : '开启弹幕',
              onPressed: () {
                HapticFeedback.lightImpact();
                controller.toggleDanmaku();
              },
            ),
          ),
        // 弹幕发送按钮（全屏模式下显示）
        if (controller.isFullScreen &&
            controller.supportsDanmaku &&
            controller.hasDanmakuData.value)
          _buildControlButton(
            icon: Icons.send_rounded,
            label: '发送弹幕',
            onPressed: () {
              HapticFeedback.lightImpact();
              controller.isShowDanmakuInput.value = true;
            },
          ),
        // 播放设置按钮
        if (controller.isFullScreen && !controller.isLive)
          GetBuilder<PlayerController>(
            id: 'sleepTimer',
            builder: (_) => _buildControlButton(
              icon: Icons.settings_rounded,
              label: controller.sleepTimer.isActive
                  ? '播放设置，${controller.sleepTimer.statusText}'
                  : '播放设置',
              onPressed: () {
                HapticFeedback.lightImpact();
                controller.isShowSkipSettings.value = true;
              },
            ),
          ),
        // 画中画按钮
        if (controller.isPictureInPictureSupported.value)
          _buildPictureInPictureControlButton(),

        // 桌面端窗口内全屏按钮
        if (_isDesktopPlatform && !controller.isFullScreen)
          _buildDesktopInAppFullscreenToggleButton(),

        // 全屏按钮
        _buildFullscreenToggleButton(),
      ],
    );
  }

  Widget _buildPictureInPictureControlButton() {
    return Obx(
      () => _buildControlButton(
        icon:
            controller.pictureInPictureState.value ==
                PictureInPictureState.active
            ? Icons.picture_in_picture_alt_rounded
            : Icons.picture_in_picture_rounded,
        label:
            controller.pictureInPictureState.value ==
                PictureInPictureState.active
            ? '退出画中画'
            : '进入画中画',
        onPressed: () {
          HapticFeedback.lightImpact();
          if (controller.pictureInPictureState.value ==
              PictureInPictureState.active) {
            controller.stopPictureInPicture();
          } else {
            controller.startPictureInPicture();
          }
        },
      ),
    );
  }

  Widget _buildFullscreenToggleButton() {
    final label = controller.isFullScreen
        ? '退出全屏'
        : _isDesktopPlatform
        ? '系统全屏'
        : '全屏';

    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: _buildControlButton(
          icon: controller.isFullScreen
              ? Icons.fullscreen_exit_rounded
              : Icons.fullscreen_rounded,
          label: label,
          onPressed: () {
            HapticFeedback.lightImpact();
            if (controller.isFullScreen) {
              controller.onExitFullScreen();
            } else {
              controller.onEnterFullScreen();
            }
          },
        ),
      ),
    );
  }

  Widget _buildDesktopInAppFullscreenToggleButton() {
    const label = '窗口内全屏';

    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: _buildControlButton(
          icon: Icons.fit_screen_rounded,
          label: label,
          onPressed: () {
            HapticFeedback.lightImpact();
            controller.onEnterInAppFullScreen();
          },
        ),
      ),
    );
  }

  /// 构建桌面端系统亮度和音量滑块。
  Widget _buildDesktopSystemSliders() {
    if (!_isDesktopPlatform) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 280) return const SizedBox.shrink();
        final showValue = constraints.maxWidth >= 430;

        return Obx(() {
          return Row(
            children: [
              Expanded(
                child: _buildDesktopSystemSlider(
                  icon: Icons.brightness_6_rounded,
                  value: controller.brightnessProgress.value,
                  showValue: showValue,
                  onChanged: controller.setSystemBrightness,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildDesktopSystemSlider(
                  icon: Icons.volume_up_rounded,
                  value: controller.volumeProgress.value,
                  showValue: showValue,
                  onChanged: controller.setSystemVolume,
                ),
              ),
            ],
          );
        });
      },
    );
  }

  Widget _buildDesktopSystemSlider({
    required IconData icon,
    required double value,
    required bool showValue,
    required ValueChanged<double> onChanged,
  }) {
    final progress = value.clamp(0.0, 1.0).toDouble();

    final sliderContent = Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.white.withValues(alpha: 0.15),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppColors.white, size: 16),
          const SizedBox(width: 6),
          if (showValue) ...[
            SizedBox(
              width: 38,
              child: Text(
                '${(progress * 100).round()}%',
                style: AppTextStyles.labelSmall.copyWith(
                  color: AppColors.white.withValues(alpha: 0.85),
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.right,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: SizedBox(
              height: 24,
              child: SliderTheme(
                data: SliderThemeData(
                  trackHeight: 3,
                  activeTrackColor: AppColors.primary,
                  inactiveTrackColor: AppColors.white.withValues(alpha: 0.24),
                  thumbColor: AppColors.primary,
                  overlayColor: AppColors.primary.withValues(alpha: 0.12),
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 5,
                  ),
                  overlayShape: const RoundSliderOverlayShape(
                    overlayRadius: 10,
                  ),
                ),
                child: Slider(
                  value: progress,
                  min: 0,
                  max: 1,
                  onChanged: onChanged,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return LiquidGlassWidget(borderRadius: 16, child: sliderContent);
  }

  /// 构建控制按钮（支持设备兼容性）
  Widget _buildControlButton({
    Key? buttonKey,
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    bool isLoading = false,
  }) {
    final buttonContent = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isLoading ? null : onPressed,
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: 42,
          height: 34,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.15),
                width: 1,
              ),
            ),
            child: Center(
              child: isLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(icon, color: Colors.white, size: 18),
            ),
          ),
        ),
      ),
    );

    return Tooltip(
      key: buttonKey,
      message: label,
      child: Semantics(
        button: true,
        enabled: !isLoading,
        label: label,
        child: _buildShrinkWrappedGlass(buttonContent),
      ),
    );
  }

  /// 构建底部操作按钮（支持设备兼容性）
  Widget _buildBottomActionButton({
    required String text,
    required VoidCallback onPressed,
  }) {
    final buttonContent = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 34),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.15),
                width: 1,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  text,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    // 使用封装的液态玻璃组件
    return _buildShrinkWrappedGlass(buttonContent);
  }

  Widget _buildShrinkWrappedGlass(Widget child) {
    return UnconstrainedBox(
      child: LiquidGlassWidget(borderRadius: 16, child: child),
    );
  }

  Widget sideControls() {
    return GetBuilder<PlayerController>(
      id: 'sideControls',
      builder: (logic) {
        return Positioned(
          left: 12,
          top: 0,
          bottom: 0,
          child: SafeArea(
            child: Center(
              child: TweenAnimationBuilder<double>(
                duration: const Duration(milliseconds: 300),
                tween: Tween(begin: 0.0, end: 1.0),
                builder: (context, value, child) {
                  return Transform.scale(
                    scale: value,
                    child: Opacity(opacity: value, child: child),
                  );
                },
                child: PlayerSideControlLayout(
                  visible: controller.isLockVisible && controller.isFullScreen,
                  isLocked: controller.isLock,
                  screenshotButton: _buildControlButton(
                    buttonKey: const ValueKey('playerScreenshotButton'),
                    icon: Icons.photo_camera_outlined,
                    label: controller.isTakingScreenshot ? '正在保存截图' : '截图',
                    isLoading: controller.isTakingScreenshot,
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      unawaited(controller.captureScreenshot());
                    },
                  ),
                  lockButton: _buildControlButton(
                    buttonKey: const ValueKey('playerLockButton'),
                    icon: controller.isLock
                        ? Icons.lock_outline_rounded
                        : Icons.lock_open_rounded,
                    label: controller.isLock ? '解锁控制栏' : '锁定控制栏',
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      controller.onTapLock();
                    },
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget speedWidget() {
    return Positioned.fill(
      child: Obx(
        () => !(controller.isShowSpeed.value)
            ? const SizedBox.shrink()
            : _buildFloatingPanel(
                child: _buildSpeedPanel(),
                onTapOutside: () {
                  HapticFeedback.lightImpact();
                  controller.isShowSpeed.value = false;
                },
              ),
      ),
    );
  }

  /// 构建倍速选择面板
  Widget _buildSpeedPanel() {
    return Container(
      width: 160,
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.max,
        children: [
          // 标题
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.speed_rounded, color: AppColors.primary, size: 20),
                const SizedBox(width: 8),
                Text(
                  '播放倍速',
                  style: AppTextStyles.bodyLarge.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          // 倍速选项
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: controller.speeds.length,
              separatorBuilder: (context, index) => const SizedBox(height: 8),
              itemBuilder: (ctx, index) {
                double speed = controller.speeds[index];
                bool isSelected = controller.curSpeedIndex.value == index;
                return _buildSpeedOption(speed, isSelected, index);
              },
            ),
          ),
        ],
      ),
    );
  }

  /// 构建倍速选项
  Widget _buildSpeedOption(double speed, bool isSelected, int index) {
    return TweenAnimationBuilder<double>(
      duration: Duration(milliseconds: 200 + (index * 50)),
      tween: Tween(begin: 0.0, end: 1.0),
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(20 * (1 - value), 0),
          child: Opacity(opacity: value, child: child),
        );
      },
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            controller.setSpeed(index);
          },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppColors.primary.withValues(alpha: 0.1)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: isSelected
                  ? Border.all(color: AppColors.primary, width: 1)
                  : null,
            ),
            child: Row(
              children: [
                if (isSelected)
                  Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.primary,
                    size: 16,
                  ),
                if (isSelected) const SizedBox(width: 8),
                Text(
                  '${speed}X',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.textPrimary,
                    fontWeight: isSelected
                        ? FontWeight.w600
                        : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget fillModeWidget() {
    return GetBuilder<PlayerController>(
      builder: (controller) {
        return Positioned.fill(
          child: Obx(
            () => !(controller.isShowFillMode.value)
                ? const SizedBox.shrink()
                : _buildFloatingPanel(
                    child: _buildFillModePanel(),
                    onTapOutside: () {
                      HapticFeedback.lightImpact();
                      controller.isShowFillMode.value = false;
                    },
                  ),
          ),
        );
      },
    );
  }

  /// 构建拉伸模式选择面板
  Widget _buildFillModePanel() {
    return Container(
      width: 180,
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 标题
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.aspect_ratio_rounded,
                  color: AppColors.primary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  '拉伸模式',
                  style: AppTextStyles.bodyLarge.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          // 模式选项
          ListView.separated(
            shrinkWrap: true,
            padding: const EdgeInsets.all(12),
            itemCount: controller.fillModes.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (ctx, index) {
              String mode = controller.fillModes[index];
              bool isSelected = controller.curFillModeIndex.value == index;
              return _buildFillModeOption(mode, isSelected, index);
            },
          ),
        ],
      ),
    );
  }

  /// 构建拉伸模式选项
  Widget _buildFillModeOption(String mode, bool isSelected, int index) {
    return TweenAnimationBuilder<double>(
      duration: Duration(milliseconds: 200 + (index * 50)),
      tween: Tween(begin: 0.0, end: 1.0),
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(20 * (1 - value), 0),
          child: Opacity(opacity: value, child: child),
        );
      },
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            controller.setFillMode(index);
          },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppColors.primary.withValues(alpha: 0.1)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: isSelected
                  ? Border.all(color: AppColors.primary, width: 1)
                  : null,
            ),
            child: Row(
              children: [
                if (isSelected)
                  Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.primary,
                    size: 16,
                  ),
                if (isSelected) const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    mode,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.textPrimary,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget episodeWidget() {
    return Positioned.fill(
      child: Obx(
        () => !(controller.isShowEpisode.value)
            ? const SizedBox.shrink()
            : _buildFloatingPanel(
                child: _buildEpisodePanel(),
                onTapOutside: () {
                  HapticFeedback.lightImpact();
                  controller.isShowEpisode.value = false;
                },
              ),
      ),
    );
  }

  /// 构建选集选择面板
  Widget _buildEpisodePanel() {
    return StatefulBuilder(
      builder: (context, setState) {
        // 创建 ScrollController 用于控制滚动位置
        final scrollController = ScrollController();

        // 在面板显示后滚动到当前选中的选集
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (scrollController.hasClients && controller.episodes.isNotEmpty) {
            // 计算当前选集的位置
            final currentIndex = controller.curEpisodeIndex.value;
            // 每个 item 高度约为 56 (padding 12 + 内容 32 + padding 12)
            // separator 高度为 8
            final itemHeight = 56.0;
            final separatorHeight = 8.0;
            final totalItemHeight = itemHeight + separatorHeight;

            // 计算目标滚动位置，让当前选集显示在可见区域中间
            final targetOffset =
                (currentIndex * totalItemHeight) -
                (400 - 60 - 24) / 2 + // 400是容器高度，60是标题高度，24是padding
                itemHeight / 2; // 让选中项居中

            // 确保滚动位置在有效范围内
            final maxScroll = scrollController.position.maxScrollExtent;
            final finalOffset = targetOffset.clamp(0.0, maxScroll);

            // 执行滚动动画
            scrollController.animateTo(
              finalOffset,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
            );
          }
        });

        return Container(
          width: 280,
          height: 400,
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 标题
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.playlist_play_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '选集',
                      style: AppTextStyles.bodyLarge.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${controller.curEpisodeIndex.value + 1}/${controller.episodes.length}',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              // 剧集列表
              Expanded(
                child: ListView.separated(
                  controller: scrollController,
                  padding: const EdgeInsets.all(12),
                  itemCount: controller.episodes.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 8),
                  itemBuilder: (ctx, index) {
                    MovieEpisodeEntity episode = controller.episodes[index];
                    bool isSelected = controller.curEpisodeIndex.value == index;
                    return _buildEpisodeOption(episode, isSelected, index);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// 构建剧集选项
  Widget _buildEpisodeOption(
    MovieEpisodeEntity episode,
    bool isSelected,
    int index,
  ) {
    return TweenAnimationBuilder<double>(
      duration: Duration(milliseconds: 150 + (index * 30)),
      tween: Tween(begin: 0.0, end: 1.0),
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(20 * (1 - value), 0),
          child: Opacity(opacity: value, child: child),
        );
      },
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            controller.playChange(index: index);
          },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppColors.primary.withValues(alpha: 0.1)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: isSelected
                  ? Border.all(color: AppColors.primary, width: 1)
                  : null,
            ),
            child: Row(
              children: [
                // 集数标识
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Center(
                    child: Text(
                      '${index + 1}',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: isSelected ? Colors.white : AppColors.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // 剧集名称
                Expanded(
                  child: Text(
                    episode.name,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.textPrimary,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                // 选中标识
                if (isSelected)
                  Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.primary,
                    size: 20,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget skipSettingsWidget() {
    return Positioned.fill(
      child: Obx(
        () => !(controller.isShowSkipSettings.value)
            ? const SizedBox.shrink()
            : _buildFloatingPanel(
                child: _buildSkipSettingsPanel(),
                onTapOutside: () {
                  HapticFeedback.lightImpact();
                  controller.isShowSkipSettings.value = false;
                },
              ),
      ),
    );
  }

  /// 构建播放设置面板
  Widget _buildSkipSettingsPanel() {
    return Container(
      width: (Get.width - 32).clamp(280.0, 360.0),
      height: (Get.height - 32).clamp(300.0, 560.0),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 标题
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.settings_rounded,
                  color: AppColors.primary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  '播放设置',
                  style: AppTextStyles.bodyLarge.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: '关闭播放设置',
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    controller.isShowSkipSettings.value = false;
                  },
                  icon: Icon(
                    Icons.close_rounded,
                    color: AppColors.textSecondary,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
          // 设置内容 - 使用可滚动视图
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PlaybackSleepSettings(
                    timer: controller.sleepTimer,
                    onDurationSelected: controller.startSleepDuration,
                    onEndOfEpisodeSelected: controller.startSleepAtEpisodeEnd,
                    onCancel: () =>
                        controller.cancelSleepTimer(showMessage: true),
                  ),
                  const SizedBox(height: 16),
                  Divider(
                    color: AppColors.textSecondary.withValues(alpha: 0.18),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '片头片尾',
                    style: AppTextStyles.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // 跳过片头设置
                  _buildSkipSettingItem(
                    title: '跳过片头',
                    enabled: controller.skipStartEnabled.value,
                    seconds: controller.skipStartSeconds.value,
                    onToggle: (value) {
                      controller.updateSkipStartEnabled(value);
                    },
                    onSecondsChanged: (seconds) {
                      controller.updateSkipStartSeconds(seconds);
                    },
                  ),
                  const SizedBox(height: 16),
                  // 跳过片尾设置
                  _buildSkipSettingItem(
                    title: '跳过片尾',
                    enabled: controller.skipEndEnabled.value,
                    seconds: controller.skipEndSeconds.value,
                    onToggle: (value) {
                      controller.updateSkipEndEnabled(value);
                    },
                    onSecondsChanged: (seconds) {
                      controller.updateSkipEndSeconds(seconds);
                    },
                  ),
                  const SizedBox(height: 24),
                  // 快速设置按钮
                  _buildQuickSettings(),
                  // 添加底部间距，确保内容不会被遮挡
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建跳过设置项
  Widget _buildSkipSettingItem({
    required String title,
    required bool enabled,
    required int seconds,
    required ValueChanged<bool> onToggle,
    required ValueChanged<int> onSecondsChanged,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.textSecondary.withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: AppTextStyles.bodyLarge.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              Switch(
                value: enabled,
                onChanged: onToggle,
                activeThumbColor: AppColors.primary,
              ),
            ],
          ),
          if (enabled) ...[
            const SizedBox(height: 12),
            Text(
              '跳过时长: ${_formatTime(seconds)}',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Slider(
              value: seconds.toDouble(),
              min: 0,
              max: 300, // 最大5分钟
              divisions: 60,
              activeColor: AppColors.primary,
              onChanged: (value) {
                onSecondsChanged(value.round());
              },
            ),
            // 快速设置按钮
            Row(
              children: [
                _buildQuickTimeButton('30秒', 30, seconds, onSecondsChanged),
                const SizedBox(width: 8),
                _buildQuickTimeButton('60秒', 60, seconds, onSecondsChanged),
                const SizedBox(width: 8),
                _buildQuickTimeButton('90秒', 90, seconds, onSecondsChanged),
                const SizedBox(width: 8),
                _buildQuickTimeButton('120秒', 120, seconds, onSecondsChanged),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// 构建快速时间按钮
  Widget _buildQuickTimeButton(
    String text,
    int seconds,
    int currentSeconds,
    ValueChanged<int> onChanged,
  ) {
    bool isSelected = currentSeconds == seconds;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          onChanged(seconds);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : AppColors.background,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected
                  ? AppColors.primary
                  : AppColors.textSecondary.withValues(alpha: 0.2),
              width: 1,
            ),
          ),
          child: Text(
            text,
            style: AppTextStyles.bodySmall.copyWith(
              color: isSelected ? Colors.white : AppColors.textSecondary,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  /// 构建快速设置
  Widget _buildQuickSettings() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '快速设置',
          style: AppTextStyles.bodyMedium.copyWith(
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _buildQuickSettingButton('重置', Icons.refresh_rounded, () {
                HapticFeedback.lightImpact();
                controller.resetSkipSettings();
              }),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildQuickSettingButton('应用', Icons.check_rounded, () {
                HapticFeedback.lightImpact();
                controller.isShowSkipSettings.value = false;
                // 这里可以添加应用设置的逻辑
              }),
            ),
          ],
        ),
      ],
    );
  }

  /// 构建快速设置按钮
  Widget _buildQuickSettingButton(
    String text,
    IconData icon,
    VoidCallback onPressed,
  ) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppColors.primary.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: AppColors.primary, size: 16),
            const SizedBox(width: 6),
            Text(
              text,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 格式化时间显示
  String _formatTime(int seconds) {
    if (seconds < 60) {
      return '$seconds秒';
    } else {
      int minutes = seconds ~/ 60;
      int remainingSeconds = seconds % 60;
      if (remainingSeconds == 0) {
        return '$minutes分钟';
      } else {
        return '$minutes分$remainingSeconds秒';
      }
    }
  }

  /// 构建浮窗容器
  Widget _buildFloatingPanel({
    required Widget child,
    required VoidCallback onTapOutside,
  }) {
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 300),
      tween: Tween(begin: 0.0, end: 1.0),
      builder: (context, value, child) {
        return Opacity(opacity: value, child: child);
      },
      child: Container(
        color: Colors.black.withValues(alpha: 0.5),
        child: Row(
          children: [
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTapOutside,
              ),
            ),
            Align(alignment: Alignment.centerRight, child: child),
          ],
        ),
      ),
    );
  }

  Widget brightnessVolumeIndicator() {
    if (!GetPlatform.isMobile) return const SizedBox.shrink();
    return Obx(() {
      if (!controller.isShowBrightnessVolume.value) {
        return const SizedBox.shrink();
      }

      return Positioned(
        left: 0,
        right: 0,
        top: 0,
        bottom: 0,
        child: Center(
          child: TweenAnimationBuilder<double>(
            duration: const Duration(milliseconds: 300),
            tween: Tween(begin: 0.0, end: 1.0),
            builder: (context, value, child) {
              return Transform.scale(
                scale: 0.8 + (0.2 * value),
                child: Opacity(opacity: value, child: child),
              );
            },
            child: Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // 图标
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Icon(
                      controller.isAdjustBrightness.value
                          ? Icons.brightness_6_rounded
                          : Icons.volume_up_rounded,
                      color: AppColors.primary,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 16),
                  // 标题
                  Text(
                    controller.isAdjustBrightness.value ? '亮度' : '音量',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 20),
                  // 进度条
                  Container(
                    width: 140,
                    height: 6,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: controller.isAdjustBrightness.value
                          ? controller.brightnessProgress.value
                          : controller.volumeProgress.value,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  // 数值显示
                  Text(
                    '${((controller.isAdjustBrightness.value ? controller.brightnessProgress.value : controller.volumeProgress.value) * 100).round()}%',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }

  /// 快进/快退进度提示
  Widget seekProgressIndicator() {
    return Obx(() {
      // 屏幕滑动和桌面方向键快进/快退时显示
      if (!controller.isDragging.value &&
          !controller.isSeekPreviewVisible.value) {
        return const SizedBox.shrink();
      }

      final currentPosition =
          controller.progressBarPreviewPosition.value ?? controller.curPosition;
      final totalDuration = controller.playerValue?.duration ?? Duration.zero;

      return Positioned(
        left: 0,
        right: 0,
        // 定位在进度条上方
        bottom: controller.isFullScreen
            ? 100 + MediaQuery.of(Get.context!).padding.bottom
            : 80,
        child: Center(
          child: TweenAnimationBuilder<double>(
            duration: const Duration(milliseconds: 150),
            tween: Tween(begin: 0.0, end: 1.0),
            builder: (context, value, child) {
              return Transform.translate(
                offset: Offset(0, 10 * (1 - value)),
                child: Opacity(opacity: value, child: child),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.75),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 当前时间
                  Text(
                    currentPosition.toFormatString(),
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    ' / ',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: Colors.white.withValues(alpha: 0.5),
                    ),
                  ),
                  // 总时长
                  Text(
                    totalDuration.toFormatString(),
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget longPressSpeedHint() {
    return Obx(() {
      if (!controller.isShowLongPressSpeedHint.value) {
        return const SizedBox.shrink();
      }

      final bottomPadding = MediaQuery.of(Get.context!).padding.bottom;
      return Positioned(
        left: 0,
        right: 24,
        bottom: bottomPadding + 12,
        child: IgnorePointer(
          child: TweenAnimationBuilder<double>(
            duration: const Duration(milliseconds: 140),
            tween: Tween(begin: 0.0, end: 1.0),
            builder: (context, value, child) {
              return Opacity(
                opacity: value,
                child: Transform.translate(
                  offset: Offset(0, 8 * (1 - value)),
                  child: child,
                ),
              );
            },
            child: Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(left: 16),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.keyboard_double_arrow_down_rounded,
                        color: Colors.white,
                        size: 28,
                        shadows: [
                          Shadow(
                            color: Colors.black.withValues(alpha: 0.7),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                      const SizedBox(width: 6),
                      Text(
                        controller.longPressSpeedHintText.value,
                        style: AppTextStyles.bodyLarge.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          shadows: [
                            Shadow(
                              color: Colors.black.withValues(alpha: 0.8),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    // 监听PiP模式变化
    final pipService = PictureInPictureService();
    final isInPipMode = pipService.isInPipMode;

    return Scaffold(
      // PiP模式下移除AppBar
      backgroundColor: isInPipMode ? Colors.black : null,
      body: AnnotatedRegion(
        value: SystemUiOverlayStyle.light,
        child: Hero(
          tag: 'video_player',
          placeholderBuilder: (ctx, heroSize, child) {
            return Container(color: AppColors.background, child: child);
          },
          child: GetBuilder<PlayerController>(
            builder: (controller) {
              final playerController = controller.vodController;
              double aspectRatio = 16.0 / 9;
              if (playerController != null) {
                aspectRatio =
                    (playerController.value.size.width == 0 ||
                        playerController.value.size.height == 0)
                    ? 16 / 9.0
                    : playerController.value.aspectRatio;
              }
              return FocusableActionDetector(
                autofocus: true,
                shortcuts: _isDesktopPlatform
                    ? const <ShortcutActivator, Intent>{}
                    : {
                        const SingleActivator(LogicalKeyboardKey.enter):
                            VoidCallbackIntent(controller.onEnterFullScreen),
                        const SingleActivator(LogicalKeyboardKey.select):
                            VoidCallbackIntent(controller.onEnterFullScreen),
                        const SingleActivator(LogicalKeyboardKey.escape):
                            VoidCallbackIntent(controller.back),
                        const SingleActivator(LogicalKeyboardKey.goBack):
                            VoidCallbackIntent(controller.back),
                        const SingleActivator(LogicalKeyboardKey.arrowUp):
                            VoidCallbackIntent(controller.onTap),
                        const SingleActivator(LogicalKeyboardKey.arrowDown):
                            VoidCallbackIntent(controller.onTap),
                        const SingleActivator(LogicalKeyboardKey.space):
                            VoidCallbackIntent(controller.onDoubleTap),
                        const SingleActivator(LogicalKeyboardKey.arrowLeft):
                            VoidCallbackIntent(controller.onSeekBeforeSeconds),
                        const SingleActivator(LogicalKeyboardKey.arrowRight):
                            VoidCallbackIntent(controller.onSeekAfterSeconds),
                      },
                child: PopScope(
                  canPop: !controller.isFullScreen,
                  onPopInvokedWithResult: (didPop, result) {
                    if (!didPop) {
                      controller.back();
                    }
                  },
                  child: Container(
                    color: AppColors.black,
                    child: SafeArea(
                      top: controller.isFullScreen && aspectRatio > 1
                          ? false
                          : true,
                      bottom: false,
                      left: false,
                      right: false,
                      child: LayoutBuilder(
                        builder: (ctx, constraints) {
                          // 布局可能晚于外层构建，须一起读取当前状态和实例，避免切源时使用旧控制器。
                          final playerController = controller.vodController;
                          final playerState = controller.playerState.value;
                          final playerValue = playerController?.value;
                          final aspectRatio =
                              playerValue == null || playerValue.size.isEmpty
                              ? 16.0 / 9
                              : playerValue.aspectRatio;
                          final width = constraints.maxWidth;
                          final height = constraints.maxHeight;
                          final containerW = width;
                          final containerH = height;
                          var playerW = containerW;
                          var playerH = width / aspectRatio;
                          // 根据拉伸模式调整视频尺寸
                          switch (controller.curFillModeIndex.value) {
                            case 0: // 原始比例
                              if (playerH > containerH) {
                                playerH = containerH;
                                playerW = playerH * aspectRatio;
                              }
                              break;
                            case 1: // 拉伸铺满
                              playerW = containerW;
                              playerH = containerH;
                              break;
                            case 2: // 等比铺满
                              if (playerH > containerH) {
                                playerH = containerH;
                                playerW = playerH * aspectRatio;
                              } else {
                                playerW = containerW;
                                playerH = playerW / aspectRatio;
                              }
                              break;
                          }
                          final useCompactLayout = _usesCompactFullscreenLayout(
                            width: width,
                            height: height,
                          );
                          controller.updateLongPressGestureArea(
                            Size(containerW, containerH),
                          );
                          return Container(
                            color: AppColors.background,
                            width: containerW,
                            height: containerH,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Container(
                                  color: AppColors.black,
                                  alignment: Alignment.center,
                                  child: playerState == PlayerState.error
                                      ? ErrorAnimateWidget(
                                          onPressed: controller.replay,
                                        )
                                      : playerState == PlayerState.initial ||
                                            playerState ==
                                                PlayerState.loading ||
                                            playerController == null ||
                                            playerValue?.isInitialized != true
                                      ? Text(
                                          controller.episodes.isEmpty
                                              ? '暂无影视资源\n请更换资源'
                                              : '视频加载中...\n超过10秒请更换播放源\n如果有声音无画面请设置中切换播放器',
                                          style: AppTextStyles.bodySmall
                                              .copyWith(
                                                color: AppColors.textSecondary,
                                              ),
                                          textAlign: TextAlign.left,
                                        )
                                      : SizedBox(
                                          width: playerW,
                                          height: playerH,
                                          child: VideoPlayer(playerController),
                                        ),
                                ),
                                // 画中画状态覆盖层（仅iOS显示）
                                if (Platform.isIOS)
                                  Obx(() {
                                    // iOS：当画中画激活时显示覆盖层
                                    if (controller
                                            .pictureInPictureState
                                            .value ==
                                        PictureInPictureState.active) {
                                      return Container(
                                        color: AppColors.black.withValues(
                                          alpha: 0.8,
                                        ),
                                        alignment: Alignment.center,
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              Icons
                                                  .picture_in_picture_alt_rounded,
                                              size: 64,
                                              color: AppColors.primary,
                                            ),
                                            const SizedBox(height: 16),
                                            Text(
                                              '画中画已启动',
                                              style: AppTextStyles.headlineSmall
                                                  .copyWith(
                                                    color:
                                                        AppColors.textPrimary,
                                                  ),
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              '视频正在画中画窗口中播放',
                                              style: AppTextStyles.bodyMedium
                                                  .copyWith(
                                                    color:
                                                        AppColors.textSecondary,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }
                                    return const SizedBox.shrink();
                                  }),
                                // PiP模式下隐藏所有控制UI
                                if (!isInPipMode) ...[
                                  // 加载时保留手势；错误时让出点击，避免挡住下层的重试入口。
                                  if (playerState != PlayerState.error)
                                    MouseRegion(
                                      onEnter: (_) => controller
                                          .revealControlBarFromPointer(),
                                      onHover: (_) => controller
                                          .revealControlBarFromPointer(),
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.translucent,
                                        onTap: controller.onTap,
                                        onDoubleTap: controller.onDoubleTap,
                                        onHorizontalDragStart:
                                            controller.onHorizontalDragStart,
                                        onHorizontalDragUpdate:
                                            controller.onHorizontalDragUpdate,
                                        onHorizontalDragEnd:
                                            controller.onHorizontalDragEnd,
                                        onVerticalDragStart:
                                            GetPlatform.isMobile
                                            ? controller.onVerticalDragStart
                                            : null,
                                        onVerticalDragUpdate:
                                            GetPlatform.isMobile
                                            ? controller.onVerticalDragUpdate
                                            : null,
                                        onVerticalDragEnd: GetPlatform.isMobile
                                            ? controller.onVerticalDragEnd
                                            : null,
                                        onLongPressStart:
                                            controller.onLongPressStart,
                                        onLongPressMoveUpdate:
                                            controller.onLongPressMoveUpdate,
                                        onLongPressEnd:
                                            controller.onLongPressEnd,
                                        onLongPressCancel:
                                            controller.onLongPressCancel,
                                        onLongPress: controller.onLongPress,
                                        child: Container(
                                          color: Colors.transparent,
                                        ),
                                      ),
                                    ),
                                  if (!controller.isLock)
                                    topBar(useCompactLayout: useCompactLayout),
                                  if (controller.isInitialized) ...[
                                    if (!controller.isLock)
                                      bottomBar(
                                        useCompactLayout: useCompactLayout,
                                      ),
                                    speedWidget(),
                                    fillModeWidget(),
                                    episodeWidget(),
                                    skipSettingsWidget(),
                                    sideControls(),
                                    brightnessVolumeIndicator(),
                                    seekProgressIndicator(),
                                    longPressSpeedHint(),
                                  ],
                                ],

                                // 弹幕层
                                if (controller.supportsDanmaku)
                                  _buildDanmakuLayer(),

                                // 弹幕输入面板
                                if (controller.isFullScreen)
                                  _buildDanmakuInputPanel(),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// 构建弹幕显示层
  Widget _buildDanmakuLayer() {
    return Obx(() {
      // 只在弹幕开关开启且有弹幕数据时显示
      if (!controller.isDanmakuEnabled.value ||
          !controller.hasDanmakuData.value) {
        return const SizedBox.shrink();
      }

      return Positioned.fill(
        child: IgnorePointer(
          child: DanmakuScreen(
            createdController: controller.onDanmakuControllerCreated,
            option: DanmakuOption(
              fontSize: 16,
              opacity: 0.9,
              duration: 8,
              area: 0.3,
            ),
          ),
        ),
      );
    });
  }

  /// 构建弹幕输入面板
  Widget _buildDanmakuInputPanel() {
    return Positioned.fill(
      child: Obx(
        () => !controller.isShowDanmakuInput.value
            ? const SizedBox.shrink()
            : _buildFloatingPanel(
                child: _buildDanmakuInput(),
                onTapOutside: () {
                  HapticFeedback.lightImpact();
                  controller.isShowDanmakuInput.value = false;
                },
              ),
      ),
    );
  }

  /// 构建弹幕输入框
  Widget _buildDanmakuInput() {
    final TextEditingController textController = TextEditingController();

    return Container(
      width: 320,
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 标题栏
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.send_rounded, color: AppColors.primary, size: 20),
                const SizedBox(width: 8),
                Text(
                  '发送弹幕',
                  style: AppTextStyles.bodyLarge.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: '关闭弹幕输入',
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    controller.isShowDanmakuInput.value = false;
                  },
                  icon: Icon(
                    Icons.close_rounded,
                    color: AppColors.textSecondary,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
          // 输入框区域
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 提示文字
                Text(
                  '仅本地显示，不会上传到服务器',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                // 输入框
                TextField(
                  controller: textController,
                  autofocus: true,
                  maxLength: 50,
                  decoration: InputDecoration(
                    hintText: '输入弹幕内容...',
                    filled: true,
                    fillColor: AppColors.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    counterStyle: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                // 发送按钮
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton(
                    onPressed: () {
                      final text = textController.text.trim();
                      if (text.isNotEmpty) {
                        HapticFeedback.lightImpact();
                        controller.sendUserDanmaku(text);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.onPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.send_rounded, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          '发送弹幕',
                          style: AppTextStyles.bodyLarge.copyWith(
                            fontWeight: FontWeight.bold,
                            color: AppColors.onPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
