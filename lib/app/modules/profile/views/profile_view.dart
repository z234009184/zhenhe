import 'package:zhenhe/app/services/coin_service.dart';
import '../widgets/profile_coin_card.dart';
import 'package:zhenhe/app/design/components/zh_icon_button.dart';
import 'package:avatar_plus/avatar_plus.dart';
import 'package:zhenhe/app/common/cached_network_image_widget.dart';
import '../../../design/tokens/zh_colors.dart';
import '../../../design/tokens/zh_metrics.dart';
import 'package:zhenhe/app/modules/profile/views/profile_update_view.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../../app_session.dart';
import '../../../services/capability/app_capability.dart';
import '../../../routes/app_pages.dart';
import '../../../services/vip_service.dart';
import '../controllers/profile_controller.dart';
import '../widgets/profile_ambient_backdrop.dart';
import '../widgets/profile_dashboard_sections.dart';
import '../widgets/profile_hero_section.dart';

class ProfileView extends GetView<ProfileController> {
  const ProfileView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      body: GetBuilder<ProfileController>(
        builder: (_) {
          return Obx(() {
            final wallet = Get.isRegistered<CoinService>()
                ? Get.find<CoinService>().wallet.value
                : null;
            final expiry = wallet?.vipExpireAt
                ?.toLocal()
                .toString()
                .split(' ')
                .first;
            final walletVipText = expiry == null
                ? null
                : '${wallet!.isVip ? "会员有效期至" : "会员已到期"} $expiry';
            final isVip = app.isVipUser.value;
            final isReviewing = app.isReviewSurface;
            final isGuest = app.supabase.client.auth.currentUser == null;
            final vipService = Get.isRegistered<VipService>()
                ? Get.find<VipService>()
                : null;
            final showVipCenterEntry = vipService?.showVipCenterEntry == true;
            // 会员与充值属于可关闭业务面：审核面下不显示任何入口与状态。
            final vipUiVisible = app.capabilityAllows(AppCapability.vip);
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
                      leading: Center(
                        child: Builder(
                          builder: (context) =>
                              (ModalRoute.of(context)?.canPop ?? false)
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
                      ),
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
                          vipStatusText: controller.vipStatusText,
                          onAvatarTap: controller.onTapAvatar,
                          onVipTap: controller.onJumpVip,
                          showVipStatus:
                              vipUiVisible && (isVip || showVipCenterEntry),
                          enableVipTap: vipUiVisible && showVipCenterEntry,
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
                              padding: const EdgeInsets.fromLTRB(
                                ZhSpace.lg,
                                ZhSpace.lg,
                                ZhSpace.lg,
                                0,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (!isGuest &&
                                      (showVipCenterEntry || isVip)) ...[
                                    ProfileCoinCard(
                                      balance: wallet?.coinBalance,
                                      vipStatusText: walletVipText,
                                      onOpen: () => Get.toNamed(Routes.VIP),
                                    ),
                                    const SizedBox(height: 16),
                                  ],
                                  if (!isReviewing && !isGuest) ...[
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
                                  const SizedBox(height: ZhSpace.sm),
                                  ProfileServiceSections(
                                    primaryTitle: isReviewing ? '账户服务' : '常用服务',
                                    primaryItems: [
                                      if (isGuest)
                                        ..._buildGuestServiceItems(c)
                                      else if (isReviewing)
                                        ..._buildReviewServiceItems(c)
                                      else
                                        ..._buildPrimaryServiceItems(
                                          c,
                                          showVipProtectedFeatureEntry,
                                        ),
                                      if (!isGuest &&
                                          app.capabilityAllows(
                                            AppCapability.invite,
                                          ))
                                        ProfileServiceItem(
                                          icon: Icons.person_add_alt_1_rounded,
                                          title: '邀请好友',
                                          subtitle: '查看邀请码与邀请奖励',
                                          color: c.violet,
                                          onTap: () =>
                                              Get.toNamed(Routes.INVITE),
                                        ),
                                      if (app.capabilityAllows(
                                        AppCapability.tool,
                                      ))
                                        ProfileServiceItem(
                                          icon: Icons.grid_view_rounded,
                                          title: '工具',
                                          subtitle: '实用工具与效率助手',
                                          color: c.violet,
                                          onTap: () => Get.toNamed(Routes.TOOL),
                                        ),
                                    ],
                                    secondaryItems: isReviewing || isGuest
                                        ? const []
                                        : _buildSecondaryServiceItems(c),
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
      child: ZhIconButton(
        tooltip: semanticLabel,
        icon: icon,
        onPressed: onPressed,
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
    ZhColors c,
    bool showVipProtectedFeatureEntry,
  ) {
    return [
      if (showVipProtectedFeatureEntry)
        ProfileServiceItem(
          icon: Icons.handyman_rounded,
          title: '影视工具',
          subtitle: '多功能影视辅助工具箱',
          color: c.violet,
          onTap: controller.onJumpTool,
        ),
      ProfileServiceItem(
        icon: Icons.share_rounded,
        title: '分享好友',
        subtitle: '推荐给更多朋友使用',
        color: c.coral,
        onTap: controller.onTapShare,
      ),
      ProfileServiceItem(
        icon: Icons.language_rounded,
        title: '官网地址',
        subtitle: '访问帧盒文音官方网站',
        color: c.blue,
        onTap: controller.onTapOfficialWeb,
      ),
      if (!GetPlatform.isWeb)
        ProfileServiceItem(
          icon: Icons.system_security_update_rounded,
          title: '检查更新',
          subtitle: '获取最新版本功能',
          color: c.teal,
          onTap: controller.onTapUpdate,
        ),
    ];
  }

  List<ProfileServiceItem> _buildSecondaryServiceItems(ZhColors c) {
    return [
      ProfileServiceItem(
        icon: Icons.contact_support_rounded,
        title: '联系开发者',
        subtitle: '暂未开放',
        color: c.teal,
        onTap: controller.onTapContactDeveloper,
      ),
    ];
  }

  /// 游客可见项：审核面不强制登录即可使用播放器与工具。
  List<ProfileServiceItem> _buildGuestServiceItems(ZhColors c) {
    return [
      ProfileServiceItem(
        icon: Icons.login_rounded,
        title: '登录 / 注册',
        subtitle: '登录后可同步收藏与观看记录',
        color: c.violet,
        onTap: () => Get.toNamed(Routes.LOGIN),
      ),
      if (app.capabilityAllows(AppCapability.localPlayer))
        ProfileServiceItem(
          icon: Icons.play_circle_outline,
          title: '播放器',
          subtitle: '本机视频与网络链接播放',
          color: c.teal,
          onTap: () => Get.toNamed(Routes.ROOT),
        ),
      ProfileServiceItem(
        icon: Icons.settings_rounded,
        title: '设置',
        subtitle: '隐私政策、用户协议与播放选项',
        color: c.blue,
        onTap: () {
          HapticFeedback.lightImpact();
          Get.toNamed(Routes.SETTING);
        },
      ),
    ];
  }

  List<ProfileServiceItem> _buildReviewServiceItems(ZhColors c) {
    return [
      ProfileServiceItem(
        icon: Icons.person_rounded,
        title: '个人资料',
        subtitle: '编辑个人信息',
        color: c.violet,
        onTap: () {
          HapticFeedback.lightImpact();
          Get.to(ProfileUpdateView());
        },
      ),
      ProfileServiceItem(
        icon: Icons.qr_code_scanner_rounded,
        title: '扫描二维码',
        subtitle: '扫描各种二维码',
        color: c.teal,
        onTap: () {
          HapticFeedback.lightImpact();
          Get.toNamed(Routes.QRCODE);
        },
      ),
      ProfileServiceItem(
        icon: Icons.settings_rounded,
        title: '设置',
        subtitle: '隐私政策、用户协议与播放选项',
        color: c.blue,
        onTap: () {
          HapticFeedback.lightImpact();
          Get.toNamed(Routes.SETTING);
        },
      ),
      ProfileServiceItem(
        icon: Icons.logout_rounded,
        title: '退出登录',
        subtitle: '安全退出当前账户',
        color: c.coral,
        onTap: () {
          HapticFeedback.lightImpact();
          controller.onSighOut();
        },
      ),
    ];
  }
}
