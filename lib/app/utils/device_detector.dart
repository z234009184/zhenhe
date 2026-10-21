import 'package:flutter/material.dart';
import 'package:device_info_plus/device_info_plus.dart';

/// 设备检测工具
/// 用于检测设备类型，支持移动端、平板、桌面端和TV端
class DeviceDetector {
  static final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();
  static bool? _isTVDevice;
  static bool? _isDesktopDevice;

  /// 检测是否为TV设备
  static Future<bool> isTVDevice(BuildContext context) async {
    if (_isTVDevice != null) return _isTVDevice!;

    try {
      if (Theme.of(context).platform == TargetPlatform.android) {
        final androidInfo = await _deviceInfo.androidInfo;
        // Android TV 检测
        _isTVDevice =
            androidInfo.systemFeatures.contains('android.software.leanback') ||
            androidInfo.systemFeatures.contains(
              'android.hardware.type.television',
            );
        return _isTVDevice!;
      } else if (Theme.of(context).platform == TargetPlatform.iOS) {
        final iosInfo = await _deviceInfo.iosInfo;
        // Apple TV 检测
        final model = iosInfo.model.toLowerCase();
        _isTVDevice = model.contains('appletv') || model.contains('apple tv');
        return _isTVDevice!;
      }
    } catch (e) {
      // 检测失败，返回false
    }

    _isTVDevice = false;
    return false;
  }

  /// 检测是否为桌面设备
  static Future<bool> isDesktopDevice(BuildContext context) async {
    if (_isDesktopDevice != null) return _isDesktopDevice!;

    try {
      final platform = Theme.of(context).platform;
      _isDesktopDevice =
          platform == TargetPlatform.linux ||
          platform == TargetPlatform.windows ||
          platform == TargetPlatform.macOS;
      return _isDesktopDevice!;
    } catch (e) {
      _isDesktopDevice = false;
      return false;
    }
  }

  /// 检测是否需要TV端适配
  /// 包括TV设备和桌面设备
  static Future<bool> needsTVAdaptation(BuildContext context) async {
    final isTV = await isTVDevice(context);
    final isDesktop = await isDesktopDevice(context);
    return isTV || isDesktop;
  }

  /// 同步检测（基于屏幕尺寸，用于向后兼容）
  static bool needsTVAdaptationSync(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isLargeScreen = size.width >= 600;
    final aspectRatio = size.width / size.height;
    final isWideScreen = aspectRatio >= 1.5;

    return isLargeScreen && isWideScreen;
  }

  /// 重置检测结果
  static void reset() {
    _isTVDevice = null;
    _isDesktopDevice = null;
  }
}
