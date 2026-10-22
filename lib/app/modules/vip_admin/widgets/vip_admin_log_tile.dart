import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:flutter/material.dart';

import '../models/vip_admin_log_entry.dart';

class VipAdminLogTile extends StatelessWidget {
  const VipAdminLogTile({super.key, required this.entry, this.compact = false});

  final VipAdminLogEntry entry;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = switch (entry.kind) {
      VipAdminActionKind.extend => AppColors.success,
      VipAdminActionKind.reduce => AppColors.warning,
      VipAdminActionKind.cancel => AppColors.error,
      VipAdminActionKind.unknown => AppColors.textSecondary,
    };

    return Container(
      padding: EdgeInsets.all(compact ? 12 : 14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  entry.targetEmail.isEmpty ? '未知邮箱' : entry.targetEmail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: compact ? 13 : 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  entry.actionLabel,
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '操作时间：${_formatDate(entry.createdAt)}',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
          if (!compact) ...[
            const SizedBox(height: 4),
            Text(
              '到期变化：${_formatDate(entry.oldExpireAt)} → '
              '${_formatDate(entry.newExpireAt)}',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  String _formatDate(DateTime? value) {
    if (value == null) return '无';
    return value.toLocal().toString().split('.').first;
  }
}
