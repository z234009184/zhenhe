import 'package:flutter/material.dart';
import '../tokens/zh_colors.dart';

/// 应用颜色方案
class AppColorScheme {
  final Color primary;
  final Color onPrimary;
  final Color secondary;
  final Color surface;
  final Color background;
  final Color cardBackground;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color success;
  final Color error;
  final Color warning;
  final Color divider;
  final Color mask;

  const AppColorScheme({
    required this.primary,
    required this.onPrimary,
    required this.secondary,
    required this.surface,
    required this.background,
    required this.cardBackground,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.success,
    required this.error,
    required this.warning,
    required this.divider,
    required this.mask,
  });

  /// 将生效亮度对应的设计令牌映射到既有颜色接口。
  static AppColorScheme getScheme(Brightness brightness) {
    final colors = brightness == Brightness.dark
        ? ZhColors.dark
        : ZhColors.light;
    return AppColorScheme(
      primary: colors.brand,
      onPrimary: colors.onBrand,
      secondary: colors.violet,
      surface: colors.elevated,
      background: colors.bg,
      cardBackground: colors.surface,
      textPrimary: colors.textPrimary,
      textSecondary: colors.textSecondary,
      textTertiary: colors.textTertiary,
      success: colors.success,
      error: colors.error,
      warning: colors.warning,
      divider: colors.divider,
      mask: colors.scrim,
    );
  }
}
