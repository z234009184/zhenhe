import 'package:flutter/material.dart';
import '../theme/theme_manager.dart';
import 'app_color_scheme.dart';
import '../typography/app_text_styles.dart';
import '../typography/special_text_styles.dart';

/// 应用颜色系统 - 新版本
class AppColors {
  /// 获取当前颜色方案
  static AppColorScheme get _scheme => ThemeManager.currentColorScheme;

  // 主要颜色
  static Color get primary => _scheme.primary;
  static Color get onPrimary => _scheme.onPrimary;
  static Color get secondary => _scheme.secondary;
  static Color get surface => _scheme.surface;
  static Color get background => _scheme.background;
  static Color get cardBackground => _scheme.cardBackground;

  // 文字颜色
  static Color get textPrimary => _scheme.textPrimary;
  static Color get textSecondary => _scheme.textSecondary;
  static Color get textTertiary => _scheme.textTertiary;

  // 功能颜色
  static Color get success => _scheme.success;
  static Color get error => _scheme.error;
  static Color get warning => _scheme.warning;

  // 其他颜色
  static Color get divider => _scheme.divider;
  static Color get mask => _scheme.mask;

  // 基础颜色（固定不变）
  static const Color transparent = Colors.transparent;
  static const Color black = Colors.black;
  static const Color white = Colors.white;

  // 渐变颜色
  static List<Color> get maskGradient => [
    mask,
    mask.withOpacity(0.8),
    mask.withOpacity(1.0),
  ];

  static List<Color> get primaryGradient => [
    primary,
    primary.withOpacity(0.8),
    primary.withOpacity(0.6),
  ];

  // 遮罩渐变变体
  static List<Color> get maskGradientLight => [
    mask.withOpacity(0.2),
    mask.withOpacity(0.4),
    mask.withOpacity(1.0),
  ];

  static List<Color> get maskGradientStrong => [
    mask.withOpacity(0.87),
    mask.withOpacity(0.6),
    mask.withOpacity(0.0),
  ];

  static List<Color> get maskGradientBlack => [
    Colors.black.withOpacity(0.87),
    Colors.black.withOpacity(0.6),
    Colors.black.withOpacity(0.0),
  ];

  /// 生成随机颜色（用于测试）
  static Color randomColor() {
    return Color.fromARGB(
      255,
      (DateTime.now().millisecondsSinceEpoch % 256),
      ((DateTime.now().millisecondsSinceEpoch + 100) % 256),
      ((DateTime.now().millisecondsSinceEpoch + 200) % 256),
    );
  }
}

/// 应用文字样式系统 - 新版本
class AppTextStyle {
  // 显示样式
  static TextStyle get displayLarge => AppTextStyles.displayLarge;
  static TextStyle get displayMedium => AppTextStyles.displayMedium;
  static TextStyle get displaySmall => AppTextStyles.displaySmall;

  // 标题样式
  static TextStyle get headlineLarge => AppTextStyles.headlineLarge;
  static TextStyle get headlineMedium => AppTextStyles.headlineMedium;
  static TextStyle get headlineSmall => AppTextStyles.headlineSmall;

  // 正文样式
  static TextStyle get bodyLarge => AppTextStyles.bodyLarge;
  static TextStyle get bodyMedium => AppTextStyles.bodyMedium;
  static TextStyle get bodySmall => AppTextStyles.bodySmall;

  // 标签样式
  static TextStyle get labelLarge => AppTextStyles.labelLarge;
  static TextStyle get labelMedium => AppTextStyles.labelMedium;
  static TextStyle get labelSmall => AppTextStyles.labelSmall;

  // 特殊样式
  static TextStyle get caption => AppTextStyles.caption;
  static TextStyle get overline => AppTextStyles.overline;

  // 系统字体样式
  static TextStyle get xiDisplayLarge => SpecialTextStyles.xiDisplayLarge;
  static TextStyle get xiHeadlineLarge => SpecialTextStyles.xiHeadlineLarge;
  static TextStyle get xiHeadlineMedium => SpecialTextStyles.xiHeadlineMedium;
  static TextStyle get xiHeadlineSmall => SpecialTextStyles.xiHeadlineSmall;
  static TextStyle get xiBodyLarge => SpecialTextStyles.xiBodyLarge;
  static TextStyle get xiBodyMedium => SpecialTextStyles.xiBodyMedium;
  static TextStyle get xiBodySmall => SpecialTextStyles.xiBodySmall;

  // 系统等宽数字样式
  static TextStyle get dinDisplayLarge => SpecialTextStyles.dinDisplayLarge;
  static TextStyle get dinHeadlineLarge => SpecialTextStyles.dinHeadlineLarge;
  static TextStyle get dinHeadlineMedium => SpecialTextStyles.dinHeadlineMedium;
  static TextStyle get dinHeadlineSmall => SpecialTextStyles.dinHeadlineSmall;
  static TextStyle get dinBodyLarge => SpecialTextStyles.dinBodyLarge;
  static TextStyle get dinBodyMedium => SpecialTextStyles.dinBodyMedium;
  static TextStyle get dinBodySmall => SpecialTextStyles.dinBodySmall;

  // 中等字重的系统等宽数字样式
  static TextStyle get dinMediumBodyLarge =>
      SpecialTextStyles.dinMediumBodyLarge;
  static TextStyle get dinMediumBodyMedium =>
      SpecialTextStyles.dinMediumBodyMedium;
  static TextStyle get dinMediumBodySmall =>
      SpecialTextStyles.dinMediumBodySmall;
}
