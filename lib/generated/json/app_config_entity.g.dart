import 'package:zhenhe/generated/json/base/json_convert_content.dart';
import 'package:zhenhe/app/data/app_config_entity.dart';

AppConfigEntity $AppConfigEntityFromJson(Map<String, dynamic> json) {
  final AppConfigEntity appConfigEntity = AppConfigEntity();
  final int? id = jsonConvert.convert<int>(json['id']);
  if (id != null) {
    appConfigEntity.id = id;
  }
  final String? createdAt = jsonConvert.convert<String>(json['created_at']);
  if (createdAt != null) {
    appConfigEntity.createdAt = createdAt;
  }
  final String? webside = jsonConvert.convert<String>(json['webside']);
  if (webside != null) {
    appConfigEntity.webside = webside;
  }
  final String? upgradeTitle = jsonConvert.convert<String>(
    json['upgrade_title'],
  );
  if (upgradeTitle != null) {
    appConfigEntity.upgradeTitle = upgradeTitle;
  }
  final String? upgradeContent = jsonConvert.convert<String>(
    json['upgrade_content'],
  );
  if (upgradeContent != null) {
    appConfigEntity.upgradeContent = upgradeContent;
  }
  final String? upgradeVersion = jsonConvert.convert<String>(
    json['upgrade_version'],
  );
  if (upgradeVersion != null) {
    appConfigEntity.upgradeVersion = upgradeVersion;
  }
  final int? upgradeBuild = jsonConvert.convert<int>(json['upgrade_build']);
  if (upgradeBuild != null) {
    appConfigEntity.upgradeBuild = upgradeBuild;
  }
  final bool? upgradeForce = jsonConvert.convert<bool>(json['upgrade_force']);
  if (upgradeForce != null) {
    appConfigEntity.upgradeForce = upgradeForce;
  }
  final String? upgradeApk = jsonConvert.convert<String>(json['upgrade_apk']);
  if (upgradeApk != null) {
    appConfigEntity.upgradeApk = upgradeApk;
  }
  final String? upgradeIos = jsonConvert.convert<String>(json['upgrade_ios']);
  if (upgradeIos != null) {
    appConfigEntity.upgradeIos = upgradeIos;
  }
  final String? androidUrl = jsonConvert.convert<String>(json['android_url']);
  if (androidUrl != null) {
    appConfigEntity.androidUrl = androidUrl;
  }
  final String? macosUrl = jsonConvert.convert<String>(json['macos_url']);
  if (macosUrl != null) {
    appConfigEntity.macosUrl = macosUrl;
  }
  final String? macosIntelUrl = jsonConvert.convert<String>(json['macos_intel_url']);
  if (macosIntelUrl != null) {
    appConfigEntity.macosIntelUrl = macosIntelUrl;
  }
  final String? windowsUrl = jsonConvert.convert<String>(json['windows_url']);
  if (windowsUrl != null) {
    appConfigEntity.windowsUrl = windowsUrl;
  }
  final String? iosTestflightUrl = jsonConvert.convert<String>(json['ios_testflight_url']);
  if (iosTestflightUrl != null) {
    appConfigEntity.iosTestflightUrl = iosTestflightUrl;
  }
  final String? notice = jsonConvert.convert<String>(json['notice']);
  if (notice != null) {
    appConfigEntity.notice = notice;
  }
  final String? reviewVersion = jsonConvert.convert<String>(
    json['review_version'],
  );
  if (reviewVersion != null) {
    appConfigEntity.reviewVersion = reviewVersion;
  }
  final String? vipQrcodeWx = jsonConvert.convert<String>(
    json['vip_qrcode_wx'],
  );
  if (vipQrcodeWx != null) {
    appConfigEntity.vipQrcodeWx = vipQrcodeWx;
  }
  final String? vipQrcodeAli = jsonConvert.convert<String>(
    json['vip_qrcode_ali'],
  );
  if (vipQrcodeAli != null) {
    appConfigEntity.vipQrcodeAli = vipQrcodeAli;
  }
  final String? vipPriceMonthly = jsonConvert.convert<String>(
    json['vip_price_monthly'],
  );
  if (vipPriceMonthly != null) {
    appConfigEntity.vipPriceMonthly = vipPriceMonthly;
  }
  final String? vipQrcodeSqb = jsonConvert.convert<String>(
    json['vip_qrcode_sqb'],
  );
  if (vipQrcodeSqb != null) {
    appConfigEntity.vipQrcodeSqb = vipQrcodeSqb;
  }
  final String? vipQrcodeSqbLink = jsonConvert.convert<String>(
    json['vip_qrcode_sqb_link'],
  );
  if (vipQrcodeSqbLink != null) {
    appConfigEntity.vipQrcodeSqbLink = vipQrcodeSqbLink;
  }
  final int? vipPayType = jsonConvert.convert<int>(json['vip_pay_type']);
  if (vipPayType != null) {
    appConfigEntity.vipPayType = vipPayType;
  }
  return appConfigEntity;
}

