import 'package:flutter/material.dart';

import '../tokens/zh_colors.dart';
import '../tokens/zh_metrics.dart';
import '../tokens/zh_typography.dart';

import 'zh_button.dart';

/// 内容分区及可选的更多入口。
class ZhSection extends StatelessWidget {
  const ZhSection({
    super.key,
    required this.title,
    this.onMore,
    required this.child,
  });
  final String title;
  final VoidCallback? onMore;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(title, style: ZhTypography.headline(c)),
              ),
            ),
            if (onMore != null) ...[
              const SizedBox(width: ZhSpace.sm),
              ZhButton(
                label: '更多',
                variant: ZhButtonVariant.text,
                onPressed: onMore,
              ),
            ],
          ],
        ),
        const SizedBox(height: ZhSpace.md),
        child,
      ],
    );
  }
}
