import 'dart:ui';

import 'package:avatar_plus/avatar_plus.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:zhenhe/app/data/user_profile_entity.dart';
import 'package:zhenhe/app/services/vip_service.dart';
import 'package:zhenhe/app/services/capability/app_capability.dart';
import 'package:zhenhe/app/utils/app_constants.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:zhenhe/app_session.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/design/components/zh_loading.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../common/cached_network_image_widget.dart';
import '../../../common/ios26_dialog.dart';
import '../../../routes/app_pages.dart';
import '../../../utils/downloader/download_manager.dart';

class ProfileController extends GetxController {
  bool isLoading = true;
  UserProfileEntity? userProfile;
  User? user;
  double scrollOffset = 0;

  String userId = '0';
  String avatar = AppConstants.defaultAvatarUrl;
  String userName = AppConstants.defaultUserName;
  String desc = '';
  String authEmail = '';

  final TextEditingController userNameController = TextEditingController();
  final TextEditingController descController = TextEditingController();
  String? newAvatar;

  final avatarRequestCount = 20;
  List<String> avatarList = [];
  int selectedAvatarIndex = -1;

  String? vipStatusText;
  int unfinishedHistoryCount = 0;
  int favoriteCount = 0;
  int downloadTaskCount = 0;
  int activeDownloadCount = 0;
  bool isSummaryLoading = true;

  final Duration initialDelay = Duration(milliseconds: 250);

  @override
  void onInit() {
    super.onInit();
    user = app.supabase.client.auth.currentUser;
    if (user == null) {
      // 审核面允许游客停留：没有账号时不发请求，保持默认展示。
      isLoading = false;
      isSummaryLoading = false;
      return;
    }
    getProfile();
    refreshProfileSummary();
  }

  bool onScrollViewDidScroll(ScrollUpdateNotification noti) {
    scrollOffset = noti.metrics.pixels;
    update();
    return true;
  }

  /// 登出后清空账号相关展示，避免「我的」继续显示上一个账号。
  void resetSignedOutState() {
    user = null;
    userProfile = null;
    userId = '0';
    avatar = AppConstants.defaultAvatarUrl;
    userName = AppConstants.defaultUserName;
    desc = '';
    authEmail = '';
    vipStatusText = null;
    unfinishedHistoryCount = 0;
    favoriteCount = 0;
    downloadTaskCount = 0;
    activeDownloadCount = 0;
    isLoading = false;
    isSummaryLoading = false;
    userNameController.text = '';
    descController.text = '';
    update();
  }

  Future<void> getProfile() async {
    final current = app.supabase.client.auth.currentUser;
    if (current == null) {
      isLoading = false;
      update();
      return;
    }
    try {
      isLoading = true;
      update();
      final userId = current.id;
      this.userId = userId;
      authEmail = app.getCurrentUserEmail(fallback: '未获取到邮箱');
      final userProfileMap = await app.supabase.client
          .from('profiles')
          .select()
          .eq('id', userId)
          .single();
      userProfile = UserProfileEntity.fromJson(userProfileMap);
      if (userProfile!.avatarUrl.isNotEmpty) {
        avatar = userProfile!.avatarUrl;
      }
      if (userProfile!.username.isNotEmpty) {
        userName = userProfile!.username;
      }
      if (userProfile!.website.isNotEmpty) {
        desc = userProfile!.website;
      }
      _updateVipStatusText();
      userNameController.text = userName;
      descController.text = desc;
    } on PostgrestException catch (error) {
      ToastUtil.show(error.message);
    } catch (error) {
      ToastUtil.show(error.toString());
    } finally {
      isLoading = false;
      update();
    }
  }

  Future<void> refreshProfileSummary() async {
    try {
      isSummaryLoading = true;
      _refreshLocalProfileSummary();
      update();

      final favorites = await app.favoriteService.getFavoriteList();
      favoriteCount = favorites.length;
    } catch (e) {
      logger.w('刷新个人中心摘要失败: $e');
    } finally {
      isSummaryLoading = false;
      update();
    }
  }

  void _refreshLocalProfileSummary() {
    final historyList = app.historyService.getHistoryList();
    unfinishedHistoryCount = app.historyService.countUnfinishedHistory(
      historyList,
    );

    if (Get.isRegistered<DownloadManager>()) {
      final downloadManager = Get.find<DownloadManager>();
      final tasks = downloadManager.downloadTasks;
      downloadTaskCount = tasks.length;
      activeDownloadCount = tasks
          .where(
            (task) =>
                task.status == DownloadStatus.downloading ||
                task.status == DownloadStatus.waiting,
          )
          .length;
    }
  }