Map<String, dynamic> $AppConfigEntityToJson(AppConfigEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['id'] = entity.id;
  data['created_at'] = entity.createdAt;
  data['webside'] = entity.webside;
  data['upgrade_title'] = entity.upgradeTitle;
  data['upgrade_content'] = entity.upgradeContent;
  data['upgrade_version'] = entity.upgradeVersion;
  data['upgrade_build'] = entity.upgradeBuild;
  data['upgrade_force'] = entity.upgradeForce;
  data['upgrade_apk'] = entity.upgradeApk;
  data['upgrade_ios'] = entity.upgradeIos;
  data['android_url'] = entity.androidUrl;
  data['macos_url'] = entity.macosUrl;
  data['macos_intel_url'] = entity.macosIntelUrl;
  data['windows_url'] = entity.windowsUrl;
  data['ios_testflight_url'] = entity.iosTestflightUrl;
  data['notice'] = entity.notice;
  data['review_version'] = entity.reviewVersion;
  data['vip_qrcode_wx'] = entity.vipQrcodeWx;
  data['vip_qrcode_ali'] = entity.vipQrcodeAli;
  data['vip_price_monthly'] = entity.vipPriceMonthly;
  data['vip_qrcode_sqb'] = entity.vipQrcodeSqb;
  data['vip_qrcode_sqb_link'] = entity.vipQrcodeSqbLink;
  data['vip_pay_type'] = entity.vipPayType;
  return data;
}

extension AppConfigEntityExtension on AppConfigEntity {
  AppConfigEntity copyWith({
    int? id,
    String? createdAt,
    String? webside,
    String? upgradeTitle,
    String? upgradeContent,
    String? upgradeVersion,
    int? upgradeBuild,
    bool? upgradeForce,
    String? upgradeApk,
    String? upgradeIos,
    String? androidUrl,
    String? macosUrl,
    String? macosIntelUrl,
    String? windowsUrl,
    String? iosTestflightUrl,
    String? notice,
    String? reviewVersion,
    String? vipQrcodeWx,
    String? vipQrcodeAli,
    String? vipPriceMonthly,
    String? vipQrcodeSqb,
    String? vipQrcodeSqbLink,
    int? vipPayType,
  }) {
    return AppConfigEntity()
      ..id = id ?? this.id
      ..createdAt = createdAt ?? this.createdAt
      ..webside = webside ?? this.webside
      ..upgradeTitle = upgradeTitle ?? this.upgradeTitle
      ..upgradeContent = upgradeContent ?? this.upgradeContent
      ..upgradeVersion = upgradeVersion ?? this.upgradeVersion
      ..upgradeBuild = upgradeBuild ?? this.upgradeBuild
      ..upgradeForce = upgradeForce ?? this.upgradeForce
      ..upgradeApk = upgradeApk ?? this.upgradeApk
      ..upgradeIos = upgradeIos ?? this.upgradeIos
      ..androidUrl = androidUrl ?? this.androidUrl
      ..macosUrl = macosUrl ?? this.macosUrl
      ..macosIntelUrl = macosIntelUrl ?? this.macosIntelUrl
      ..windowsUrl = windowsUrl ?? this.windowsUrl
      ..iosTestflightUrl = iosTestflightUrl ?? this.iosTestflightUrl
      ..notice = notice ?? this.notice
      ..reviewVersion = reviewVersion ?? this.reviewVersion
      ..vipQrcodeWx = vipQrcodeWx ?? this.vipQrcodeWx
      ..vipQrcodeAli = vipQrcodeAli ?? this.vipQrcodeAli
      ..vipPriceMonthly = vipPriceMonthly ?? this.vipPriceMonthly
      ..vipQrcodeSqb = vipQrcodeSqb ?? this.vipQrcodeSqb
      ..vipQrcodeSqbLink = vipQrcodeSqbLink ?? this.vipQrcodeSqbLink
      ..vipPayType = vipPayType ?? this.vipPayType;
  }
}
