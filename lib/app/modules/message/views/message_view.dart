import 'package:zhenhe/app/common/cached_network_image_widget.dart';
import 'package:zhenhe/app/data/user_profile_entity.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';

import '../controllers/message_controller.dart';
import 'user_detail_dialog.dart';
import '../../../common/liquid_glass_widget.dart';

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
        leading: const Center(child: LiquidGlassBackButton()),
        actions: [
          LiquidGlassButton(
            isNavigationAction: true,
            semanticLabel: '刷新用户列表',
            sfSymbol: 'arrow.clockwise',
            icon: Icons.refresh_rounded,
            onTap: () => controller.refreshUserList(),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: SafeArea(
        child: Obx(() {
          if (controller.isLoading.value) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Colors.white),
                  SizedBox(height: 16),
                  Text(
                    '正在加载用户列表...',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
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
                  Icon(Icons.people_outline, size: 64, color: Colors.white38),
                  const SizedBox(height: 16),
                  const Text(
                    '暂无用户',
                    style: TextStyle(color: Colors.white, fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '下拉刷新或点击右上角刷新按钮',
                    style: TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () => controller.refreshUserList(),
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('刷新'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white24,
                      foregroundColor: Colors.white,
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
          style: TextStyle(color: Colors.grey[400], fontSize: 14),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}
