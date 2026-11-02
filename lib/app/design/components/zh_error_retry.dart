import 'package:flutter/material.dart';

import 'zh_empty_state.dart';

/// 失败提示与重试入口。
class ZhErrorRetry extends StatelessWidget {
  const ZhErrorRetry({super.key, this.message = '加载失败', required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => ZhEmptyState(
    title: message,
    icon: Icons.error_outline,
    actionLabel: '重试',
    onAction: onRetry,
  );
}
