import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../design/colors/color_font.dart';
import '../../../common/liquid_glass_widget.dart';
import '../controllers/danmaku_controller.dart';

class DanmakuView extends GetView<DanmakuController> {
  const DanmakuView({super.key});

  @override
  Widget build(BuildContext context) {
    return GetX<DanmakuController>(
      builder: (controller) {
        return CupertinoPageScaffold(
          backgroundColor: AppColors.background,
          navigationBar: controller.isNavBarVisible.value
              ? CupertinoNavigationBar(
                  backgroundColor: AppColors.background,
                  border: Border(
                    bottom: BorderSide(color: AppColors.divider, width: 0.5),
                  ),
                  middle: Text(
                    '手持弹幕',
                    style: AppTextStyle.headlineSmall.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  leading: LiquidGlassBackButton(
                    color: AppColors.textPrimary,
                    onTap: () => Get.back(),
                  ),
                  trailing: LiquidGlassButton(
                    label: controller.isShowing.value ? '停止' : '开始',
                    onTap: () {
                      if (controller.isShowing.value) {
                        controller.stopDanmaku();
                      } else {
                        controller.startDanmaku();
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: controller.isShowing.value
                            ? AppColors.error
                            : AppColors.primary,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        controller.isShowing.value ? '停止' : '开始',
                        style: AppTextStyle.bodySmall.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                )
              : null,
          child: SafeArea(
            child: Stack(
              children: [
                // 弹幕显示区域（全屏）
                _buildDanmakuDisplay(controller),

                // 控制面板（仅在未显示时显示）
                if (!controller.isShowing.value)
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    top: 0,
                    child: _buildControlPanel(controller),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  // 弹幕显示区域
  Widget _buildDanmakuDisplay(DanmakuController controller) {
    return GestureDetector(
      onTap: () {
        // 只有在显示弹幕时才响应点击
        if (controller.isShowing.value) {
          controller.toggleNavBar();
        }
      },
      child: Container(
        width: double.infinity,
        height: double.infinity,
        color: controller.currentBackgroundColor,
        child: Stack(
          children: [
            // 弹幕文本
            if (controller.isShowing.value &&
                controller.danmakuText.value.isNotEmpty)
              _buildDanmakuText(controller),
          ],
        ),
      ),
    );
  }

  // 弹幕文本
  Widget _buildDanmakuText(DanmakuController controller) {
    Widget textWidget = Text(
      controller.danmakuText.value,
      style: TextStyle(
        fontSize: controller.fontSize.value,
        fontWeight: FontWeight.bold,
        color: controller.currentTextColor,
        fontFeatures: const [FontFeature.tabularFigures()],
        letterSpacing: 2.0,
        decoration: TextDecoration.none,
      ),
      textAlign: TextAlign.center,
    );

    switch (controller.mode.value) {
      case DanmakuMode.scroll:
        return Positioned(
          left: controller.scrollPosition.value,
          top: Get.height / 2 - controller.fontSize.value / 2,
          child: textWidget,
        );
      case DanmakuMode.static:
        return Center(child: textWidget);
      case DanmakuMode.flash:
        return Center(
          child: AnimatedOpacity(
            opacity: controller.isFlashing.value ? 1.0 : 0.3,
            duration: const Duration(milliseconds: 100),
            child: textWidget,
          ),
        );
    }
  }

  // 控制面板
  Widget _buildControlPanel(DanmakuController controller) {
    return Container(
      height: Get.height * 0.5, // 限制高度为屏幕的一半
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: Column(
        children: [
          // 拖拽指示器
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.textTertiary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // 可滚动内容
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  // 文本输入
                  _buildTextInput(controller),

                  const SizedBox(height: 20),

                  // 模式选择
                  _buildModeSelector(controller),

                  const SizedBox(height: 20),

                  // 预设文本
                  _buildPresetTexts(controller),

                  const SizedBox(height: 20),

                  // 字体大小
                  _buildFontSizeSlider(controller),

                  const SizedBox(height: 20),

                  // 滚动速度（仅滚动模式）
                  if (controller.mode.value == DanmakuMode.scroll)
                    _buildScrollSpeedSlider(controller),

                  const SizedBox(height: 20),

                  // 颜色设置
                  _buildColorSettings(controller),

                  const SizedBox(height: 20), // 底部额外间距
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 文本输入
  Widget _buildTextInput(DanmakuController controller) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '弹幕内容',
            style: AppTextStyle.bodyMedium.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          CupertinoTextField(
            controller: TextEditingController(
              text: controller.danmakuText.value,
            ),
            onChanged: controller.setDanmakuText,
            placeholder: '输入要显示的弹幕内容...',
            placeholderStyle: AppTextStyle.bodyMedium.copyWith(
              color: AppColors.textTertiary,
            ),
            style: AppTextStyle.bodyMedium.copyWith(
              color: AppColors.textPrimary,
            ),
            decoration: null,
            maxLines: 3,
            minLines: 1,
          ),
        ],
      ),
    );
  }

  // 模式选择
  Widget _buildModeSelector(DanmakuController controller) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '显示模式',
            style: AppTextStyle.bodyMedium.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: DanmakuMode.values.map((mode) {
              final isSelected = controller.mode.value == mode;
              return Expanded(
                child: GestureDetector(
                  onTap: () => controller.switchMode(mode),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primary
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.divider,
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          _getModeIcon(mode),
                          color: isSelected
                              ? Colors.white
                              : AppColors.textPrimary,
                          size: 20,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _getModeName(mode),
                          style: AppTextStyle.bodySmall.copyWith(
                            color: isSelected
                                ? Colors.white
                                : AppColors.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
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

  // 预设文本
  Widget _buildPresetTexts(DanmakuController controller) {
    return Container(
      padding: const EdgeInsets.all(16),
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '快速选择',
            style: AppTextStyle.bodyMedium.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: controller.presetTexts.map((text) {
              return GestureDetector(
                onTap: () => controller.usePresetText(text),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Text(
                    text,
                    style: AppTextStyle.bodySmall.copyWith(
                      color: AppColors.textPrimary,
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

  // 字体大小滑块
  Widget _buildFontSizeSlider(DanmakuController controller) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '字体大小',
                style: AppTextStyle.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                '${controller.fontSize.value.toInt()}',
                style: AppTextStyle.bodyMedium.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          CupertinoSlider(
            value: controller.fontSize.value,
            min: 20.0,
            max: 120.0,
            onChanged: controller.setFontSize,
            activeColor: AppColors.primary,
          ),
        ],
      ),
    );
  }

  // 滚动速度滑块
  Widget _buildScrollSpeedSlider(DanmakuController controller) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '滚动速度',
                style: AppTextStyle.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                controller.scrollSpeed.value.toStringAsFixed(1),
                style: AppTextStyle.bodyMedium.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          CupertinoSlider(
            value: controller.scrollSpeed.value,
            min: 0.5,
            max: 10.0,
            onChanged: controller.setScrollSpeed,
            activeColor: AppColors.primary,
          ),
        ],
      ),
    );
  }

  // 颜色设置
  Widget _buildColorSettings(DanmakuController controller) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '颜色设置',
            style: AppTextStyle.bodyMedium.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 16),

          // 文本颜色
          Text(
            '文字颜色',
            style: AppTextStyle.bodySmall.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 40,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: controller.textColors.length,
              itemBuilder: (context, index) {
                final colorData = controller.textColors[index];
                final isSelected = controller.textColorIndex.value == index;

                return GestureDetector(
                  onTap: () => controller.setTextColor(index),
                  child: Container(
                    width: 40,
                    height: 40,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: colorData['color'],
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.divider,
                        width: isSelected ? 3 : 1,
                      ),
                    ),
                    child: isSelected
                        ? Icon(
                            Icons.check,
                            color: colorData['color'] == Colors.white
                                ? Colors.black
                                : Colors.white,
                            size: 20,
                          )
                        : null,
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 16),

          // 背景颜色
          Text(
            '背景颜色',
            style: AppTextStyle.bodySmall.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 40,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: controller.backgroundColors.length,
              itemBuilder: (context, index) {
                final colorData = controller.backgroundColors[index];
                final isSelected =
                    controller.backgroundColorIndex.value == index;

                return GestureDetector(
                  onTap: () => controller.setBackgroundColor(index),
                  child: Container(
                    width: 40,
                    height: 40,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: colorData['color'],
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.divider,
                        width: isSelected ? 3 : 1,
                      ),
                    ),
                    child: isSelected
                        ? Icon(
                            Icons.check,
                            color: colorData['color'] == Colors.transparent
                                ? AppColors.primary
                                : Colors.white,
                            size: 20,
                          )
                        : null,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // 获取模式图标
  IconData _getModeIcon(DanmakuMode mode) {
    switch (mode) {
      case DanmakuMode.scroll:
        return Icons.swipe;
      case DanmakuMode.static:
        return Icons.stop;
      case DanmakuMode.flash:
        return Icons.flash_on;
    }
  }

  // 获取模式名称
  String _getModeName(DanmakuMode mode) {
    switch (mode) {
      case DanmakuMode.scroll:
        return '滚动';
      case DanmakuMode.static:
        return '静态';
      case DanmakuMode.flash:
        return '闪烁';
    }
  }
}
