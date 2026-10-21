import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

enum TimerMode {
  countdown, // 倒计时
  stopwatch, // 计时器
}

class TimerController extends GetxController {
  // 计时器模式
  Rx<TimerMode> mode = TimerMode.countdown.obs;

  // 计时器状态
  RxBool isRunning = false.obs;
  RxBool isPaused = false.obs;

  // 时间相关
  RxInt totalSeconds = 0.obs; // 总秒数
  RxInt currentSeconds = 0.obs; // 当前秒数
  RxInt hours = 0.obs;
  RxInt minutes = 0.obs;
  RxInt seconds = 0.obs;

  // 计时器
  Timer? _timer;

  // 提示设置
  RxBool enableVibration = true.obs;
  RxBool enableSound = true.obs;

  // 预设时间选项（秒）
  final List<Map<String, dynamic>> presetTimes = [
    {'name': '1分钟', 'seconds': 60},
    {'name': '5分钟', 'seconds': 300},
    {'name': '10分钟', 'seconds': 600},
    {'name': '15分钟', 'seconds': 900},
    {'name': '20分钟', 'seconds': 1200},
    {'name': '25分钟', 'seconds': 1500},
    {'name': '30分钟', 'seconds': 1800},
    {'name': '45分钟', 'seconds': 2700},
    {'name': '1小时', 'seconds': 3600},
    {'name': '2小时', 'seconds': 7200},
  ];

  @override
  void onInit() {
    super.onInit();
    // 默认设置为5分钟倒计时
    _setTime(300);
  }

  @override
  void onClose() {
    _timer?.cancel();
    super.onClose();
  }

  // 设置时间
  void _setTime(int totalSecs) {
    totalSeconds.value = totalSecs;
    currentSeconds.value = totalSecs;
    _updateTimeDisplay();
  }

  // 更新时间显示
  void _updateTimeDisplay() {
    final secs = mode.value == TimerMode.countdown
        ? currentSeconds.value
        : totalSeconds.value - currentSeconds.value;

    hours.value = secs ~/ 3600;
    minutes.value = (secs % 3600) ~/ 60;
    seconds.value = secs % 60;
  }

  // 切换模式
  void switchMode() {
    mode.value = mode.value == TimerMode.countdown
        ? TimerMode.stopwatch
        : TimerMode.countdown;

    // 重置计时器
    reset();
  }

  // 开始/暂停
  void toggleTimer() {
    if (isRunning.value) {
      pauseTimer();
    } else {
      startTimer();
    }
  }

  // 开始计时
  void startTimer() {
    if (mode.value == TimerMode.countdown && currentSeconds.value <= 0) {
      return; // 倒计时已结束
    }

    isRunning.value = true;
    isPaused.value = false;

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mode.value == TimerMode.countdown) {
        // 倒计时模式
        if (currentSeconds.value > 0) {
          currentSeconds.value--;
          _updateTimeDisplay();
        } else {
          // 倒计时结束
          _timer?.cancel();
          isRunning.value = false;
          _showTimerComplete();
        }
      } else {
        // 计时器模式
        currentSeconds.value++;
        _updateTimeDisplay();
      }
    });
  }

  // 暂停计时
  void pauseTimer() {
    isRunning.value = false;
    isPaused.value = true;
    _timer?.cancel();
  }

  // 重置计时器
  void reset() {
    _timer?.cancel();
    isRunning.value = false;
    isPaused.value = false;

    if (mode.value == TimerMode.countdown) {
      currentSeconds.value = totalSeconds.value;
    } else {
      currentSeconds.value = 0;
    }

    _updateTimeDisplay();
  }

  // 设置预设时间
  void setPresetTime(int seconds) {
    if (mode.value == TimerMode.countdown) {
      _setTime(seconds);
    }
  }

  // 手动设置时间
  void setCustomTime(int h, int m, int s) {
    final totalSecs = h * 3600 + m * 60 + s;
    if (totalSecs > 0) {
      _setTime(totalSecs);
    }
  }

  // 显示计时完成提示
  void _showTimerComplete() {
    // 震动提示
    if (enableVibration.value) {
      _triggerVibration();
    }

    // 声音提示
    if (enableSound.value) {
      _playAlertSound();
    }

    // 显示通知
    Get.snackbar(
      '计时完成',
      mode.value == TimerMode.countdown ? '倒计时已结束！' : '计时器已停止！',
      snackPosition: SnackPosition.TOP,
      backgroundColor: Get.theme.colorScheme.primary,
      colorText: Colors.white,
      duration: const Duration(seconds: 3),
    );
  }

  // 触发震动
  void _triggerVibration() {
    try {
      HapticFeedback.heavyImpact();
      // 连续震动3次
      Future.delayed(const Duration(milliseconds: 200), () {
        HapticFeedback.heavyImpact();
      });
      Future.delayed(const Duration(milliseconds: 400), () {
        HapticFeedback.heavyImpact();
      });
    } catch (e) {
      print('震动失败: $e');
    }
  }

  // 播放提示音
  void _playAlertSound() async {
    try {
      // 使用系统默认提示音（避免与 audio_service 冲突）
      await SystemSound.play(SystemSoundType.alert);
    } catch (e) {
      print('播放提示音失败: $e');
    }
  }

  // 切换震动设置
  void toggleVibration() {
    enableVibration.value = !enableVibration.value;
  }

  // 切换声音设置
  void toggleSound() {
    enableSound.value = !enableSound.value;
  }

  // 获取时间显示字符串
  String get timeDisplay {
    if (hours.value > 0) {
      return '${hours.value.toString().padLeft(2, '0')}:${minutes.value.toString().padLeft(2, '0')}:${seconds.value.toString().padLeft(2, '0')}';
    } else {
      return '${minutes.value.toString().padLeft(2, '0')}:${seconds.value.toString().padLeft(2, '0')}';
    }
  }

  // 获取进度百分比（仅倒计时模式）
  double get progress {
    if (mode.value == TimerMode.countdown && totalSeconds.value > 0) {
      return currentSeconds.value / totalSeconds.value;
    }
    return 0.0;
  }

  // 获取状态文本
  String get statusText {
    if (mode.value == TimerMode.countdown) {
      if (isRunning.value) {
        return '倒计时中...';
      } else if (isPaused.value) {
        return '已暂停';
      } else if (currentSeconds.value <= 0) {
        return '倒计时结束';
      } else {
        return '准备开始';
      }
    } else {
      if (isRunning.value) {
        return '计时中...';
      } else if (isPaused.value) {
        return '已暂停';
      } else {
        return '准备开始';
      }
    }
  }
}
