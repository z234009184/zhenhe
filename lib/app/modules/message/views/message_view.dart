import 'package:flutter/services.dart';
import 'package:zhenhe/app/design/components/zh_icon_button.dart';
import 'package:zhenhe/app/common/cached_network_image_widget.dart';
import 'package:zhenhe/app/data/user_profile_entity.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';

import '../controllers/message_controller.dart';
import 'user_detail_dialog.dart';

class MessageView extends GetView<MessageController> {
  const MessageView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Obx(() {
          return Text(
            '用户列表(${controller.onlineUsers.length})',
            style: TextStyle(color: AppColors.textPrimary),
          );
        }),
        centerTitle: true,
        elevation: 0,
        backgroundColor: AppColors.background,
        leadingWidth: 56,
        leading: Center(
          child: Builder(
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
        ),
        actions: [
          ZhIconButton(
            tooltip: '刷新用户列表',
            icon: Icons.refresh_rounded,
            onPressed: () => controller.refreshUserList(),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: SafeArea(
        child: Obx(() {
          if (controller.isLoading.value) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: AppColors.textPrimary),
                  SizedBox(height: 16),
                  Text(
                    '正在加载用户列表...',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            );
          }

          if (controller.onlineUsers.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.people_outline,
                    size: 64,
                    color: AppColors.textTertiary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '暂无用户',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '下拉刷新或点击右上角刷新按钮',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () => controller.refreshUserList(),
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('刷新'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.divider,
                      foregroundColor: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            );
          }

          return Column(
            children: [
              // 用户列表
              Expanded(
                child: RefreshIndicator(
                  onRefresh: controller.refreshUserList,
                  child:
                      ListView.builder(
                            padding: const EdgeInsets.all(12),
                            itemCount: controller.onlineUsers.length,
                            itemBuilder: (context, index) {
                              final user = controller.onlineUsers[index];
                              return _buildUserItem(user);
                            },
                          )
                          .animate()
                          .fade(delay: Duration(milliseconds: 100))
                          .slideY(
                            begin: 0.05,
                            end: 0,
                            delay: Duration(milliseconds: 100),
                          ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildUserItem(UserProfileEntity user) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: AppColors.cardBackground,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        onTap: () {
          Get.dialog(UserDetailDialog(user: user));
        },
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CachedNetworkImageAvatar(
          user.avatarUrl,
          backgroundColor: AppColors.background,
          radius: 25,
          uuid: user.id,
        ),
        title: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              user.username,
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            user.gender == 0 ? Text(' 👩') : Text(' 👦'),
            if (user.id == controller.currentUser?.id)
              Text(
                '(自己)',
                style: AppTextStyle.labelSmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
          ],
        ),
        subtitle: Text(
          user.website.isNotEmpty ? user.website : '最喜欢看电影了',
          style: TextStyle(color: AppColors.textTertiary, fontSize: 14),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}
