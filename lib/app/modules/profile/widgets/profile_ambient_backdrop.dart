import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:flutter/material.dart';

import '../../../design/colors/app_colors.dart';

/// 个人中心的氛围背景；头部使用品牌渐变，页面其余区域保持静态。
class ProfileAmbientBackdrop extends StatelessWidget {
  const ProfileAmbientBackdrop({super.key, this.hero = false});

  final bool hero;

  @override
  Widget build(BuildContext context) {
    final colors = ZhColors.of(context);
    final highContrast = MediaQuery.highContrastOf(context);
    final primary = AppColors.primary;

    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: hero ? colors.bg : AppColors.background,
          gradient: hero
              ? LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    colors.brand.withValues(alpha: highContrast ? 0.2 : 0.45),
                    colors.bg,
                  ],
                )
              : null,
        ),
        child: hero
            ? const SizedBox.expand()
            : highContrast
            ? const SizedBox.expand()
            : Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  Positioned(
                    top: 110,
                    right: -120,
                    child: _SoftOrb(
                      size: 300,
                      color: primary.withValues(alpha: 0.07),
                    ),
                  ),
                  Positioned(
                    top: 470,
                    left: -160,
                    child: _SoftOrb(
                      size: 340,
                      color: AppColors.primary.withValues(alpha: 0.045),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _SoftOrb extends StatelessWidget {
  const _SoftOrb({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
      ),
    );
  }
}
