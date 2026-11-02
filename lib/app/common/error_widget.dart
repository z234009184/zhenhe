import 'package:flutter/material.dart';

import '../design/components/zh_button.dart';
import '../design/tokens/zh_colors.dart';
import '../design/tokens/zh_metrics.dart';
import '../design/tokens/zh_typography.dart';

class ErrorAnimateWidget extends StatelessWidget {
  final VoidCallback? onPressed;
  const ErrorAnimateWidget({super.key, this.onPressed});

  @override
  Widget build(BuildContext context) {
    final colors = ZhColors.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(ZhSpace.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: Colors.white,
              size: ZhSpace.xxl,
            ),
            const SizedBox(height: ZhSpace.sm),
            Text(
              '加载失败',
              style: ZhTypography.body(colors).copyWith(color: Colors.white),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: ZhSpace.sm),
            InkWell(
              onTap: onPressed,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: ZhSpace.md),
                child: Text(
                  '点击重试或更换片源',
                  style: ZhTypography.callout(
                    colors,
                  ).copyWith(color: Colors.white),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            const SizedBox(height: ZhSpace.md),
            ZhButton(label: '重试', onPressed: onPressed),
          ],
        ),
      ),
    );
  }
}
