import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/routes/app_pages.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../controllers/vip_admin_controller.dart';
import '../widgets/vip_admin_log_tile.dart';

class VipAdminView extends GetView<VipAdminController> {
  const VipAdminView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text('VIP 管理后台'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'VIP 管理设置',
            onPressed: () => Get.toNamed(Routes.VIP_ADMIN_SETTINGS),
            icon: const Icon(Icons.settings_rounded),
          ),
          IconButton(
            tooltip: '查看全部 VIP 操作记录',
            onPressed: () => Get.toNamed(Routes.VIP_ADMIN_HISTORY),
            icon: const Icon(Icons.history_rounded),
          ),
        ],
      ),
      body: Obx(() {
        if (!controller.isAllowedAdmin) {
          return const Center(child: Text('无权限访问'));
        }
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildEmailCard(),
                const SizedBox(height: 16),
                _buildUserCard(),
                const SizedBox(height: 16),
                _buildUserHistoryCard(),
                const SizedBox(height: 16),
                _buildActionCard(),
                const SizedBox(height: 30),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildEmailCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '通过邮箱查找用户',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: controller.emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: '粘贴用户支付备注里的邮箱账号',
              prefixIcon: const Icon(Icons.email_rounded),
              filled: true,
              fillColor: AppColors.surface.withValues(alpha: 0.55),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppColors.divider),
              ),
            ),
            onChanged: controller.sanitizeEmailField,
            onSubmitted: (_) => controller.queryUser(),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _button(
                  label: '粘贴邮箱',
                  icon: Icons.content_paste_rounded,
                  color: AppColors.secondary,
                  onTap: () async {
                    final data = await Clipboard.getData(Clipboard.kTextPlain);
                    final text = data?.text?.trim() ?? '';
                    if (text.isNotEmpty) {
                      controller.setEmailInput(text);
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _button(
                  label: '查询用户',
                  icon: Icons.search_rounded,
                  color: AppColors.primary,
                  onTap: controller.queryUser,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildUserCard() {
    final info = controller.userInfo.value;
    if (info == null) {
      return _card(
        child: const Text('暂无用户信息，请先输入邮箱查询。', style: TextStyle(fontSize: 15)),
      );
    }

    final isVip = info['vip_status'] == true;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isVip
                    ? Icons.workspace_premium_rounded
                    : Icons.lock_open_rounded,
                color: isVip ? AppColors.warning : AppColors.textSecondary,
              ),
              const SizedBox(width: 8),
              Text(
                isVip ? '当前 VIP 用户' : '当前非 VIP 用户',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isVip ? AppColors.warning : AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _infoRow('邮箱', info['email']?.toString() ?? ''),
          _infoRow('昵称', info['username']?.toString() ?? ''),
          _infoRow('VIP 等级', '${info['vip_level'] ?? 0}'),
          _infoRow('到期时间', controller.formatExpireAt(info['vip_expire_at'])),
          _infoRow('剩余时间', controller.remainingText(info['vip_expire_at'])),
        ],
      ),
    );
  }

  Widget _buildActionCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '管理操作',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Obx(() {
            final loading = controller.isLoading.value;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: loading
                      ? Padding(
                          key: const ValueKey('loading'),
                          padding: const EdgeInsets.only(top: 4, bottom: 10),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '正在处理，请稍候',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        )
                      : const SizedBox(key: ValueKey('idle'), height: 10),
                ),
                _actionSection(
                  title: '增加时长',
                  icon: Icons.add_circle_outline_rounded,
                  color: AppColors.warning,
                  children: [
                    _actionTile(
                      label: '7 天',
                      icon: Icons.bolt_rounded,
                      color: AppColors.warning,
                      onTap: loading ? null : controller.extendVip7Days,
                    ),
                    _actionTile(
                      label: '1 个月',
                      icon: Icons.calendar_month_rounded,
                      color: AppColors.warning,
                      onTap: loading ? null : controller.extendVip,
                    ),
                    _actionTile(
                      label: '3 个月',
                      icon: Icons.view_week_rounded,
                      color: AppColors.warning,
                      onTap: loading ? null : controller.extendVip3Months,
                    ),
                    _actionTile(
                      label: '6 个月',
                      icon: Icons.date_range_rounded,
                      color: AppColors.warning,
                      onTap: loading ? null : controller.extendVip6Months,
                    ),
                    _actionTile(
                      label: '1 年',
                      icon: Icons.workspace_premium_rounded,
                      color: AppColors.warning,
                      onTap: loading ? null : controller.extendVip1Year,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _actionSection(
                  title: '减少时长',
                  icon: Icons.remove_circle_outline_rounded,
                  color: AppColors.secondary,
                  children: [
                    _actionTile(
                      label: '7 天',
                      icon: Icons.bolt_rounded,
                      color: AppColors.secondary,
                      onTap: loading
                          ? null
                          : () => _confirmReduce(
                              '减少 7 天',
                              controller.reduceVip7Days,
                            ),
                    ),
                    _actionTile(
                      label: '1 个月',
                      icon: Icons.calendar_month_rounded,
                      color: AppColors.secondary,
                      onTap: loading
                          ? null
                          : () =>
                                _confirmReduce('减少 1 个月', controller.reduceVip),
                    ),
                    _actionTile(
                      label: '3 个月',
                      icon: Icons.view_week_rounded,
                      color: AppColors.secondary,
                      onTap: loading
                          ? null
                          : () => _confirmReduce(
                              '减少 3 个月',
                              controller.reduceVip3Months,
                            ),
                    ),
                    _actionTile(
                      label: '6 个月',
                      icon: Icons.date_range_rounded,
                      color: AppColors.secondary,
                      onTap: loading
                          ? null
                          : () => _confirmReduce(
                              '减少 6 个月',
                              controller.reduceVip6Months,
                            ),
                    ),
                    _actionTile(
                      label: '1 年',
                      icon: Icons.workspace_premium_outlined,
                      color: AppColors.secondary,
                      onTap: loading
                          ? null
                          : () => _confirmReduce(
                              '减少 1 年',
                              controller.reduceVip1Year,
                            ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Divider(color: AppColors.divider),
                const SizedBox(height: 12),
                _button(
                  label: '取消 VIP 资格',
                  icon: Icons.block_rounded,
                  color: AppColors.error,
                  onTap: loading ? null : _confirmCancelVip,
                ),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _buildUserHistoryCard() {
    final info = controller.userInfo.value;
    if (info == null) {
      return const SizedBox.shrink();
    }

    final summary = controller.userHistorySummary.value;
    final loading = controller.isUserHistoryLoading.value;
    final error = controller.userHistoryError.value;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.history_rounded, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '开通与操作记录',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TextButton(
                onPressed: loading ? null : () => _openUserHistory(info),
                child: const Text('查看全部'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color:
                  (summary.extendCount > 0
                          ? AppColors.success
                          : AppColors.textSecondary)
                      .withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  summary.extendCount > 0
                      ? '有可追溯开通记录'
                      : error == null
                      ? '暂无可追溯开通记录'
                      : '操作记录暂不可用',
                  style: TextStyle(
                    color: summary.extendCount > 0
                        ? AppColors.success
                        : AppColors.textSecondary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (summary.extendCount > 0) ...[
                  const SizedBox(height: 5),
                  Text(
                    '累计增加 ${summary.extendCount} 次'
                    '${summary.lastExtendAt == null ? '' : ' · 最近 ${controller.formatLogDate(summary.lastExtendAt)}'}',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (loading && controller.userHistory.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (error != null && controller.userHistory.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Column(
                children: [
                  Text(error, style: TextStyle(color: AppColors.textSecondary)),
                  TextButton(
                    onPressed: () {
                      final userId = info['user_id']?.toString() ?? '';
                      if (userId.isNotEmpty) {
                        controller.refreshUserHistory(userId);
                      }
                    },
                    child: const Text('重试'),
                  ),
                ],
              ),
            )
          else if (controller.userHistory.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                '这里没有历史日志。当前 VIP 状态仍以用户资料为准。',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
            )
          else ...[
            const SizedBox(height: 12),
            ...controller.userHistoryPreview.map(
              (entry) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: VipAdminLogTile(entry: entry, compact: true),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _openUserHistory(Map<String, dynamic> info) {
    final userId = info['user_id']?.toString() ?? '';
    if (userId.isEmpty) return;
    Get.toNamed(
      Routes.VIP_ADMIN_HISTORY,
      arguments: {
        'target_user_id': userId,
        'target_email': info['email']?.toString() ?? '',
      },
    );
  }

  Widget _actionSection({
    required String title,
    required IconData icon,
    required Color color,
    required List<Widget> children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 6),
            Text(
              title,
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final itemWidth = (constraints.maxWidth - 10) / 2;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: children
                  .map((child) => SizedBox(width: itemWidth, child: child))
                  .toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _actionTile({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback? onTap,
  }) {
    final enabled = onTap != null;
    return CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: enabled ? 1 : 0.45,
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.28)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card({required Widget child}) {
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
      child: child,
    );
  }

  Widget _button({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback? onTap,
  }) {
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 12),
      color: onTap == null ? AppColors.textTertiary : color,
      borderRadius: BorderRadius.circular(15),
      onPressed: onTap,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: AppColors.white),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.white,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  void _confirmReduce(String action, VoidCallback onConfirm) {
    final email = controller.normalizedEmail;
    Get.dialog<void>(
      CupertinoAlertDialog(
        title: Text('确认$action？'),
        content: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            email.isEmpty
                ? '该操作将减少用户 VIP 时长 $action，且不可自动恢复。'
                : '将减少 $email 的 VIP 时长 $action，且不可自动恢复。',
          ),
        ),
        actions: [
          CupertinoDialogAction(
            child: const Text('再想想'),
            onPressed: () => Get.back<void>(),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () {
              Get.back<void>();
              onConfirm();
            },
            child: const Text('确认操作'),
          ),
        ],
      ),
    );
  }

  void _confirmCancelVip() {
    final email = controller.normalizedEmail;
    Get.dialog<void>(
      CupertinoAlertDialog(
        title: const Text('确认取消 VIP？'),
        content: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            email.isEmpty
                ? '该操作会立即取消用户 VIP 资格，且不可自动恢复。'
                : '将立即取消 $email 的 VIP 资格，且不可自动恢复。',
          ),
        ),
        actions: [
          CupertinoDialogAction(
            child: const Text('再想想'),
            onPressed: () => Get.back<void>(),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () {
              Get.back<void>();
              controller.cancelVip();
            },
            child: const Text('确认取消'),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 78,
            child: Text(
              label,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
            ),
          ),
          Expanded(
            child: SelectableText(
              value.isEmpty ? '-' : value,
              style: TextStyle(color: AppColors.textPrimary, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}
