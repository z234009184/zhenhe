import 'package:flutter/services.dart';
import 'package:zhenhe/app/design/components/zh_icon_button.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/colors/color_font.dart' as app_text_style;
import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/design/theme/theme_manager.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:get/get.dart';

import '../../../services/capability/app_capability.dart';

import '../../../../app_session.dart';
import '../../../routes/app_pages.dart';
import '../../../utils/app_constants.dart';
import '../controllers/setting_controller.dart';

class SettingView extends GetView<SettingController> {
  const SettingView({super.key});

  @override
  Widget build(BuildContext context) {
    return GetBuilder<SettingController>(
      builder: (controller) {
        return Obx(() {
          return CupertinoPageScaffold(
            backgroundColor: AppColors.background,
            navigationBar: CupertinoNavigationBar(
              backgroundColor: AppColors.background,
              leading: Builder(
                builder: (context) => (ModalRoute.of(context)?.canPop ?? false)
                    ? ZhIconButton(
                        icon: Icons.arrow_back,
                        tooltip: '返回',
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          Get.back();
                        },
                      )
                    : const SizedBox.shrink(),
              ),
              middle: Text(
                '设置',
                style: app_text_style.AppTextStyle.headlineSmall.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            child: SafeArea(
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                padding: const EdgeInsets.all(15),
                child: Column(
                  children: [
                    _buildPlaybackExperienceSection(controller),
                    const SizedBox(height: 15),

                    // 主题设置组
                    ClipRRect(
                      borderRadius: BorderRadius.circular(15),
                      child: CupertinoListSection.insetGrouped(
                        backgroundColor: AppColors.background,
                        separatorColor: AppColors.divider,
                        dividerMargin: 0,
                        margin: EdgeInsets.zero,
                        topMargin: 0,
                        children: [
                          for (final appearance in AppAppearance.values)
                            CupertinoListTile(
                              backgroundColor: AppColors.cardBackground,
                              leading: Icon(switch (appearance) {
                                AppAppearance.system => Icons.brightness_auto,
                                AppAppearance.light => Icons.light_mode,
                                AppAppearance.dark => Icons.dark_mode,
                              }, color: AppColors.primary),
                              title: Text(
                                ThemeManager.getAppearanceName(appearance),
                                style: app_text_style.AppTextStyle.bodyLarge,
                              ),
                              trailing:
                                  ThemeManager.currentAppearance.value ==
                                      appearance
                                  ? Icon(Icons.check, color: AppColors.primary)
                                  : null,
                              onTap: () =>
                                  ThemeManager.setAppearance(appearance),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 15),

                    ClipRRect(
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
                              Icons.cleaning_services_rounded,
                              color: AppColors.secondary,
                            ),
                            title: Text(
                              '缓存管理',
                              style: app_text_style.AppTextStyle.bodyLarge,
                            ),
                            trailing: Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 15,
                              color: AppColors.textSecondary,
                            ),
                            onTap: controller.onJumpCacheManagement,
                          ),
                          CupertinoListTile(
                            backgroundColor: AppColors.cardBackground,
                            leading: Icon(
                              Icons.lock_rounded,
                              color: AppColors.secondary,
                            ),
                            title: Text(
                              '隐私与安全',
                              style: app_text_style.AppTextStyle.bodyLarge,
                            ),
                            trailing: Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 15,
                              color: AppColors.textSecondary,
                            ),
                            onTap: () => Get.toNamed(Routes.PRIVACY_SECURITY),
                          ),
                          if (app.isLogin())
                            CupertinoListTile(
                              backgroundColor: AppColors.cardBackground,
                              leading: Icon(
                                Icons.security_rounded,
                                color: AppColors.warning,
                              ),
                              title: Text(
                                '账号安全',
                                style: app_text_style.AppTextStyle.bodyLarge,
                              ),
                              trailing: Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 15,
                                color: AppColors.textSecondary,
                              ),
                              onTap: () => Get.toNamed(Routes.ACCOUNT_SECURITY),
                            ),
                          if (!app.isReviewSurface)
                            CupertinoListTile(
                              backgroundColor: AppColors.cardBackground,
                              leading: Icon(
                                Icons.devices_rounded,
                                color: AppColors.secondary,
                              ),
                              title: Text(
                                '支持设备列表',
                                style: app_text_style.AppTextStyle.bodyLarge,
                              ),
                              trailing: Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 15,
                                color: AppColors.textSecondary,
                              ),
                              onTap: controller.onJumpDeviceSupport,
                            ),

                          CupertinoListTile(
                            backgroundColor: AppColors.cardBackground,
                            leading: Icon(
                              Icons.health_and_safety_rounded,
                              color: AppColors.success,
                            ),
                            title: Text(
                              '用户协议',
                              style: app_text_style.AppTextStyle.bodyLarge,
                            ),
                            trailing: Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 15,
                              color: AppColors.textSecondary,
                            ),
                            onTap: controller.onJumpUserPrivacy,
                          ),
                          CupertinoListTile(
                            backgroundColor: AppColors.cardBackground,
                            leading: Icon(
                              Icons.warning_rounded,
                              color: AppColors.warning,
                            ),
                            title: Text(
                              '隐私政策',
                              style: app_text_style.AppTextStyle.bodyLarge,
                            ),
                            trailing: Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 15,
                              color: AppColors.textSecondary,
                            ),
                            onTap: controller.onJumpException,
                          ),
                          CupertinoListTile(
                            backgroundColor: AppColors.cardBackground,
                            leading: Image.asset(
                              'assets/images/app_logo.png',
                              width: 24,
                              height: 24,
                            ),
                            title: Text(
                              '关于帧盒文音',
                              style: app_text_style.AppTextStyle.bodyLarge,
                            ),
                            trailing: Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 15,
                              color: AppColors.textSecondary,
                            ),
                            onTap: controller.onJumpAbout,
                          ),
                        ],
                      ),
                    ),

                    if (app.isLogin()) ...[
                      const SizedBox(height: 15),
                      ClipRRect(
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
                                Icons.exit_to_app_outlined,
                                color: AppColors.error,
                              ),
                              title: Text(
                                '退出登录',
                                style: app_text_style.AppTextStyle.bodyLarge,
                              ),
                              trailing: Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 15,
                                color: AppColors.textSecondary,
                              ),
                              onTap: controller.onTapOther,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        });
      },
    );
  }

  Widget _buildPlaybackExperienceSection(SettingController controller) {
    return Column(
      children: [
        _buildPlaybackSummaryHeader(),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: CupertinoListSection.insetGrouped(
            backgroundColor: AppColors.background,
            separatorColor: AppColors.divider,
            dividerMargin: 0,
            margin: EdgeInsets.zero,
            topMargin: 0,
            children: [
              _buildPlayerSelectorTile(),
              if (app.capabilityAllows(AppCapability.moviesHome)) ...[
                _buildNavigationTile(
                  icon: Icons.filter_list_rounded,
                  iconColor: AppColors.warning,
                  title: '播放源管理',
                  value: '${_enabledSourceCount()} 个可用',
                  onTap: controller.onTapSourceFilter,
                ),
              ],
              if (app.capabilityAllows(AppCapability.moviesHome)) ...[
                _buildSwitchTile(
                  icon: Icons.web_rounded,
                  iconColor: AppColors.secondary,
                  title: '系统默认源',
                  value: app.isEnableDefaultSource.value,
                  onChanged: (isOn) {
                    app.isEnableDefaultSource.value = isOn;
                    app.storage.write(
                      AppConstants.isEnableDefaultSourceKey,
                      isOn,
                    );
                    app.combineResources();
                  },
                ),
                _buildSwitchTile(
                  icon: Icons.dashboard_customize_rounded,
                  iconColor: AppColors.secondary,
                  title: '自定义源',
                  value: app.isEnableCustomSource.value,
                  onChanged: (isOn) {
                    app.isEnableCustomSource.value = isOn;
                    app.storage.write(
                      AppConstants.isEnableCustomSourceKey,
                      isOn,
                    );
                    app.combineResources();
                  },
                ),
              ],
              _buildSwitchTile(
                icon: Icons.history_rounded,
                iconColor: AppColors.warning,
                title: '观看历史',
                value: app.isOpenHistory.value,
                onChanged: (isOn) {
                  app.isOpenHistory.value = isOn;
                  app.storage.write(AppConstants.isEnableHistoryKey, isOn);
                },
              ),
              if (!app.isReviewSurface)
                _buildSwitchTile(
                  icon: Icons.next_plan_rounded,
                  iconColor: AppColors.success,
                  title: '自动播放下一集',
                  value: app.isAutoPlayNext.value,
                  onChanged: (isOn) {
                    app.isAutoPlayNext.value = isOn;
                    app.storage.write(AppConstants.isAutoPlayNextKey, isOn);
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPlaybackSummaryHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.16)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              Icons.play_circle_fill_rounded,
              color: AppColors.primary,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  app.isReviewSurface ? '播放设置' : '播放体验',
                  style: app_text_style.AppTextStyle.bodyLarge.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 6,
                  runSpacing: 5,
                  children: [
                    _buildPlaybackStatusPill(_currentPlayerTypeName()),
                    if (!app.isReviewSurface)
                      _buildPlaybackStatusPill('${_enabledSourceCount()} 个源'),
                    _buildPlaybackStatusPill(
                      app.isOpenHistory.value ? '记录历史' : '不记录历史',
                    ),
                    if (!app.isReviewSurface)
                      _buildPlaybackStatusPill(
                        app.isAutoPlayNext.value ? '自动下一集' : '手动下一集',
                      ),
                  ],
                ),
                if (app.isReviewSurface) ...[
                  const SizedBox(height: 6),
                  Text(
                    '选择播放内核，并决定是否在本机记录播放进度',
                    style: app_text_style.AppTextStyle.labelSmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaybackStatusPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.cardBackground.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: app_text_style.AppTextStyle.labelSmall.copyWith(
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildPlayerSelectorTile() {
    const options = [0, 1, 2];
    return CupertinoListTile(
      backgroundColor: AppColors.cardBackground,
      leading: Icon(Icons.play_circle_filled_rounded, color: AppColors.primary),
      title: Text('播放器', style: app_text_style.AppTextStyle.bodyLarge),
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 180),
        child: CupertinoSlidingSegmentedControl<int>(
          children: {
            for (final type in options)
              type: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Text(
                  AppConstants.playerTypeNames[type],
                  style: app_text_style.AppTextStyle.labelSmall,
                ),
              ),
          },
          groupValue: app.playerType.value,
          thumbColor: AppColors.primary,
          onValueChanged: (type) {
            if (type == null) return;
            app.playerType.value = type;
            app.storage.write(AppConstants.playerTypeKey, type);
            app.switchPlayer();
          },
        ),
      ),
    );
  }

  Widget _buildNavigationTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String value,
    required VoidCallback onTap,
  }) {
    return CupertinoListTile(
      backgroundColor: AppColors.cardBackground,
      leading: Icon(icon, color: iconColor),
      title: Text(title, style: app_text_style.AppTextStyle.bodyLarge),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: app_text_style.AppTextStyle.bodySmall.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            Icons.arrow_forward_ios_rounded,
            size: 15,
            color: AppColors.textSecondary,
          ),
        ],
      ),
      onTap: onTap,
    );
  }

  Widget _buildSwitchTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return CupertinoListTile(
      backgroundColor: AppColors.cardBackground,
      leading: Icon(icon, color: iconColor),
      title: Text(title, style: app_text_style.AppTextStyle.bodyLarge),
      trailing: Builder(
        builder: (context) => CupertinoSwitch(
          activeTrackColor: ZhColors.of(context).brand,
          value: value,
          onChanged: onChanged,
        ),
      ),
    );
  }

  int _enabledSourceCount() {
    return app.sources.where((source) => source.flag >= 0).length;
  }

  String _currentPlayerTypeName() {
    final type = app.playerType.value;
    if (type < 0 || type >= AppConstants.playerTypeNames.length) {
      return '默认播放器';
    }
    return AppConstants.playerTypeNames[type];
  }
}
