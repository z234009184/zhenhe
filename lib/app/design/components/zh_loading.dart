import 'package:flutter/material.dart';

import '../tokens/zh_colors.dart';
import '../tokens/zh_metrics.dart';
import '../tokens/zh_typography.dart';

/// 加载进度及可选说明。
class ZhLoading extends StatelessWidget {
  const ZhLoading({super.key, this.message});
  final String? message;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return Semantics(
      liveRegion: true,
      label: message ?? '加载中',
      child: ExcludeSemantics(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(ZhSpace.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox.square(
                  dimension: ZhSpace.xxl,
                  child: CircularProgressIndicator(
                    color: c.brand,
                    backgroundColor: c.elevated,
                    strokeWidth: ZhSpace.xs,
                  ),
                ),
                if (message != null) ...[
                  const SizedBox(height: ZhSpace.md),
                  Text(
                    message!,
                    textAlign: TextAlign.center,
                    style: ZhTypography.body(
                      c,
                    ).copyWith(color: c.textSecondary),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
