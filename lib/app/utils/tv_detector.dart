import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:device_info_plus/device_info_plus.dart';

/// 设备类型枚举
enum DeviceType {
  mobile, // 移动设备
  tablet, // 平板设备
  desktop, // 桌面设备
  tv, // TV设备
  unknown, // 未知设备
}

/// 设备检测工具
/// 用于准确检测当前设备类型，支持移动端、平板、桌面端和TV端
class TVDetector {
  static DeviceType? _deviceType;
  static final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();

  /// 检测设备类型
  static Future<DeviceType> getDeviceType(BuildContext context) async {
    if (_deviceType != null) return _deviceType!;

    try {
      if (Theme.of(context).platform == TargetPlatform.android) {
        final androidInfo = await _deviceInfo.androidInfo;

        // Android TV 检测
        if (androidInfo.systemFeatures.contains('android.software.leanback') ||
            androidInfo.systemFeatures.contains(
              'android.hardware.type.television',
            )) {
          _deviceType = DeviceType.tv;
          return DeviceType.tv;
        }

        // Android 平板检测
        final size = MediaQuery.sizeOf(context);
        final diagonal = _getScreenDiagonal(size);
        if (diagonal >= 7.0) {
          _deviceType = DeviceType.tablet;
          return DeviceType.tablet;
        }

        _deviceType = DeviceType.mobile;
        return DeviceType.mobile;
      } else if (Theme.of(context).platform == TargetPlatform.iOS) {
        final iosInfo = await _deviceInfo.iosInfo;

        // Apple TV 检测
        final model = iosInfo.model.toLowerCase();
        if (model.contains('appletv') || model.contains('apple tv')) {
          _deviceType = DeviceType.tv;
          return DeviceType.tv;
        }

        // iPad 检测
        final size = MediaQuery.sizeOf(context);
        final diagonal = _getScreenDiagonal(size);
        if (diagonal >= 7.0 || iosInfo.model.toLowerCase().contains('ipad')) {
          _deviceType = DeviceType.tablet;
          return DeviceType.tablet;
        }

        _deviceType = DeviceType.mobile;
        return DeviceType.mobile;
      } else if (Theme.of(context).platform == TargetPlatform.linux ||
          Theme.of(context).platform == TargetPlatform.windows ||
          Theme.of(context).platform == TargetPlatform.macOS) {
        _deviceType = DeviceType.desktop;
        return DeviceType.desktop;
      }

      // 如果无法确定，基于屏幕尺寸判断
      _deviceType = _getDeviceTypeByScreenSize(context);
      return _deviceType!;
    } catch (e) {
      // 如果检测失败，回退到屏幕尺寸判断
      _deviceType = _getDeviceTypeByScreenSize(context);
      return _deviceType!;
    }
  }

  /// 基于屏幕尺寸判断设备类型
  static DeviceType _getDeviceTypeByScreenSize(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final diagonal = _getScreenDiagonal(size);

    if (diagonal >= 7.0) {
      // 大屏幕设备，可能是平板或TV
      if (size.width >= 1200 && size.height >= 800) {
        return DeviceType.tv;
      }
      return DeviceType.tablet;
    }

    return DeviceType.mobile;
  }

  /// 计算屏幕对角线尺寸（英寸）
  static double _getScreenDiagonal(Size size) {
    final devicePixelRatio =
        WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio;
    final physicalWidth = size.width * devicePixelRatio;
    final physicalHeight = size.height * devicePixelRatio;
    final diagonal =
        sqrt(physicalWidth * physicalWidth + physicalHeight * physicalHeight) /
        160; // 160 DPI
    return diagonal;
  }

  /// 检测是否为TV设备
  static Future<bool> isTVDevice(BuildContext context) async {
    final deviceType = await getDeviceType(context);
    return deviceType == DeviceType.tv;
  }

  /// 同步检测是否为TV设备（用于向后兼容）
  static bool isTVDeviceSync(BuildContext context) {
    if (_deviceType != null) return _deviceType == DeviceType.tv;

    // 同步检测的回退方案
    final size = MediaQuery.sizeOf(context);
    final isLargeScreen = size.width >= 1200;
    final aspectRatio = size.width / size.height;
    final isWideScreen = aspectRatio >= 1.5;

    return isLargeScreen && isWideScreen;
  }

  /// 检测是否为桌面设备
  static Future<bool> isDesktopDevice(BuildContext context) async {
    final deviceType = await getDeviceType(context);
    return deviceType == DeviceType.desktop;
  }

  /// 检测是否为平板设备
  static Future<bool> isTabletDevice(BuildContext context) async {
    final deviceType = await getDeviceType(context);
    return deviceType == DeviceType.tablet;
  }

  /// 检测是否为移动设备
  static Future<bool> isMobileDevice(BuildContext context) async {
    final deviceType = await getDeviceType(context);
    return deviceType == DeviceType.mobile;
  }

  /// 强制设置设备类型（用于测试）
  static void setDeviceType(DeviceType type) {
    _deviceType = type;
  }

  /// 重置检测结果
  static void reset() {
    _deviceType = null;
  }

  /// 获取设备类型名称
  static String getDeviceTypeName(DeviceType type) {
    switch (type) {
      case DeviceType.mobile:
        return '移动设备';
      case DeviceType.tablet:
        return '平板设备';
      case DeviceType.desktop:
        return '桌面设备';
      case DeviceType.tv:
        return 'TV设备';
      case DeviceType.unknown:
        return '未知设备';
    }
  }

  /// 获取TV端适配的字体大小
  static double getTVFontSize(BuildContext context, double baseSize) {
    if (!isTVDeviceSync(context)) return baseSize;

    final size = MediaQuery.sizeOf(context);
    final scaleFactor = (size.width / 1920).clamp(0.8, 1.5); // 基于1920p缩放
    return baseSize * scaleFactor;
  }

  /// 获取TV端适配的间距
  static double getTVSpacing(BuildContext context, double baseSpacing) {
    if (!isTVDeviceSync(context)) return baseSpacing;

    final size = MediaQuery.sizeOf(context);
    final scaleFactor = (size.width / 1920).clamp(0.8, 1.5);
    return baseSpacing * scaleFactor;
  }

  /// 获取TV端适配的按钮最小尺寸
  static Size getTVButtonSize(BuildContext context) {
    if (!isTVDeviceSync(context)) {
      return const Size(44, 44); // 移动端最小尺寸
    }

    final size = MediaQuery.sizeOf(context);
    final scaleFactor = (size.width / 1920).clamp(0.8, 1.5);
    return Size(60 * scaleFactor, 60 * scaleFactor); // TV端最小尺寸
  }

  /// 获取TV端适配的焦点边框宽度
  static double getTVFocusBorderWidth(BuildContext context) {
    if (!isTVDeviceSync(context)) return 2.0;

    final size = MediaQuery.sizeOf(context);
    final scaleFactor = (size.width / 1920).clamp(0.8, 1.5);
    return 3.0 * scaleFactor;
  }

  /// 获取TV端适配的焦点动画时长
  static Duration getTVFocusAnimationDuration(BuildContext context) {
    if (!isTVDeviceSync(context)) {
      return const Duration(milliseconds: 150);
    }
    return const Duration(milliseconds: 200);
  }
}
