import 'package:zhenhe/app_session.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';
import 'package:vibration/vibration.dart';
import 'package:device_info_plus/device_info_plus.dart';
// iOS 26+ 原生效果由 adaptive_platform_ui 提供

class AppUtil {
  /// 缓存的 iOS 主版本号（用于同步检测）
  static int? _cachedIOSMajorVersion;

  static bool isEmpty(dynamic obj) {
    bool? isNullOrEmpty = GetUtils.isNullOrBlank(obj);
    if (isNullOrEmpty == null) {
      return true;
    }
    return isNullOrEmpty;
  }

  static bool isLargeScreenDevice() {
    double screenWidth = getScreenWidth();
    bool isLargeScreenDevice = screenWidth >= 600;
    return isLargeScreenDevice;
  }

  static double getScreenWidth() {
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    return view.physicalSize.width / view.devicePixelRatio;
  }

  static String genUUID() {
    String uuid = Uuid().v4();
    logger.i('uuid is : $uuid');
    return uuid;
  }

  static void vibrateShort() async {
    if (await Vibration.hasVibrator() == true) {
      Vibration.vibrate(duration: 100); // 100ms 轻震动
    }
  }

  static void vibrateHeavy() async {
    if (await Vibration.hasAmplitudeControl() == true) {
      Vibration.vibrate(duration: 200, amplitude: 255); // 强震动
    } else {
      Vibration.vibrate(duration: 200); // 默认震动
    }
  }

  static void vibratePattern() async {
    if (await Vibration.hasCustomVibrationsSupport() == true) {
      Vibration.vibrate(
        pattern: [0, 200, 100, 300],
      ); // 等待0ms -> 震200ms -> 等100ms -> 震300ms
    }
  }

  /// 初始化 iOS 版本检测（应在应用启动时调用）
  static Future<void> initIOSVersionCheck() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) {
      _cachedIOSMajorVersion = 0;
      return;
    }

    try {
      final deviceInfo = DeviceInfoPlugin();
      final iosInfo = await deviceInfo.iosInfo;
      // systemVersion 格式如 "18.0" 或 "26.0"
      final versionString = iosInfo.systemVersion;
      final majorVersion = int.tryParse(versionString.split('.').first) ?? 0;
      _cachedIOSMajorVersion = majorVersion;
      logger.i('iOS version detected: $versionString (major: $majorVersion)');
    } catch (e) {
      logger.e('Failed to detect iOS version: $e');
      _cachedIOSMajorVersion = 0;
    }
  }

  /// 判断是否可用原生液态玻璃效果 (iOS 26+)
  /// 需要先调用 initIOSVersionCheck() 初始化
  static bool isNativeLiquidGlassAvailable() {
    return isNativeLiquidGlassAvailableFor(
      defaultTargetPlatform,
      _cachedIOSMajorVersion ?? 0,
    );
  }

  static bool isNativeLiquidGlassAvailableFor(
    TargetPlatform platform,
    int iosMajorVersion,
  ) => platform == TargetPlatform.iOS && iosMajorVersion >= 26;

  /// 获取缓存的 iOS 主版本号
  static int get cachedIOSMajorVersion => _cachedIOSMajorVersion ?? 0;
}
