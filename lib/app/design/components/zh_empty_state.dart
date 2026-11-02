import 'package:flutter/material.dart';

import '../tokens/zh_colors.dart';
import '../tokens/zh_metrics.dart';
import '../tokens/zh_typography.dart';

import 'zh_button.dart';

/// 空内容提示，可按需提供操作。
class ZhEmptyState extends StatelessWidget {
  const ZhEmptyState({
    super.key,
    required this.title,
    this.message,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
  });
  final String title;
  final String? message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(ZhSpace.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: ZhSize.button, color: c.textTertiary),
            const SizedBox(height: ZhSpace.lg),
            Text(
              title,
              textAlign: TextAlign.center,
              style: ZhTypography.headline(c),
            ),
            if (message != null) ...[
              const SizedBox(height: ZhSpace.sm),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: ZhTypography.body(c).copyWith(color: c.textSecondary),
              ),
            ],
            if (actionLabel != null) ...[
              const SizedBox(height: ZhSpace.lg),
              ZhButton(label: actionLabel!, onPressed: onAction),
            ],
          ],
        ),
      ),
    );
  }
}
