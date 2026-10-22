import 'package:zhenhe/generated/json/base/json_field.dart';
import 'package:zhenhe/generated/json/app_config_entity.g.dart';
import 'package:flutter/foundation.dart';
import 'dart:convert';

import '../utils/app_constants.dart';
export 'package:zhenhe/generated/json/app_config_entity.g.dart';

@JsonSerializable()
class AppConfigEntity {
  int? id;
  @JSONField(name: "created_at")
  String? createdAt;
  String? webside;
  @JSONField(name: "upgrade_title")
  String? upgradeTitle;
  @JSONField(name: "upgrade_content")
  String? upgradeContent;
  @JSONField(name: "upgrade_version")
  String? upgradeVersion;
  @JSONField(name: "upgrade_build")
  int upgradeBuild = 1;
  @JSONField(name: "upgrade_force")
  bool? upgradeForce;
  @JSONField(name: "upgrade_apk")
  String? upgradeApk;
  @JSONField(name: "upgrade_ios")
  String? upgradeIos;
  
  // 新增：各平台下载链接（蓝奏云链接）
  @JSONField(name: "android_url")
  String? androidUrl;
  @JSONField(name: "macos_url")
  String? macosUrl;
  @JSONField(name: "macos_intel_url")
  String? macosIntelUrl;
  @JSONField(name: "windows_url")
  String? windowsUrl;
  @JSONField(name: "ios_testflight_url")
  String? iosTestflightUrl;
  
  String notice;

  @JSONField(name: "review_version")
  String? reviewVersion;

  @JSONField(name: "vip_qrcode_wx")
  String? vipQrcodeWx;
  @JSONField(name: "vip_qrcode_ali")
  String? vipQrcodeAli;
  @JSONField(name: "vip_price_monthly")
  String? vipPriceMonthly;
  @JSONField(name: "vip_qrcode_sqb")
  String? vipQrcodeSqb;
  @JSONField(name: "vip_qrcode_sqb_link")
  String? vipQrcodeSqbLink;
  @JSONField(name: "vip_pay_type")
  int vipPayType = 0;

  bool needUpdate(String currentVersion, int currentBuild) {
    String newVersion = upgradeVersion ?? '1.0.0';
    int newBuild = upgradeBuild;
    if (kDebugMode) {
      print('当前版本:$currentVersion+$currentBuild  服务器版本:$newVersion+$newBuild');
    }
    
    // 解析版本号
    final currentParts = currentVersion.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final newParts = newVersion.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    
    // 确保长度一致（至少3位）
    while (currentParts.length < 3) {
      currentParts.add(0);
    }
    while (newParts.length < 3) {
      newParts.add(0);
    }
    
    // 逐位比较版本号
    for (int i = 0; i < 3; i++) {
      if (newParts[i] > currentParts[i]) return true;
      if (newParts[i] < currentParts[i]) return false;
    }
    
    // 版本号相同，比较 build 号
    return newBuild > currentBuild;
  }

  AppConfigEntity({
    this.webside = AppConstants.defaultWebsite,
    this.notice = '',
  });

  factory AppConfigEntity.fromJson(Map<String, dynamic> json) =>
      $AppConfigEntityFromJson(json);

  Map<String, dynamic> toJson() => $AppConfigEntityToJson(this);

  @override
  String toString() {
    return jsonEncode(this);
  }
}
