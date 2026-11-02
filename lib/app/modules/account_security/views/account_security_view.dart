import 'package:flutter/services.dart';
import 'package:zhenhe/app/design/components/zh_icon_button.dart';
import 'package:zhenhe/app/design/colors/color_font.dart' as AppTextStyle;
import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/design/theme/theme_manager.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../app_session.dart';
import '../controllers/account_security_controller.dart';

class AccountSecurityView extends GetView<AccountSecurityController> {
  const AccountSecurityView({super.key});

  @override
  Widget build(BuildContext context) {
    return GetBuilder<AccountSecurityController>(
      builder: (controller) {
        return Obx(() {
          // 监听主题变化
          ThemeManager.currentBrightness.value;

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
                '账号安全',
                style: AppTextStyle.AppTextStyle.headlineSmall.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            child: SafeArea(
              child: Stack(
                children: [
                  SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    padding: const EdgeInsets.all(15),
                    child: Column(
                      children: [
                        // 账号信息卡片
                        _buildAccountInfoCard(),
                        const SizedBox(height: 15),

                        // 安全设置选项
                        ClipRRect(
                          borderRadius: BorderRadius.circular(15),
                          child: CupertinoListSection.insetGrouped(
                            backgroundColor: AppColors.background,
                            separatorColor: AppColors.divider,
                            dividerMargin: 0,
                            margin: EdgeInsets.zero,
                            topMargin: 0,
                            children: [
                              // 修改登录密码
                              CupertinoListTile(
                                backgroundColor: AppColors.cardBackground,
                                leading: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.15,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(
                                    Icons.lock_outline_rounded,
                                    color: AppColors.primary,
                                    size: 18,
                                  ),
                                ),
                                title: Text(
                                  '修改登录密码',
                                  style: AppTextStyle.AppTextStyle.bodyLarge,
                                ),
                                additionalInfo: Text(
                                  '定期修改密码更安全',
                                  style: AppTextStyle.AppTextStyle.bodySmall
                                      .copyWith(color: AppColors.textSecondary),
                                ),
                                trailing: Icon(
                                  Icons.arrow_forward_ios_rounded,
                                  size: 15,
                                  color: AppColors.textSecondary,
                                ),
                                onTap: controller.onTapChangePassword,
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 30),

                        // 安全提示
                        _buildSecurityTips(),
                      ],
                    ),
                  ),

                  // 加载指示器
                  Obx(() {
                    if (controller.isLoading.value) {
                      return Container(
                        color: AppColors.mask.withValues(alpha: 0.3),
                        child: const Center(
                          child: CupertinoActivityIndicator(),
                        ),
                      );
                    }
                    return const SizedBox.shrink();
                  }),
                ],
              ),
            ),
          );
        });
      },
    );
  }

  /// 构建账号信息卡片
  Widget _buildAccountInfoCard() {
    final email = app.supabase.client.auth.currentUser?.email ?? '未设置';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.divider, width: 0.5),
      ),
      child: Row(
        children: [
          // 头像占位
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(25),
            ),
            child: Icon(
              Icons.person_rounded,
              color: AppColors.primary,
              size: 28,
            ),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '当前账号',
                  style: AppTextStyle.AppTextStyle.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  email,
                  style: AppTextStyle.AppTextStyle.bodyLarge.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '已登录',
              style: AppTextStyle.AppTextStyle.labelSmall.copyWith(
                color: AppColors.success,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建安全提示
  Widget _buildSecurityTips() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.warning.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.tips_and_updates_rounded,
            color: AppColors.warning,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '安全提示',
                  style: AppTextStyle.AppTextStyle.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.warning,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '• 建议定期更换密码以保护账号安全\n• 请勿将密码分享给他人',
                  style: AppTextStyle.AppTextStyle.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
