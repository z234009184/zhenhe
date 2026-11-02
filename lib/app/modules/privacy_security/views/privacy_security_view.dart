import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/design/colors/color_font.dart' as AppTextStyle;
import 'package:zhenhe/app/design/glass/app_glass_navigation_scaffold.dart';
import 'package:zhenhe/app/utils/app_constants.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../app_session.dart';
import '../controllers/privacy_security_controller.dart';

class PrivacySecurityView extends GetView<PrivacySecurityController> {
  const PrivacySecurityView({super.key});

  @override
  Widget build(BuildContext context) {
    return AppGlassNavigationScaffold(
      title: '隐私与安全',
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Obx(() {
          return SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.all(15),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: CupertinoListSection.insetGrouped(
                backgroundColor: AppColors.background,
                separatorColor: AppColors.divider,
                dividerMargin: 0,
                margin: EdgeInsets.zero,
                topMargin: 0,
                children: [
                  CupertinoListTile(
                    backgroundColor: AppColors.cardBackground,
                    leading: Icon(
                      Icons.lock_rounded,
                      color: AppColors.secondary,
                    ),
                    title: Text(
                      '密码保护',
                      style: AppTextStyle.AppTextStyle.bodyLarge,
                    ),
                    trailing: CupertinoSwitch(
                      activeTrackColor: ZhColors.of(context).brand,
                      value: app.isPrivacyLockEnabled.value,
                      onChanged: (isOn) => controller.togglePrivacyLock(isOn),
                    ),
                  ),
                  CupertinoListTile(
                    backgroundColor: AppColors.cardBackground,
                    leading: Icon(
                      Icons.login_rounded,
                      color: AppColors.warning,
                    ),
                    title: Text(
                      '进入 App 时需要密码',
                      style: AppTextStyle.AppTextStyle.bodyLarge,
                    ),
                    trailing: IgnorePointer(
                      ignoring: !app.isPrivacyLockEnabled.value,
                      child: Opacity(
                        opacity: app.isPrivacyLockEnabled.value ? 1 : 0.5,
                        child: CupertinoSwitch(
                          activeTrackColor: ZhColors.of(context).brand,
                          value: app.isRequireLockOnLaunch.value,
                          onChanged: app.isPrivacyLockEnabled.value
                              ? (isOn) => controller.toggleRequireOnLaunch(isOn)
                              : null,
                        ),
                      ),
                    ),
                  ),
                  CupertinoListTile(
                    backgroundColor: AppColors.cardBackground,
                    leading: Icon(
                      Icons.history_rounded,
                      color: AppColors.primary,
                    ),
                    title: Text(
                      '进入观看记录时需要密码',
                      style: AppTextStyle.AppTextStyle.bodyLarge,
                    ),
                    trailing: IgnorePointer(
                      ignoring: !app.isPrivacyLockEnabled.value,
                      child: Opacity(
                        opacity: app.isPrivacyLockEnabled.value ? 1 : 0.5,
                        child: CupertinoSwitch(
                          activeTrackColor: ZhColors.of(context).brand,
                          value: app.isRequireLockOnHistory.value,
                          onChanged: app.isPrivacyLockEnabled.value
                              ? (isOn) =>
                                    controller.toggleRequireOnHistory(isOn)
                              : null,
                        ),
                      ),
                    ),
                  ),
                  IgnorePointer(
                    ignoring: !app.isPrivacyLockEnabled.value,
                    child: CupertinoListTile(
                      backgroundColor: AppColors.cardBackground,
                      leading: Icon(
                        Icons.password_rounded,
                        color: AppColors.success,
                      ),
                      title: Text(
                        app.storage.read(AppConstants.privacyLockPinHashKey) ==
                                null
                            ? '设置密码'
                            : '更改密码',
                        style: AppTextStyle.AppTextStyle.bodyLarge,
                      ),
                      trailing: Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 15,
                        color: AppColors.textSecondary,
                      ),
                      onTap: controller.onChangePin,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}
