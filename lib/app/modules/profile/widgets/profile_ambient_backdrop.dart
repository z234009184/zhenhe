import 'package:flutter/material.dart';

import '../../../common/power_aware_lottie.dart';
import '../../../design/colors/app_colors.dart';

/// 个人中心的氛围背景；头部使用原 Lottie，页面其余区域保持静态。
class ProfileAmbientBackdrop extends StatelessWidget {
  const ProfileAmbientBackdrop({super.key, this.hero = false});

  final bool hero;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);
    final primary = AppColors.primary;
    final secondary = AppColors.secondary;

    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: hero
                ? [
                    Color.lerp(primary, const Color(0xFF17122D), 0.52)!,
                    Color.lerp(primary, const Color(0xFF33205B), 0.46)!,
                    Color.lerp(secondary, const Color(0xFF7A285E), 0.68)!,
                  ]
                : [
                    AppColors.background,
                    Color.lerp(
                      AppColors.background,
                      primary,
                      isDark ? 0.08 : 0.045,
                    )!,
                    AppColors.background,
                  ],
          ),
        ),
        child: hero
            ? Stack(
                fit: StackFit.expand,
                children: [
                  PowerAwareLottie.asset(
                    isDark
                        ? 'assets/other/underwater-ocean_fish.json'
                        : 'assets/other/top_gradient_bg.json',
                    key: ValueKey('profile_hero_${isDark ? 'dark' : 'light'}'),
                    fit: BoxFit.cover,
                  ),
                  if (highContrast)
                    ColoredBox(color: Colors.black.withValues(alpha: 0.18)),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      height: 82,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.2),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              )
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
                      color: const Color(0xFFCF4B9B).withValues(alpha: 0.045),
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
