import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/device_info.dart';

class DeviceSupportController extends GetxController
    with GetTickerProviderStateMixin {
  late AnimationController animationController;
  late Animation<double> fadeAnimation;
  late Animation<double> scaleAnimation;

  final selectedCategory = 0.obs;
  final expandedDevices = <String>{}.obs;

  // 设备分类数据
  final categories = <DeviceCategory>[
    DeviceCategory(
      title: '移动设备',
      subtitle: '随时随地，畅享精彩',
      devices: [
        DeviceInfo(
          name: 'iPhone',
          description: '苹果手机',
          icon: Icons.phone_iphone_rounded,
          iconColor: Colors.grey.shade800,
          features: ['1080P播放', '画中画', 'AirPlay投屏', '下载缓存'],
          minVersion: 'iOS 12+',
          isPopular: true,
        ),
        DeviceInfo(
          name: 'Android',
          description: '安卓手机',
          icon: Icons.android_rounded,
          iconColor: Colors.green,
          features: ['多倍速播放', '画中画', 'DLNA投屏', '下载缓存'],
          minVersion: 'Android 8.0+',
          isPopular: true,
        ),
        DeviceInfo(
          name: 'iPad',
          description: '苹果平板',
          icon: Icons.tablet_mac_rounded,
          iconColor: Colors.grey.shade700,
          features: ['分屏多任务', '1080P播放', '键盘快捷键', 'Apple Pencil支持'],
          minVersion: 'iPadOS 13+',
          isPopular: true,
        ),
        DeviceInfo(
          name: 'Android平板',
          description: '安卓平板',
          icon: Icons.tablet_android_rounded,
          iconColor: Colors.teal,
          features: ['分屏显示', '多窗口', '手写笔支持', 'DeX模式'],
          minVersion: 'Android 9.0+',
        ),
      ],
    ),
    DeviceCategory(
      title: '电脑设备',
      subtitle: '大屏体验，极致享受',
      devices: [
        DeviceInfo(
          name: 'Mac',
          description: '苹果电脑',
          icon: Icons.laptop_mac_rounded,
          iconColor: Colors.grey.shade800,
          features: ['1080P播放', '多窗口', 'Touch Bar控制', 'Sidecar扩展'],
          minVersion: 'macOS 11+',
          isPopular: true,
        ),
        DeviceInfo(
          name: 'Windows',
          description: 'PC电脑',
          icon: Icons.laptop_windows_rounded,
          iconColor: Colors.blue,
          features: ['1080P播放', '多显示器', 'Xbox手柄', '触控板手势'],
          minVersion: 'Windows 10+',
          isPopular: true,
        ),
        DeviceInfo(
          name: 'Linux',
          description: 'Linux系统',
          icon: Icons.computer_rounded,
          iconColor: Colors.orange,
          features: ['开源自由', '高度定制', '命令行控制', '多桌面环境'],
          minVersion: 'Ubuntu 20.04+',
        ),
      ],
    ),
    DeviceCategory(
      title: '电视设备',
      subtitle: '客厅娱乐，全家共享',
      devices: [
        DeviceInfo(
          name: 'Android TV',
          description: '安卓电视',
          icon: Icons.tv_rounded,
          iconColor: Colors.green,
          features: ['1080P播放', '语音控制', '遥控器操作', 'Chromecast'],
          minVersion: 'Android TV 8.0+',
        ),
        DeviceInfo(
          name: 'Apple TV(开发中)',
          description: '苹果电视',
          icon: Icons.connected_tv_rounded,
          iconColor: Colors.grey.shade800,
          features: ['4K HDR+', 'Dolby Vision', 'AirPlay', 'Siri语音'],
          minVersion: 'tvOS 14+',
        ),
        DeviceInfo(
          name: '智能投影',
          description: '投影设备',
          icon: Icons.videocam_rounded,
          iconColor: Colors.purple,
          features: ['超大屏幕', '便携投屏', '自动对焦', '梯形校正'],
          minVersion: '支持DLNA/AirPlay',
        ),
      ],
    ),
  ];

  @override
  void onInit() {
    super.onInit();
    animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: animationController, curve: Curves.easeInOut),
    );

    scaleAnimation = Tween<double>(begin: 0.95, end: 1.0).animate(
      CurvedAnimation(parent: animationController, curve: Curves.easeOutBack),
    );

    animationController.forward();
  }

  @override
  void onClose() {
    animationController.dispose();
    super.onClose();
  }

  void selectCategory(int index) {
    selectedCategory.value = index;
  }

  void toggleDeviceExpansion(String deviceName) {
    if (expandedDevices.contains(deviceName)) {
      expandedDevices.remove(deviceName);
    } else {
      expandedDevices.add(deviceName);
    }
  }

  bool isDeviceExpanded(String deviceName) {
    return expandedDevices.contains(deviceName);
  }
}
