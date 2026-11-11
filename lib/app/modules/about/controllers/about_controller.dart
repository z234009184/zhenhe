import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../services/capability/review_copy.dart';
import '../../../../app_session.dart';

class AboutController extends GetxController with GetTickerProviderStateMixin {
  late AnimationController animationController;
  late AnimationController floatingAnimationController;
  late Animation<double> fadeAnimation;
  late Animation<double> scaleAnimation;
  late Animation<double> floatingAnimation;
  Timer? _messageRotationTimer;

  final appVersion = ''.obs;
  final buildNumber = ''.obs;

  /// 是否处于审核面：文案与功能描述切换为播放器工具口径。
  bool get isReviewSurface => app.isReviewSurface;

  /// 审核面特色功能：只描述本机与链接播放能力。
  List<FeatureItem> get reviewFeatures => [
    FeatureItem(
      icon: Icons.folder_open_rounded,
      title: ReviewCopy.aboutFeatures[0].title,
      description: ReviewCopy.aboutFeatures[0].description,
      color: Colors.green,
    ),
    FeatureItem(
      icon: Icons.link_rounded,
      title: ReviewCopy.aboutFeatures[1].title,
      description: ReviewCopy.aboutFeatures[1].description,
      color: Colors.blue,
    ),
    FeatureItem(
      icon: Icons.history_rounded,
      title: ReviewCopy.aboutFeatures[2].title,
      description: ReviewCopy.aboutFeatures[2].description,
      color: Colors.orange,
    ),
    FeatureItem(
      icon: Icons.devices_rounded,
      title: ReviewCopy.aboutFeatures[3].title,
      description: ReviewCopy.aboutFeatures[3].description,
      color: Colors.purple,
    ),
    FeatureItem(
      icon: Icons.shield_rounded,
      title: ReviewCopy.aboutFeatures[4].title,
      description: ReviewCopy.aboutFeatures[4].description,
      color: Colors.teal,
    ),
  ];

  List<FeatureItem> get features =>
      isReviewSurface ? reviewFeatures : _fullFeatures;

  List<String> get developerMessages =>
      isReviewSurface ? ReviewCopy.developerMessages : _fullDeveloperMessages;

  String get footerMessage =>
      isReviewSurface ? ReviewCopy.aboutFooter : '要开心呐, 即使有一天我不在了.';

  // 应用特色功能（完整面）
  final _fullFeatures = [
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

  // 开发者寄语（完整面）
  final _fullDeveloperMessages = [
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
