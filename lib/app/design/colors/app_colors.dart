import 'package:flutter/material.dart';
import '../theme/theme_manager.dart';
import 'app_color_scheme.dart';

/// 应用颜色系统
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
