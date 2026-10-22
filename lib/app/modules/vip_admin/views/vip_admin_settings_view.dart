import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/vip_admin_controller.dart';

class VipAdminSettingsView extends StatefulWidget {
  const VipAdminSettingsView({super.key});

  @override
  State<VipAdminSettingsView> createState() => _VipAdminSettingsViewState();
}

class _VipAdminSettingsViewState extends State<VipAdminSettingsView> {
  late final VipAdminController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.find<VipAdminController>();
    Future<void>.microtask(controller.loadVipPublicControl);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text('VIP 管理设置'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Obx(() {
          if (!controller.isAllowedAdmin) {
            return const Center(child: Text('无权限访问'));
          }
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [_buildVipPublicControlCard()],
          );
        }),
      ),
    );
  }

  Widget _buildVipPublicControlCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.12)),
        boxShadow: [
          BoxShadow(
            color: AppColors.mask,
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Obx(() {
        final loading = controller.isVipPublicControlLoading.value;
        final saving = controller.isVipPublicControlSaving.value;
        final enabled = controller.vipPublicEnabled.value;
        final updatedAt = controller.formatLogDate(
          controller.vipPublicUpdatedAt.value,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'VIP 对外开放',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              '关闭后，非 VIP 用户不会看到会员入口、推广、专属功能或开通提示；已有 VIP 权益不受影响。',
              style: TextStyle(color: AppColors.textSecondary, height: 1.4),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    loading
                        ? '正在读取开关状态…'
                        : enabled
                        ? '当前：对外开放'
                        : '当前：对外隐藏',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: enabled ? AppColors.success : AppColors.warning,
                    ),
                  ),
                ),
                Switch.adaptive(
                  value: enabled,
                  onChanged: loading || saving ? null : _confirmVipPublicChange,
                ),
              ],
            ),
            if (!loading) ...[
              const SizedBox(height: 4),
              Text(
                '最近更新：$updatedAt',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
            ],
          ],
        );
      }),
    );
  }

  void _confirmVipPublicChange(bool enabled) {
    final title = enabled ? '确认开放 VIP？' : '确认隐藏 VIP？';
    final content = enabled
        ? '非 VIP 用户将重新看到会员入口、推广和开通引导。'
        : '非 VIP 用户将看不到任何 VIP 入口、推广、专属功能或开通提示。已有 VIP 权益和管理员手工加时不会受影响。';
    Get.dialog<void>(
      CupertinoAlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Get.back<void>(),
            child: const Text('取消'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: !enabled,
            onPressed: () async {
              Get.back<void>();
              await controller.setVipPublicEnabled(enabled);
            },
            child: Text(enabled ? '开放' : '确认隐藏'),
          ),
        ],
      ),
    );
  }
}