  void _updateVipStatusText() {
    if (userProfile?.vipStatus == true && userProfile?.vipExpireAt != null) {
      final expireAt = DateTime.tryParse(userProfile!.vipExpireAt!);
      if (expireAt != null) {
        final remaining = expireAt.difference(DateTime.now());
        if (remaining.inDays > 0) {
          vipStatusText = 'VIP 会员 · 剩余 ${remaining.inDays} 天';
        } else if (remaining.inHours > 0) {
          vipStatusText = 'VIP 会员 · 剩余 ${remaining.inHours} 小时';
        } else {
          vipStatusText = 'VIP 即将过期';
        }
      }
    } else {
      vipStatusText = null;
    }
  }

  void onTapGender(int gender) {
    HapticFeedback.lightImpact();
    userProfile?.gender = gender;
    update();
  }

  Future<void> updateProfile() async {
    String newUserName = userNameController.text.trim();
    String newDesc = descController.text.trim();

    if (newUserName.isEmpty) {
      ToastUtil.show('请输入昵称');
      return;
    }
    String updateAvatar = newAvatar ?? avatar;
    if (updateAvatar.isEmpty) updateAvatar = avatar;

    final updates = {
      'id': user!.id,
      'username': newUserName,
      'website': newDesc,
      'avatar_url': updateAvatar,
      'gender': userProfile?.gender ?? 0,
      'updated_at': DateTime.now().toIso8601String(),
    };
    try {
      isLoading = true;
      update();
      await app.supabase.client.from('profiles').upsert(updates);
      avatar = updateAvatar;
      userName = newUserName;
      desc = newDesc;
      ToastUtil.show('保存成功');
    } on PostgrestException catch (error) {
      ToastUtil.show(error.message);
    } catch (error) {
      ToastUtil.show(error.toString());
    } finally {
      isLoading = false;
      update();
    }
  }

