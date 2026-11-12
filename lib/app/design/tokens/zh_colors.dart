import 'package:flutter/material.dart';

/// 帧盒文音的深浅色设计令牌。
class ZhColors extends ThemeExtension<ZhColors> {
  const ZhColors({
    required this.bg,
    required this.surface,
    required this.elevated,
    required this.brand,
    required this.onBrand,
    required this.coin,
    required this.coral,
    required this.blue,
    required this.violet,
    required this.teal,
    required this.amber,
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

  /// 金币余额与会员兑换价格，不复用警告色。
  final Color coin;

  /// 内容分类的强调色，明暗模式分别校准可读性。
  final Color coral;
  final Color blue;
  final Color violet;
  final Color teal;
  final Color amber;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color divider;
  final Color success;
  final Color warning;
  final Color error;
  final Color scrim;

  static const ZhColors dark = ZhColors(
    bg: Color(0xFF141820),
    surface: Color(0xFF1E2430),
    elevated: Color(0xFF293141),
    brand: Color(0xFFC4DC82),
    onBrand: Color(0xFF141820),
    coin: Color(0xFFE5C07B),
    textPrimary: Color(0xFFF3F5FA),
    textSecondary: Color(0xFFC0C7D4),
    textTertiary: Color(0xFF9CA7BB),
    divider: Color(0x14FFFFFF),
    success: Color(0xFF3DD68C),
    warning: Color(0xFFF5B544),
    error: Color(0xFFFF5C6C),
    scrim: Color(0x99000000),
    coral: Color(0xFFFFA28F),
    blue: Color(0xFF8CBFFF),
    violet: Color(0xFFC4ACFF),
    teal: Color(0xFF79D9C5),
    amber: Color(0xFFF4CD85),
  );

  static const ZhColors light = ZhColors(
    bg: Color(0xFFF4F6FB),
    surface: Color(0xFFFFFFFF),
    elevated: Color(0xFFE8EDF5),
    brand: Color(0xFF47651C),
    onBrand: Color(0xFFFFFFFF),
    coin: Color(0xFF805B18),
    textPrimary: Color(0xFF1D293B),
    textSecondary: Color(0xFF526078),
    textTertiary: Color(0xFF69788E),
    divider: Color(0x14000000),
    success: Color(0xFF0A7F4C),
    warning: Color(0xFF9A600A),
    error: Color(0xFFD02A38),
    scrim: Color(0x66000000),
    coral: Color(0xFFAE4331),
    blue: Color(0xFF245EB1),
    violet: Color(0xFF6B48B5),
    teal: Color(0xFF187563),
    amber: Color(0xFF865B16),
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
    Color? coin,
    Color? coral,
    Color? blue,
    Color? violet,
    Color? teal,
    Color? amber,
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
      coin: coin ?? this.coin,
      coral: coral ?? this.coral,
      blue: blue ?? this.blue,
      violet: violet ?? this.violet,
      teal: teal ?? this.teal,
      amber: amber ?? this.amber,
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
      coin: Color.lerp(coin, other.coin, t)!,
      coral: Color.lerp(coral, other.coral, t)!,
      blue: Color.lerp(blue, other.blue, t)!,
      violet: Color.lerp(violet, other.violet, t)!,
      teal: Color.lerp(teal, other.teal, t)!,
      amber: Color.lerp(amber, other.amber, t)!,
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
