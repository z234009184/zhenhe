import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/vip_admin_controller.dart';
import '../models/vip_admin_log_entry.dart';
import '../widgets/vip_admin_log_tile.dart';

class VipAdminHistoryView extends StatefulWidget {
  const VipAdminHistoryView({super.key});

  @override
  State<VipAdminHistoryView> createState() => _VipAdminHistoryViewState();
}

class _VipAdminHistoryViewState extends State<VipAdminHistoryView> {
  late final VipAdminController controller;
  late final String? targetUserId;
  late final String targetEmail;

  bool get isUserHistory => targetUserId?.isNotEmpty == true;

  @override
  void initState() {
    super.initState();
    controller = Get.find<VipAdminController>();
    final arguments = Get.arguments;
    targetUserId = arguments is Map
        ? arguments['target_user_id']?.toString()
        : null;
    targetEmail = arguments is Map
        ? arguments['target_email']?.toString() ?? ''
        : '';
    Future<void>.microtask(() {
      if (isUserHistory) {
        controller.refreshUserHistory(targetUserId!);
      } else {
        controller.refreshGlobalHistory();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text(isUserHistory ? '用户操作记录' : 'VIP 操作记录'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Obx(() {
          if (!controller.isAllowedAdmin) {
            return const Center(child: Text('无权限访问'));
          }
          return isUserHistory
              ? _buildHistoryList(
                  entries: controller.userHistory,
                  isLoading: controller.isUserHistoryLoading.value,
                  hasMore: controller.userHistoryHasMore.value,
                  error: controller.userHistoryError.value,
                  onRefresh: () => controller.refreshUserHistory(targetUserId!),
                  onLoadMore: controller.loadMoreUserHistory,
                  header: _buildUserHeader(),
                )
              : _buildHistoryList(
                  entries: controller.globalHistory,
                  isLoading: controller.isGlobalHistoryLoading.value,
                  hasMore: controller.globalHistoryHasMore.value,
                  error: controller.globalHistoryError.value,
                  onRefresh: controller.refreshGlobalHistory,
                  onLoadMore: controller.loadMoreGlobalHistory,
                  header: _buildGlobalFilters(),
                );
        }),
      ),
    );
  }

  Widget _buildUserHeader() {
    final summary = controller.userHistorySummary.value;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            targetEmail.isEmpty ? '指定用户' : targetEmail,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            summary.extendCount > 0
                ? '有可追溯开通记录 · 累计增加 ${summary.extendCount} 次'
                : '暂无可追溯开通记录',
            style: TextStyle(
              color: summary.extendCount > 0
                  ? AppColors.success
                  : AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlobalFilters() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: controller.historyEmailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.search,
            onChanged: controller.sanitizeHistoryEmailField,
            onSubmitted: (_) => controller.refreshGlobalHistory(),
            decoration: InputDecoration(
              hintText: '按邮箱筛选操作记录',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: IconButton(
                tooltip: '清空邮箱筛选',
                onPressed: () {
                  controller.setHistoryEmailInput('');
                  controller.refreshGlobalHistory();
                },
                icon: const Icon(Icons.clear_rounded),
              ),
              filled: true,
              fillColor: AppColors.surface.withValues(alpha: 0.55),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppColors.divider),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: VipAdminActionGroup.values
                  .map((filter) {
                    final selected =
                        controller.globalHistoryFilter.value == filter;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(filter.label),
                        selected: selected,
                        onSelected: (_) =>
                            controller.setGlobalHistoryFilter(filter),
                      ),
                    );
                  })
                  .toList(growable: false),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryList({
    required List<VipAdminLogEntry> entries,
    required bool isLoading,
    required bool hasMore,
    required String? error,
    required Future<bool> Function() onRefresh,
    required Future<bool> Function() onLoadMore,
    required Widget header,
  }) {
    if (isLoading && entries.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          header,
          const SizedBox(height: 120),
          const Center(child: CircularProgressIndicator()),
        ],
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        await onRefresh();
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification.metrics.extentAfter < 240 && hasMore && !isLoading) {
            onLoadMore();
          }
          return false;
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            header,
            if (error != null && entries.isEmpty)
              _buildMessage(
                icon: Icons.error_outline_rounded,
                text: error,
                actionLabel: '重试',
                onTap: onRefresh,
              )
            else if (entries.isEmpty)
              _buildMessage(icon: Icons.history_rounded, text: '暂无操作记录')
            else
              ...entries.map(
                (entry) => Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: VipAdminLogTile(entry: entry),
                ),
              ),
            if (error != null && entries.isNotEmpty)
              _buildMessage(
                icon: Icons.error_outline_rounded,
                text: error,
                actionLabel: '重试加载',
                onTap: hasMore ? onLoadMore : onRefresh,
              )
            else if (isLoading && entries.isNotEmpty)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (entries.isNotEmpty && !hasMore)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: Text(
                    '已经到底了',
                    style: TextStyle(color: AppColors.textTertiary),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessage({
    required IconData icon,
    required String text,
    String? actionLabel,
    Future<bool> Function()? onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 80),
      child: Column(
        children: [
          Icon(icon, size: 40, color: AppColors.textTertiary),
          const SizedBox(height: 12),
          Text(text, style: TextStyle(color: AppColors.textSecondary)),
          if (actionLabel != null && onTap != null) ...[
            const SizedBox(height: 12),
            TextButton(onPressed: () => onTap(), child: Text(actionLabel)),
          ],
        ],
      ),
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: AppColors.cardBackground,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.primary.withValues(alpha: 0.12)),
    );
  }
}