  void onTapAvatar() {
    HapticFeedback.lightImpact();
    //打开B路由
    Navigator.push(
      Get.context!,
      PageRouteBuilder(
        opaque: false,
        barrierDismissible: true,
        barrierColor: AppColors.mask,
        pageBuilder: (BuildContext context, animation, secondaryAnimation) {
          return FadeTransition(
            opacity: animation,
            child: GestureDetector(
              onTap: () {
                Get.back();
              },
              child: Scaffold(
                backgroundColor: AppColors.transparent,
                body: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Hero(
                        tag: 'avatar',
                        child: Container(
                          height: 300,
                          width: 300,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppColors.white,
                              width: 4,
                            ),
                          ),
                          clipBehavior: Clip.hardEdge,
                          child: Image(
                            image: CachedNetworkImageProvider(
                              avatar,
                              headers: CachedNetworkImageWidget.headersForUrl(
                                avatar,
                              ),
                            ),
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return AvatarPlus(userId);
                            },
                          ),
                        ),
                      ),
                      SizedBox(height: 20),
                      Hero(
                        tag: 'name',
                        child: Text(
                          userName,
                          style: AppTextStyle.xiHeadlineMedium,
                        ),
                      ),
                      SizedBox(height: 8),
                      Hero(
                        tag: 'desc',
                        child: Text(
                          desc,
                          style: AppTextStyle.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> requestAvatarList() async {
    isLoading = true;
    update(['avatarList']);

    // 短暂延迟以让 UI 平滑展示加载动画
    await Future.delayed(const Duration(milliseconds: 300));

    try {
      // DiceBear 接口非常稳定，一次性请求多个只需要更换 seed 即可
      // 此处使用 adventurer 风格，也可以改为 pixel-art, lorelei 等
      final String diceBearBaseUrl =
          'https://api.dicebear.com/7.x/adventurer/png?seed=';

      List<String> newAvatars = [];
      int baseSeed = DateTime.now().microsecondsSinceEpoch;

      for (int i = 0; i < avatarRequestCount; i++) {
        // 使用时间戳和索引结合作为独一无二的随机种子
        String seed = '${baseSeed}_$i';
        newAvatars.add('$diceBearBaseUrl$seed');
      }

      avatarList = newAvatars;
    } catch (e) {
      logger.d(e.toString());
    } finally {
      isLoading = false;
      selectedAvatarIndex = -1;
      update(['avatarList']);
    }
  }

  void onTapAvatarModify() async {
    if (avatarList.isEmpty) {
      requestAvatarList();
    }
    logger.d(avatarList);

    String selectedUrl = '';

    await showCupertinoModalPopup(
      context: Get.context!,
      filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3), // iOS 风格的模糊背景
      builder: (BuildContext context) => Container(
        height: MediaQuery.sizeOf(context).height * 0.8,
        width: Get.size.width > 500 ? 500 : Get.size.width,
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
        ),
        child: GetBuilder<ProfileController>(
          id: 'avatarList',
          builder: (controller) {
            if (isLoading) {
              return const ZhLoading();
            }
            return SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.max,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // 顶部拖动指示条
                  Container(
                    margin: EdgeInsets.symmetric(vertical: 10),
                    width: 40,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2.5),
                    ),
                  ),
                  Expanded(
                    child: GridView.builder(
                      padding: const EdgeInsets.all(15),
                      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 120,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                      ),
                      itemBuilder: (ctx, index) {
                        String avatarItem = avatarList[index];
                        return GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTap: () {
                            selectedAvatarIndex = index;
                            update(['avatarList']);
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: selectedAvatarIndex == index
                                    ? AppColors.primary
                                    : AppColors.white,
                                width: 2,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: CachedNetworkImageWidget(avatarItem),
                            ),
                          ),
                        );
                      },
                      itemCount: avatarList.length,
                    ),
                  ),

                  Row(
                    children: [
                      Container(
                        height: 44,
                        width: 100,
                        margin: const EdgeInsets.all(15),
                        child: FilledButton(
                          style: ButtonStyle(
                            backgroundColor: WidgetStatePropertyAll(
                              AppColors.primary,
                            ),
                          ),
                          onPressed: isLoading
                              ? null
                              : () {
                                  requestAvatarList();
                                },
                          child: Text('换一批', style: AppTextStyle.xiBodyLarge),
                        ),
                      ),
                      Expanded(
                        child: Container(
                          height: 44,
                          margin: const EdgeInsets.all(15),
                          child: FilledButton(
                            style: ButtonStyle(
                              backgroundColor: WidgetStatePropertyAll(
                                AppColors.primary,
                              ),
                            ),
                            onPressed: isLoading
                                ? null
                                : () {
                                    if (selectedAvatarIndex < 0 ||
                                        selectedAvatarIndex >
                                            avatarList.length - 1) {
                                      ToastUtil.show('请选择一张头像');
                                      return;
                                    }
                                    selectedUrl =
                                        avatarList[selectedAvatarIndex];
                                    Get.back();
                                  },
                            child: Text('使用', style: AppTextStyle.xiBodyLarge),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
    // 弹窗关闭后再刷新，确保编辑页 GetBuilder 处于活跃状态能正确重建
    if (selectedUrl.isNotEmpty) {
      newAvatar = selectedUrl;
      // 自动保存头像同步到服务器，避免用户忘记点击底部的保存按钮
      await updateProfile();
    } else {
      update();
    }
  }

  Future<void> onJumpHistory() async {
    HapticFeedback.lightImpact();
    await Get.toNamed(Routes.HISTORY);
    refreshProfileSummary();
  }

  Future<void> onJumpDownload() async {
    HapticFeedback.lightImpact();
    await Get.toNamed(Routes.DOWNLOAD_PAGE);
    refreshProfileSummary();
  }

  Future<void> onJumpFavorite() async {
    HapticFeedback.lightImpact();
    await Get.toNamed(Routes.FAVORITE);
    refreshProfileSummary();
  }

  bool get invitationSharingEnabled =>
      app.capabilityAllows(AppCapability.invite);

  Future<void> onTapShare() async {
    HapticFeedback.lightImpact();
    // 两个入口共用钱包所属的邀请码、复制操作与系统分享，避免漏带邀请。
    if (invitationSharingEnabled) {
      await Get.toNamed(Routes.INVITE);
      return;
    }
    _showShareDialog();
  }

  /// 显示分享对话框
  void _showShareDialog() {
    final home = app.config?.webside ?? AppConstants.defaultWebsite;
    if (home.trim().isEmpty) {
      ToastUtil.show('暂未开放');
      return;
    }

    Get.bottomSheet(
      Container(
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          boxShadow: [
            BoxShadow(
              color: AppColors.mask,
              blurRadius: 20,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 顶部拖拽指示器
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.divider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              const SizedBox(height: 20),

              // 标题
              Text(
                '分享帧盒文音给好友',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                '和朋友一起享受追剧的乐趣',
                style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
              ),

              const SizedBox(height: 30),

              // 分享选项
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [
                    // 分享链接
                    _buildShareOption(
                      icon: Icons.link_rounded,
                      title: '分享链接',
                      subtitle: '复制链接分享给好友',
                      color: AppColors.primary,
                      onTap: () {
                        Get.back();
                        _shareLink(home);
                      },
                    ),

                    const SizedBox(height: 16),

                    // 分享文本
                    _buildShareOption(
                      icon: Icons.text_fields_rounded,
                      title: '分享文本',
                      subtitle: '分享推荐文案',
                      color: AppColors.success,
                      onTap: () {
                        Get.back();
                        _shareText(home);
                      },
                    ),

                    const SizedBox(height: 16),

                    // 生成二维码
                    _buildShareOption(
                      icon: Icons.qr_code_rounded,
                      title: '生成二维码',
                      subtitle: '生成二维码供扫描',
                      color: AppColors.warning,
                      onTap: () {
                        Get.back();
                        _showQRCode(home);
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 30),

              // 取消按钮
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: TextButton(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      Get.back();
                    },
                    style: TextButton.styleFrom(
                      backgroundColor: AppColors.surface.withValues(alpha: 0.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(25),
                      ),
                    ),
                    child: Text(
                      '取消',
                      style: TextStyle(
                        fontSize: 16,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
      isScrollControlled: true,
    );
  }

  /// 构建分享选项
  Widget _buildShareOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.2), width: 1),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                color: AppColors.textSecondary,
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 分享链接
  Future<void> _shareLink(String url) async {
    try {
      await SharePlus.instance.share(
        ShareParams(text: url, subject: '帧盒文音 - 免费追剧神器'),
      );
      ToastUtil.show('链接已复制到剪贴板');
    } catch (e) {
      logger.e('分享链接失败: $e');
      ToastUtil.show('分享失败，请重试');
    }
  }

  /// 分享文本
  Future<void> _shareText(String url) async {
    try {
      final shareText =
          '''
🎬 推荐一个超棒的追剧App - 帧盒文音！

✨ 特色功能：
• 海量影视资源，更新及时
• 高清画质，流畅播放
• 支持投屏，大屏观影
• 完全免费，无广告干扰

📱 立即下载体验：
$url

#追剧神器 #免费观影 #帧盒文音
      ''';

      await SharePlus.instance.share(
        ShareParams(text: shareText, subject: '推荐帧盒文音追剧App'),
      );
    } catch (e) {
      logger.e('分享文本失败: $e');
      ToastUtil.show('分享失败，请重试');
    }
  }

  /// 显示二维码
  void _showQRCode(String url) {
    Get.dialog(
      Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: AppColors.mask,
                blurRadius: 20,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '扫码下载帧盒文音',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),

              const SizedBox(height: 20),

              // 这里可以集成二维码生成库
              Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.2),
                    width: 2,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.qr_code_2, size: 80, color: AppColors.primary),
                    const SizedBox(height: 8),
                    Text(
                      '二维码',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              Text(
                url,
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 20),

              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        Get.back();
                      },
                      child: Text(
                        '关闭',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  ),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        Get.back();
                        _shareLink(url);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(25),
                        ),
                      ),
                      child: Text(
                        '分享链接',
                        style: TextStyle(color: AppColors.onPrimary),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void onAifadian() async {
    const url = AppConstants.sponsorUrl;
    if (url.trim().isEmpty) {
      ToastUtil.show('暂未开放');
      return;
    }
    Get.toNamed(Routes.SUPER_WEBVIEW, arguments: url);
  }

  void onTapUpdate() async {
    HapticFeedback.lightImpact();
    if (kDebugMode) {
      app.upgradeManager.debugTestUpdate();
      return;
    }
    app.fetchConfig(type: 2);
  }

  void onTapOfficialWeb() async {
    HapticFeedback.lightImpact();
    final home = app.config?.webside ?? AppConstants.defaultWebsite;
    if (home.trim().isEmpty) {
      ToastUtil.show('暂未开放');
      return;
    }
    Get.toNamed(Routes.SUPER_WEBVIEW, arguments: home);
  }

  void onTapContactDeveloper() {
    HapticFeedback.lightImpact();
    ToastUtil.show('暂未开放');
  }

  void onTapDataCenter() async {
    HapticFeedback.lightImpact();
    Get.toNamed(Routes.DATA_CENTER);
  }

  void onJumpVip() async {
    if (!Get.find<VipService>().showVipCenterEntry) return;
    HapticFeedback.lightImpact();
    Get.toNamed(Routes.VIP);
  }

  void onJumpTool() {
    if (!app.isVipUser.value) {
      Get.find<VipService>().requireVip(feature: '影视工具');
      return;
    }
    HapticFeedback.lightImpact();
    Get.toNamed(Routes.TOOL);
  }

  void onSighOut() {
    showIOS26Dialog(
      context: Get.context!,
      title: '退出',
      content: '确定退出登录吗?',
      actions: [
        iOS26DialogAction(label: '取消', onPressed: () => Get.back()),
        iOS26DialogAction(
          label: '确定',
          isPrimary: true,
          onPressed: () async {
            app.signOut();
          },
        ),
      ],
    );
  }
}
