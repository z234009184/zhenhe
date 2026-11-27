import 'package:zhenhe/app/modules/home/controllers/home_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../design/tokens/zh_colors.dart';
import '../../../design/tokens/zh_metrics.dart';
import '../../../design/tokens/zh_typography.dart';

class DBSearchBar extends GetView<HomeController> {
  const DBSearchBar({super.key});

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return Semantics(
      button: true,
      label: '搜索影视',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            controller.onJumpSearch();
          },
          borderRadius: BorderRadius.circular(ZhRadius.hero),
          child: AnimatedContainer(
            duration: ZhMotion.fast,
            height: ZhSize.minTap,
            decoration: BoxDecoration(
              color: c.brand.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(ZhRadius.hero),
              border: Border.all(
                color: c.brand.withValues(alpha: 0.18),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                const SizedBox(width: ZhSpace.md),
                Icon(Icons.search_rounded, size: ZhSpace.xl, color: c.brand),
                const SizedBox(width: ZhSpace.sm),
                Expanded(
                  child: Text(
                    '搜索电影、剧集',
                    overflow: TextOverflow.ellipsis,
                    style: ZhTypography.callout(c),
                    softWrap: false,
                  ),
                ),
                const SizedBox(width: ZhSpace.md),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
