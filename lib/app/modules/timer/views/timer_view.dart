import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:get/get.dart';

import '../../../design/tokens/zh_colors.dart';
import '../../../design/components/zh_icon_button.dart';
import '../../../design/colors/color_font.dart';
import '../controllers/timer_controller.dart';

class TimerView extends GetView<TimerController> {
  const TimerView({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: AppColors.background,
      navigationBar: CupertinoNavigationBar(
        backgroundColor: AppColors.background,
        border: Border(
          bottom: BorderSide(color: AppColors.divider, width: 0.5),
        ),
        middle: Text(
          '倒计时/计时器',
          style: AppTextStyle.headlineSmall.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        leading: ZhIconButton(
          icon: Icons.arrow_back_rounded,
          tooltip: '返回',
          onPressed: () => Get.back(),
        ),
      ),
      child: SafeArea(
        child: GetX<TimerController>(
          builder: (controller) {
            return Column(
              children: [
                // 模式切换
                _buildModeSelector(controller),

                // 主计时区域
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        // 时间显示
                        _buildTimeDisplay(controller),

                        const SizedBox(height: 30),

                        // 进度条（仅倒计时模式）
                        if (controller.mode.value == TimerMode.countdown)
                          _buildProgressBar(controller),

                        const SizedBox(height: 30),

                        // 状态文本
                        _buildStatusText(controller),

                        const SizedBox(height: 40),

                        // 控制按钮
                        _buildControlButtons(controller),

                        const SizedBox(height: 30),

                        // 预设时间（仅倒计时模式）
                        if (controller.mode.value == TimerMode.countdown)
                          _buildPresetTimes(controller),

                        const SizedBox(height: 30),

                        // 自定义时间设置（仅倒计时模式）
                        if (controller.mode.value == TimerMode.countdown)
                          _buildCustomTimeSetter(controller),

                        const SizedBox(height: 30),

                        // 提示设置
                        _buildAlertSettings(context, controller),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  // 模式选择器
  Widget _buildModeSelector(TimerController controller) {
    return Container(
      height: 50,
      margin: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => controller.switchMode(),
              child: Container(
                margin: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: controller.mode.value == TimerMode.countdown
                      ? AppColors.primary
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Text(
                    '倒计时',
                    style: AppTextStyle.bodyMedium.copyWith(
                      color: controller.mode.value == TimerMode.countdown
                          ? AppColors.white
                          : AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => controller.switchMode(),
              child: Container(
                margin: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: controller.mode.value == TimerMode.stopwatch
                      ? AppColors.primary
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Text(
                    '计时器',
                    style: AppTextStyle.bodyMedium.copyWith(
                      color: controller.mode.value == TimerMode.stopwatch
                          ? AppColors.white
                          : AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 时间显示
  Widget _buildTimeDisplay(TimerController controller) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.divider),
        boxShadow: [
          BoxShadow(
            color: AppColors.mask.withValues(alpha: 0.1),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            controller.timeDisplay,
            style: AppTextStyle.displayLarge.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w300,
              fontFeatures: const [FontFeature.tabularFigures()],
              letterSpacing: 2.0,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            controller.mode.value == TimerMode.countdown ? '倒计时' : '计时器',
            style: AppTextStyle.bodyLarge.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // 进度条
  Widget _buildProgressBar(TimerController controller) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: [
          Text(
            '进度',
            style: AppTextStyle.bodyMedium.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: controller.progress,
            backgroundColor: AppColors.background,
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
            minHeight: 8,
          ),
          const SizedBox(height: 8),
          Text(
            '${(controller.progress * 100).toInt()}%',
            style: AppTextStyle.bodySmall.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }

  // 状态文本
  Widget _buildStatusText(TimerController controller) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.divider),
      ),
      child: Text(
        controller.statusText,
        style: AppTextStyle.bodyMedium.copyWith(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  // 控制按钮
  Widget _buildControlButtons(TimerController controller) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        // 重置按钮
        _buildControlButton(
          icon: CupertinoIcons.refresh,
          label: '重置',
          onTap: controller.reset,
          color: AppColors.textSecondary,
        ),

        // 开始/暂停按钮
        _buildControlButton(
          icon: controller.isRunning.value
              ? CupertinoIcons.pause_fill
              : CupertinoIcons.play_fill,
          label: controller.isRunning.value ? '暂停' : '开始',
          onTap: controller.toggleTimer,
          color: controller.isRunning.value
              ? AppColors.error
              : AppColors.primary,
          isPrimary: true,
        ),
      ],
    );
  }

  // 控制按钮组件
  Widget _buildControlButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required Color color,
    bool isPrimary = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: isPrimary ? 120 : 100,
        height: isPrimary ? 120 : 100,
        decoration: BoxDecoration(
          color: isPrimary ? color : AppColors.cardBackground,
          borderRadius: BorderRadius.circular(isPrimary ? 60 : 20),
          border: Border.all(
            color: isPrimary ? Colors.transparent : AppColors.divider,
          ),
          boxShadow: isPrimary
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.3),
                    blurRadius: 15,
                    offset: const Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: isPrimary ? 32 : 24,
              color: isPrimary ? AppColors.white : color,
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: AppTextStyle.bodySmall.copyWith(
                color: isPrimary ? AppColors.white : AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 预设时间
  Widget _buildPresetTimes(TimerController controller) {
    return Container(
      padding: const EdgeInsets.all(20),
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '快速设置',
            style: AppTextStyle.bodyLarge.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: controller.presetTimes.map((preset) {
              return GestureDetector(
                onTap: () => controller.setPresetTime(preset['seconds']),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Text(
                    preset['name'],
                    style: AppTextStyle.bodySmall.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // 自定义时间设置
  Widget _buildCustomTimeSetter(TimerController controller) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '自定义时间',
            style: AppTextStyle.bodyLarge.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildTimeInput(
                  label: '小时',
                  value: controller.hours.value,
                  onChanged: (value) {
                    controller.setCustomTime(
                      value,
                      controller.minutes.value,
                      controller.seconds.value,
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildTimeInput(
                  label: '分钟',
                  value: controller.minutes.value,
                  onChanged: (value) {
                    controller.setCustomTime(
                      controller.hours.value,
                      value,
                      controller.seconds.value,
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildTimeInput(
                  label: '秒',
                  value: controller.seconds.value,
                  onChanged: (value) {
                    controller.setCustomTime(
                      controller.hours.value,
                      controller.minutes.value,
                      value,
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // 时间输入组件
  Widget _buildTimeInput({
    required String label,
    required int value,
    required Function(int) onChanged,
  }) {
    return Column(
      children: [
        Text(
          label,
          style: AppTextStyle.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 50,
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.divider),
          ),
          child: CupertinoPicker(
            itemExtent: 30,
            onSelectedItemChanged: onChanged,
            children: List.generate(60, (index) {
              return Center(
                child: Text(
                  index.toString().padLeft(2, '0'),
                  style: AppTextStyle.bodyMedium.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }

  // 提示设置
  Widget _buildAlertSettings(BuildContext context, TimerController controller) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '提示设置',
            style: AppTextStyle.bodyLarge.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),

          // 震动设置
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    CupertinoIcons.device_phone_portrait,
                    color: AppColors.textPrimary,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '震动提示',
                    style: AppTextStyle.bodyMedium.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              Switch(
                value: controller.enableVibration.value,
                onChanged: (value) => controller.toggleVibration(),
                activeThumbColor: ZhColors.of(context).brand,
              ),
            ],
          ),

          const SizedBox(height: 16),

          // 声音设置
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    CupertinoIcons.speaker_2,
                    color: AppColors.textPrimary,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '声音提示',
                    style: AppTextStyle.bodyMedium.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              Switch(
                value: controller.enableSound.value,
                onChanged: (value) => controller.toggleSound(),
                activeThumbColor: ZhColors.of(context).brand,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
