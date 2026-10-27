import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';

class AboutController extends GetxController with GetTickerProviderStateMixin {
  late AnimationController animationController;
  late AnimationController floatingAnimationController;
  late Animation<double> fadeAnimation;
  late Animation<double> scaleAnimation;
  late Animation<double> floatingAnimation;
  Timer? _messageRotationTimer;

  final appVersion = ''.obs;
  final buildNumber = ''.obs;

  // 应用特色功能
  final features = [
    FeatureItem(
      icon: Icons.movie_filter_rounded,
      title: '海量资源',
      description: '聚合全网影视资源，一站式观影体验',
      color: Colors.purple,
    ),
    FeatureItem(
      icon: Icons.download_rounded,
      title: '离线缓存',
      description: '支持视频下载，随时随地观看',
      color: Colors.green,
    ),
    FeatureItem(
      icon: Icons.devices_rounded,
      title: '多端同步',
      description: '全平台覆盖',
      color: Colors.orange,
    ),
    FeatureItem(
      icon: Icons.security_rounded,
      title: '安全可靠',
      description: '绿色无广告，保护您的隐私安全',
      color: Colors.red,
    ),
    FeatureItem(
      icon: Icons.favorite_rounded,
      title: '用心服务',
      description: '持续更新优化，只为更好的体验',
      color: Colors.pink,
    ),
  ];

  // 开发者寄语
  final developerMessages = [
    '每一次更新，都源于您的支持与建议',
    '愿帧盒文音能为您带来快乐的观影时光',
    '如果喜欢，请推荐给您的朋友们',
    '如果哪天我不在了,一定要记得我~',
  ];

  final currentMessageIndex = 0.obs;

  @override
  void onInit() {
    super.onInit();
    _initAnimations();
    _loadAppInfo();
    _startMessageRotation();
  }

  void _initAnimations() {
    animationController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );

    floatingAnimationController = AnimationController(
      duration: const Duration(seconds: 3),
      vsync: this,
    );

    fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: animationController,
        curve: const Interval(0.0, 0.5, curve: Curves.easeIn),
      ),
    );

    scaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(
        parent: animationController,
        curve: const Interval(0.3, 1.0, curve: Curves.elasticOut),
      ),
    );

    floatingAnimation = Tween<double>(begin: -10.0, end: 10.0).animate(
      CurvedAnimation(
        parent: floatingAnimationController,
        curve: Curves.easeInOut,
      ),
    );

    animationController.forward();
  }

  Future<void> _loadAppInfo() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      appVersion.value = packageInfo.version;
      buildNumber.value = packageInfo.buildNumber;
    } catch (e) {
      appVersion.value = '1.0.0';
      buildNumber.value = '1';
    }
  }

  void _startMessageRotation() {
    _messageRotationTimer?.cancel();
    _messageRotationTimer = Timer(const Duration(seconds: 5), () {
      if (isClosed) return;
      currentMessageIndex.value =
          (currentMessageIndex.value + 1) % developerMessages.length;
      _startMessageRotation();
    });
  }

  @override
  void onClose() {
    _messageRotationTimer?.cancel();
    animationController.dispose();
    floatingAnimationController.dispose();
    super.onClose();
  }
}

class FeatureItem {
  final IconData icon;
  final String title;
  final String description;
  final Color color;

  FeatureItem({
    required this.icon,
    required this.title,
    required this.description,
    required this.color,
  });
}
