import 'package:zhenhe/app/design/colors/color_font.dart' as app_text_style;
import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/design/theme/theme_manager.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:get/get.dart';

import '../../../../app_session.dart';
import '../../../common/liquid_glass_widget.dart';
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
              leading: const LiquidGlassBackButton(),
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
                    if (app.isReviewing.isFalse) ...[
                      _buildPlaybackExperienceSection(controller),
                      const SizedBox(height: 15),
                    ],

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
                          // 亮度模式切换
                          CupertinoListTile(
                            backgroundColor: AppColors.cardBackground,
                            leading: Icon(
                              Icons.brightness_6,
                              color: AppColors.warning,
                            ),
                            title: Text(
                              '亮度模式',
                              style: app_text_style.AppTextStyle.bodyLarge,
                            ),
                            trailing: Obx(() {
                              return CupertinoSlidingSegmentedControl<
                                Brightness
                              >(
                                children: {
                                  Brightness.light: Text(
                                    '白天',
                                    style:
                                        app_text_style.AppTextStyle.labelMedium,
                                  ),
                                  Brightness.dark: Text(
                                    '黑夜',
                                    style:
                                        app_text_style.AppTextStyle.labelMedium,
                                  ),
                                },
                                groupValue:
                                    ThemeManager.currentBrightness.value,
                                thumbColor: AppColors.primary,
                                onValueChanged: (brightness) {
                                  if (brightness != null) {
                                    ThemeManager.switchBrightness(brightness);
                                  }
                                },
                              );
                            }),
                          ),

                          // 主题颜色切换
                          CupertinoListTile(
                            backgroundColor: AppColors.cardBackground,
                            leading: Icon(
                              Icons.palette,
                              color: AppColors.success,
                            ),
                            title: Text(
                              '主题颜色',
                              style: app_text_style.AppTextStyle.bodyLarge,
                            ),
                            trailing: Obx(() {
                              return _buildThemeColorSelector();
                            }),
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
                          if (app.isReviewing.isFalse)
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

                          if (app.isReviewing.isFalse)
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
                          if (app.isReviewing.isFalse)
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
                          if (app.isReviewing.isFalse)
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
              _buildNavigationTile(
                icon: Icons.filter_list_rounded,
                iconColor: AppColors.warning,
                title: '播放源管理',
                value: '${_enabledSourceCount()} 个可用',
                onTap: controller.onTapSourceFilter,
              ),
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
                  app.storage.write(AppConstants.isEnableCustomSourceKey, isOn);
                  app.combineResources();
                },
              ),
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
                  '播放体验',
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
                    _buildPlaybackStatusPill('${_enabledSourceCount()} 个源'),
                    _buildPlaybackStatusPill(
                      app.isOpenHistory.value ? '记录历史' : '不记录历史',
                    ),
                    _buildPlaybackStatusPill(
                      app.isAutoPlayNext.value ? '自动下一集' : '手动下一集',
                    ),
                  ],
                ),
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
      trailing: LiquidGlassSwitch(
        activeColor: AppColors.primary,
        value: value,
        onChanged: onChanged,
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

  // 构建主题颜色选择器
  Widget _buildThemeColorSelector() {
    final themes = [
      {'mode': AppThemeMode.dark, 'name': '经典', 'color': Color(0xFF6B7280)},
      {'mode': AppThemeMode.purple, 'name': '紫色', 'color': Color(0xFF8B5CF6)},
      {'mode': AppThemeMode.blue, 'name': '蓝色', 'color': Color(0xFF3B82F6)},
      {'mode': AppThemeMode.green, 'name': '绿色', 'color': Color(0xFF10B981)},
      {'mode': AppThemeMode.orange, 'name': '橙色', 'color': Color(0xFFF59E0B)},
      {'mode': AppThemeMode.pink, 'name': '粉色', 'color': Color(0xFFEC4899)},
      {'mode': AppThemeMode.cyan, 'name': '青色', 'color': Color(0xFF06B6D4)},
      {'mode': AppThemeMode.indigo, 'name': '靛蓝', 'color': Color(0xFF6366F1)},
    ];

    return SizedBox(
      width: Get.width * 0.5, // 限制宽度
      height: 32,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: themes.map((theme) {
            final isSelected =
                ThemeManager.currentTheme.value ==
                theme['mode'] as AppThemeMode;
            return GestureDetector(
              onTap: () {
                ThemeManager.switchTheme(theme['mode'] as AppThemeMode);
              },
              child: Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? (theme['color'] as Color).withValues(alpha: 0.2)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSelected
                        ? theme['color'] as Color
                        : AppColors.divider,
                    width: isSelected ? 2 : 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 颜色预览圆点
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: theme['color'] as Color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.background,
                          width: 1,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    // 主题名称
                    Text(
                      theme['name'] as String,
                      style: app_text_style.AppTextStyle.labelSmall.copyWith(
                        color: isSelected
                            ? theme['color'] as Color
                            : AppColors.textPrimary,
                        fontWeight: isSelected
                            ? FontWeight.w600
                            : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}
