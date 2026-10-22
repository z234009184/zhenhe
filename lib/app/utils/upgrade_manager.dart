import 'package:zhenhe/app_session.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../data/app_config_entity.dart';
import '../data/update_info_entity.dart';
import '../modules/update/controllers/update_controller.dart';
import '../modules/update/views/update_dialog.dart';
import '../services/update_service.dart';
import '../utils/toast_util.dart';

class UpgradeManager {
  static final UpgradeManager _instance = UpgradeManager._internal();
  factory UpgradeManager() => _instance;
  UpgradeManager._internal();

  late final UpdateService _updateService;
  late final UpdateController _updateController;

  void init() {
    _updateService = Get.find<UpdateService>();
    _updateController = UpdateController(_updateService);
  }

  Future<void> checkAndShowUpgrade(
    AppConfigEntity config,
    PackageInfo packageInfo, {
    bool showLatestToast = false,
  }) async {
    if (GetPlatform.isWeb || app.isReviewing.isTrue) return;

    String curVersion = packageInfo.version;
    int curBuild = int.tryParse(packageInfo.buildNumber) ?? 1;

    final updateInfo = await _updateService.checkForUpdate(
      currentVersion: curVersion,
      currentBuild: curBuild,
      config: config,
    );

    if (updateInfo != null) {
      if (Get.isDialogOpen == true) return;
      _showUpgradeDialog(updateInfo);
    } else if (showLatestToast) {
      if (Get.context != null && Get.overlayContext != null) {
        ToastUtil.show('已是最新版本', duration: const Duration(seconds: 2));
      }
    }
  }

  void _showUpgradeDialog(UpdateInfo updateInfo) {
    _updateController.setUpdateInfo(updateInfo);

    Get.dialog(
      UpdateDialog(controller: _updateController),
      barrierDismissible: false,
    );
  }

  /// Debug 模式下的测试入口，使用 mock 数据弹出更新对话框
  /// 不影响线上数据库
  void debugTestUpdate() {
    if (!kDebugMode) return;

    final mockInfo = UpdateInfo(
      version: '99.99.99',
      build: 99999999,
      title: '发现新版本（测试）',
      content: '1. 这是一条测试更新内容\n2. 用于验证更新对话框 UI\n3. 测试下载进度显示\n4. 测试失败后官网跳转',
      isForce: false,
      androidUrl: 'https://danboxq.lanzouq.com/iTlFT3pbqdrg',
      macosUrl: 'https://danboxq.lanzouq.com/i48843pbqmtc',
      macosIntelUrl: 'https://danboxq.lanzouq.com/if07V3pbqp7i',
      windowsUrl: 'https://danboxq.lanzouq.com/iNVid3pbqqfc',
      iosTestflightUrl: 'https://testflight.apple.com/join/aX6mrETv',
      websiteUrl: app.config?.webside ?? 'https://danboxq.github.io',
    );

    _showUpgradeDialog(mockInfo);
  }
}
