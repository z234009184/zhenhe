import 'package:flutter/material.dart';

/// 帧盒文音的深浅色设计令牌。
class ZhColors extends ThemeExtension<ZhColors> {
  const ZhColors({
    required this.bg,
    required this.surface,
    required this.elevated,
    required this.brand,
    required this.onBrand,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.divider,
    required this.success,
    required this.warning,
    required this.error,
    required this.scrim,
  });

  final Color bg;
  final Color surface;
  final Color elevated;
  final Color brand;
  final Color onBrand;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color divider;
  final Color success;
  final Color warning;
  final Color error;
  final Color scrim;

  static const ZhColors dark = ZhColors(
    bg: Color(0xFF191917),
    surface: Color(0xFF222220),
    elevated: Color(0xFF2B2B27),
    brand: Color(0xFFBED66D),
    onBrand: Color(0xFF191917),
    textPrimary: Color(0xFFEFEEE8),
    textSecondary: Color(0xFFBDBDB1),
    textTertiary: Color(0xFF96968B),
    divider: Color(0x14FFFFFF),
    success: Color(0xFF3DD68C),
    warning: Color(0xFFF5B544),
    error: Color(0xFFFF5C6C),
    scrim: Color(0x99000000),
  );

  static const ZhColors light = ZhColors(
    bg: Color(0xFFF5F3EE),
    surface: Color(0xFFFFFFFF),
    elevated: Color(0xFFEAE7DF),
    brand: Color(0xFF526A20),
    onBrand: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF282823),
    textSecondary: Color(0xFF615F56),
    textTertiary: Color(0xFF77766C),
    divider: Color(0x14000000),
    success: Color(0xFF0A7F4C),
    warning: Color(0xFF9A600A),
    error: Color(0xFFD02A38),
    scrim: Color(0x66000000),
  );

  /// 未注册扩展时，按当前主题亮度回落到默认令牌。
  static ZhColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<ZhColors>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  ZhColors copyWith({
    Color? bg,
    Color? surface,
    Color? elevated,
    Color? brand,
    Color? onBrand,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? divider,
    Color? success,
    Color? warning,
    Color? error,
    Color? scrim,
  }) {
    return ZhColors(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      elevated: elevated ?? this.elevated,
      brand: brand ?? this.brand,
      onBrand: onBrand ?? this.onBrand,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      divider: divider ?? this.divider,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      error: error ?? this.error,
      scrim: scrim ?? this.scrim,
    );
  }

  @override
  ZhColors lerp(covariant ZhColors? other, double t) {
    if (other == null || t == 0) return this;
    if (t == 1) return other;
    return ZhColors(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      elevated: Color.lerp(elevated, other.elevated, t)!,
      brand: Color.lerp(brand, other.brand, t)!,
      onBrand: Color.lerp(onBrand, other.onBrand, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      error: Color.lerp(error, other.error, t)!,
      scrim: Color.lerp(scrim, other.scrim, t)!,
    );
  }
}
