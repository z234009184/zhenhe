import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../services/screen_awake_service.dart';

enum DanmakuMode {
  scroll, // 滚动模式
  static, // 静态模式
  flash, // 闪烁模式
}

class DanmakuController extends GetxController {
  static const String _screenAwakeOwnerId = 'danmaku';

  ScreenAwakeService get _screenAwakeService => Get.find<ScreenAwakeService>();

  // 弹幕文本
  RxString danmakuText = ''.obs;

  // 弹幕模式
  Rx<DanmakuMode> mode = DanmakuMode.scroll.obs;

  // 显示状态
  RxBool isShowing = false.obs;

  // 导航栏显示状态
  RxBool isNavBarVisible = true.obs;

  // 滚动相关
  RxDouble scrollPosition = 0.0.obs;
  Timer? _scrollTimer;

  // 闪烁相关
  RxBool isFlashing = false.obs;
  Timer? _flashTimer;

  // 字体大小
  RxDouble fontSize = 60.0.obs;

  // 滚动速度
  RxDouble scrollSpeed = 2.0.obs;

  // 颜色设置
  RxInt textColorIndex = 0.obs;
  RxInt backgroundColorIndex = 0.obs;

  // 预设颜色
  final List<Map<String, dynamic>> textColors = [
    {'name': '白色', 'color': Colors.white},
    {'name': '红色', 'color': Colors.red},
    {'name': '蓝色', 'color': Colors.blue},
    {'name': '绿色', 'color': Colors.green},
    {'name': '黄色', 'color': Colors.yellow},
    {'name': '紫色', 'color': Colors.purple},
    {'name': '橙色', 'color': Colors.orange},
    {'name': '粉色', 'color': Colors.pink},
  ];

  final List<Map<String, dynamic>> backgroundColors = [
    {'name': '透明', 'color': Colors.transparent},
    {'name': '黑色', 'color': Colors.black},
    {'name': '红色', 'color': Colors.red},
    {'name': '蓝色', 'color': Colors.blue},
    {'name': '绿色', 'color': Colors.green},
    {'name': '黄色', 'color': Colors.yellow},
    {'name': '紫色', 'color': Colors.purple},
    {'name': '橙色', 'color': Colors.orange},
  ];

  // 预设文本
  final List<String> presetTexts = [
    '加油！',
    '我爱你！',
    '生日快乐！',
    '恭喜！',
    '太棒了！',
    '支持！',
    '必胜！',
    '冲啊！',
    '666！',
    '牛逼！',
  ];

  @override
  void onClose() {
    _scrollTimer?.cancel();
    _flashTimer?.cancel();
    unawaited(
      _screenAwakeService.setOwner(_screenAwakeOwnerId, enabled: false),
    );
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    super.onClose();
  }

  // 设置弹幕文本
  void setDanmakuText(String text) {
    danmakuText.value = text;
  }

  // 切换模式
  void switchMode(DanmakuMode newMode) {
    mode.value = newMode;
    _stopAllAnimations();
  }

  // 开始显示弹幕
  void startDanmaku() {
    if (danmakuText.value.isEmpty) {
      Get.snackbar('提示', '请输入弹幕内容');
      return;
    }

    isShowing.value = true;
    isNavBarVisible.value = false; // 开始时隐藏导航栏

    // 启用横屏模式
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    // 保持屏幕常亮
    unawaited(_screenAwakeService.setOwner(_screenAwakeOwnerId, enabled: true));

    // 隐藏状态栏和导航栏（全屏）
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    _startAnimation();
  }

  // 停止显示弹幕
  void stopDanmaku() {
    isShowing.value = false;
    isNavBarVisible.value = true; // 停止时显示导航栏
    _stopAllAnimations();

    // 恢复竖屏模式
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

    // 禁用屏幕常亮
    unawaited(
      _screenAwakeService.setOwner(_screenAwakeOwnerId, enabled: false),
    );

    // 恢复状态栏和导航栏
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  // 开始动画
  void _startAnimation() {
    switch (mode.value) {
      case DanmakuMode.scroll:
        _startScrollAnimation();
        break;
      case DanmakuMode.static:
        // 静态模式不需要动画
        break;
      case DanmakuMode.flash:
        _startFlashAnimation();
        break;
    }
  }

  // 开始滚动动画
  void _startScrollAnimation() {
    _scrollTimer?.cancel();
    scrollPosition.value = 0.0;

    _scrollTimer = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      scrollPosition.value += scrollSpeed.value;

      // 重置位置，实现循环滚动
      if (scrollPosition.value > Get.width + 200) {
        scrollPosition.value = -200.0;
      }
    });
  }

  // 开始闪烁动画
  void _startFlashAnimation() {
    _flashTimer?.cancel();
    isFlashing.value = false;

    _flashTimer = Timer.periodic(const Duration(milliseconds: 500), (timer) {
      isFlashing.value = !isFlashing.value;
    });
  }

  // 停止所有动画
  void _stopAllAnimations() {
    _scrollTimer?.cancel();
    _flashTimer?.cancel();
    scrollPosition.value = 0.0;
    isFlashing.value = false;
  }

  // 设置字体大小
  void setFontSize(double size) {
    fontSize.value = size.clamp(20.0, 120.0);
  }

  // 设置滚动速度
  void setScrollSpeed(double speed) {
    scrollSpeed.value = speed.clamp(0.5, 10.0);
  }

  // 设置文本颜色
  void setTextColor(int index) {
    textColorIndex.value = index;
  }

  // 设置背景颜色
  void setBackgroundColor(int index) {
    backgroundColorIndex.value = index;
  }

  // 使用预设文本
  void usePresetText(String text) {
    danmakuText.value = text;
  }

  // 清空文本
  void clearText() {
    danmakuText.value = '';
  }

  // 切换导航栏显示状态
  void toggleNavBar() {
    isNavBarVisible.value = !isNavBarVisible.value;

    if (isNavBarVisible.value) {
      // 显示导航栏
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    } else {
      // 隐藏导航栏（全屏）
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
  }

  // 获取当前文本颜色
  Color get currentTextColor {
    return textColors[textColorIndex.value]['color'];
  }

  // 获取当前背景颜色
  Color get currentBackgroundColor {
    return backgroundColors[backgroundColorIndex.value]['color'];
  }

  // 获取模式名称
  String get modeName {
    switch (mode.value) {
      case DanmakuMode.scroll:
        return '滚动';
      case DanmakuMode.static:
        return '静态';
      case DanmakuMode.flash:
        return '闪烁';
    }
  }

  // 获取模式图标
  IconData get modeIcon {
    switch (mode.value) {
      case DanmakuMode.scroll:
        return Icons.swipe;
      case DanmakuMode.static:
        return Icons.stop;
      case DanmakuMode.flash:
        return Icons.flash_on;
    }
  }
}
