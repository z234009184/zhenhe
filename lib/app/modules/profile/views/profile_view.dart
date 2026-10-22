import 'package:avatar_plus/avatar_plus.dart';
import 'package:zhenhe/app/common/cached_network_image_widget.dart';
import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/modules/profile/views/profile_update_view.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../../app_session.dart';
import '../../../common/liquid_glass_widget.dart';
import '../../../routes/app_pages.dart';
import '../../../services/vip_service.dart';
import '../../root/controllers/root_controller.dart';
import '../controllers/profile_controller.dart';
import '../widgets/music_mode_entry_card.dart';
import '../widgets/reading_entry_card.dart';
import '../widgets/profile_ambient_backdrop.dart';
import '../widgets/profile_dashboard_sections.dart';
import '../widgets/profile_hero_section.dart';

class ProfileView extends GetView<ProfileController> {
  const ProfileView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: GetBuilder<ProfileController>(
        builder: (_) {
          return Obx(() {
            final isVip = app.isVipUser.value;
            final isReviewing = app.isReviewing.value;
            final vipService = Get.isRegistered<VipService>()
                ? Get.find<VipService>()
                : null;
            final showVipCenterEntry = vipService?.showVipCenterEntry == true;
            final showVipProtectedFeatureEntry =
                vipService?.showVipProtectedFeatureEntry == true || isVip;

            return Stack(
              children: [
                const Positioned.fill(child: ProfileAmbientBackdrop()),
                CustomScrollView(
                  slivers: [
                    SliverAppBar(
                      backgroundColor: Colors.transparent,
                      surfaceTintColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      elevation: 0,
                      scrolledUnderElevation: 0,
                      leadingWidth: 56,
                      leading: const Center(child: LiquidGlassBackButton()),
                      actions: _buildAppBarActions(),
                      expandedHeight: 278,
                      collapsedHeight: 80,
                      floating: false,
                      pinned: true,
                      snap: false,
                      stretch: true,
                      flexibleSpace: FlexibleSpaceBar(
                        titlePadding: EdgeInsets.zero,
                        collapseMode: CollapseMode.parallax,
                        stretchModes: const [
                          StretchMode.zoomBackground,
                          StretchMode.fadeTitle,
                        ],
                        background: ProfileHeroSection(
                          avatar: _buildAvatar(),
                          userName: controller.userName,
                          description: controller.desc,
                          isVip: isVip,
                          isLoading: controller.isLoading,
                          isContributor:
                              controller.userProfile?.cdkey
                                  ?.trim()
                                  .isNotEmpty ==
                              true,
                          vipStatusText: controller.vipStatusText,
                          onAvatarTap: controller.onTapAvatar,
                          onVipTap: controller.onJumpVip,
                          showVipStatus: isVip || showVipCenterEntry,
                          enableVipTap: showVipCenterEntry,
                          onContributorTap: () {
                            HapticFeedback.lightImpact();
                            _showContributorDialog();
                          },
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: SafeArea(
                        top: false,
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 840),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(15, 18, 15, 0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (!isReviewing) ...[
                                    ProfileLibraryBento(
                                      continueCount:
                                          controller.unfinishedHistoryCount,
                                      favoriteCount: controller.favoriteCount,
                                      downloadCount:
                                          controller.downloadTaskCount,
                                      activeDownloadCount:
                                          controller.activeDownloadCount,
                                      isLoading: controller.isSummaryLoading,
                                      onContinueTap: controller.onJumpHistory,
                                      onFavoriteTap: controller.onJumpFavorite,
                                      onDownloadTap: controller.onJumpDownload,
                                    ),
                                    const SizedBox(height: 16),
                                  ],
                                  if (showVipProtectedFeatureEntry)
                                    MusicModeEntryCard(
                                      isVip: isVip,
                                      onTap: () {
                                        HapticFeedback.lightImpact();
                                        Get.find<RootController>().toggleMode();
                                      },
                                    ),
                                  if (!isReviewing) ...[
                                    if (showVipProtectedFeatureEntry)
                                      const SizedBox(height: 16),
                                    ReadingEntryCard(
                                      onTap: () => Get.toNamed(Routes.READING),
                                    ),
                                  ],
                                  const SizedBox(height: 24),
                                  ProfileServiceSections(
                                    primaryTitle: isReviewing ? '账户服务' : '常用服务',
                                    primaryItems: isReviewing
                                        ? _buildReviewServiceItems()
                                        : _buildPrimaryServiceItems(
                                            showVipProtectedFeatureEntry,
                                          ),
                                    secondaryItems: isReviewing
                                        ? const []
                                        : _buildSecondaryServiceItems(),
                                  ),
                                  const SizedBox(height: 42),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          });
        },
      ),
    );
  }

  List<Widget> _buildAppBarActions() {
    return [
      if (GetPlatform.isMobile)
        _buildActionButton(
          icon: CupertinoIcons.qrcode_viewfinder,
          sfSymbol: 'qrcode.viewfinder',
          semanticLabel: '二维码',
          onPressed: () => Get.toNamed(Routes.QRCODE),
        ),
      _buildActionButton(
        icon: CupertinoIcons.pencil_outline,
        sfSymbol: 'pencil.circle',
        semanticLabel: '编辑资料',
        onPressed: () => Get.to(ProfileUpdateView()),
      ),
      _buildActionButton(
        icon: CupertinoIcons.settings,
        sfSymbol: 'gearshape.fill',
        semanticLabel: '设置',
        onPressed: () => Get.toNamed(Routes.SETTING),
      ),
      const SizedBox(width: 11),
    ];
  }

  Widget _buildActionButton({
    required IconData icon,
    required VoidCallback onPressed,
    required String sfSymbol,
    required String semanticLabel,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: LiquidGlassButton(
        isNavigationAction: true,
        semanticLabel: semanticLabel,
        sfSymbol: sfSymbol,
        icon: icon,
        onTap: onPressed,
      ),
    );
  }

  Widget _buildAvatar() {
    return Hero(
      tag: 'avatar',
      child: controller.avatar.isNotEmpty
          ? CachedNetworkImageAvatar(
              controller.avatar,
              radius: 42,
              uuid: controller.userId,
            )
          : AvatarPlus(controller.userId),
    );
  }

  List<ProfileServiceItem> _buildPrimaryServiceItems(
    bool showVipProtectedFeatureEntry,
  ) {
    return [
      if (showVipProtectedFeatureEntry)
        ProfileServiceItem(
          icon: Icons.handyman_rounded,
          title: '影视工具',
          subtitle: '多功能影视辅助工具箱',
          color: AppColors.primary,
          onTap: controller.onJumpTool,
        ),
      ProfileServiceItem(
        icon: Icons.share_rounded,
        title: '分享好友',
        subtitle: '推荐给更多朋友使用',
        color: const Color(0xFF8D5CF6),
        onTap: controller.onTapShare,
      ),
      ProfileServiceItem(
        icon: Icons.language_rounded,
        title: '官网地址',
        subtitle: '访问蛋播官方网站',
        color: const Color(0xFF4A8DF6),
        onTap: controller.onTapDanboWeb,
      ),
      if (!GetPlatform.isWeb)
        ProfileServiceItem(
          icon: Icons.system_security_update_rounded,
          title: '检查更新',
          subtitle: '获取最新版本功能',
          color: AppColors.success,
          onTap: controller.onTapUpdate,
        ),
    ];
  }

  List<ProfileServiceItem> _buildSecondaryServiceItems() {
    return [
      ProfileServiceItem(
        icon: Icons.contact_support_rounded,
        title: '联系开发者',
        subtitle: '复制公众号名称并打开微信',
        color: AppColors.success,
        onTap: controller.onTapContactDeveloper,
      ),
      ProfileServiceItem(
        icon: Icons.volunteer_activism_rounded,
        title: '贡献者',
        subtitle: '感谢每一位支持蛋播的用户',
        color: AppColors.warning,
        onTap: controller.onTapRank,
      ),
    ];
  }

  List<ProfileServiceItem> _buildReviewServiceItems() {
    return [
      ProfileServiceItem(
        icon: Icons.person_rounded,
        title: '个人资料',
        subtitle: '编辑个人信息',
        color: AppColors.primary,
        onTap: () {
          HapticFeedback.lightImpact();
          Get.to(ProfileUpdateView());
        },
      ),
      ProfileServiceItem(
        icon: Icons.qr_code_scanner_rounded,
        title: '扫描二维码',
        subtitle: '扫描各种二维码',
        color: AppColors.success,
        onTap: () {
          HapticFeedback.lightImpact();
          Get.toNamed(Routes.QRCODE);
        },
      ),
      ProfileServiceItem(
        icon: Icons.logout_rounded,
        title: '退出登录',
        subtitle: '安全退出当前账户',
        color: AppColors.error,
        onTap: () {
          HapticFeedback.lightImpact();
          controller.onSighOut();
        },
      ),
    ];
  }

  void _showContributorDialog() {
    Get.dialog<void>(
      AlertDialog(
        title: const Text('贡献者说明'),
        content: const Text(
          '感谢你曾经打赏支持此 App。历史兑换码贡献者每个月会额外多获取 7 天 VIP 时长，一共获取一年的时间。\n\n现在打赏功能已经完全关闭，此功能仅限之前打赏过的兑换码用户。',
        ),
        actions: [TextButton(onPressed: Get.back, child: const Text('知道了'))],
      ),
    );
  }
}
