import 'package:flutter/material.dart';
import '../theme/theme_manager.dart';

/// 应用颜色方案
class AppColorScheme {
  final Color primary;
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

  /// 获取颜色方案
  static AppColorScheme getScheme(
    AppThemeMode themeMode,
    Brightness brightness,
  ) {
    switch (themeMode) {
      case AppThemeMode.dark:
        return _darkScheme(brightness);
      case AppThemeMode.purple:
        return _purpleScheme(brightness);
      case AppThemeMode.blue:
        return _blueScheme(brightness);
      case AppThemeMode.green:
        return _greenScheme(brightness);
      case AppThemeMode.orange:
        return _orangeScheme(brightness);
      case AppThemeMode.pink:
        return _pinkScheme(brightness);
      case AppThemeMode.cyan:
        return _cyanScheme(brightness);
      case AppThemeMode.indigo:
        return _indigoScheme(brightness);
    }
  }

  /// 经典主题方案
  static AppColorScheme _darkScheme(Brightness brightness) {
    if (brightness == Brightness.light) {
      // 经典主题 + 白天模式
      return const AppColorScheme(
        primary: Color(0xFF6A52C7), // 紫色
        secondary: Color(0xFF2D2D44), // 深灰
        surface: Color(0xFF1C1C1F), // 背景色
        background: Color(0xFFF0F0F0), // 主色
        cardBackground: Color(0xFFFFFFFF), // 主色
        textPrimary: Color(0xFF000000), // 黑色
        textSecondary: Color(0xFF666666), // 深灰
        textTertiary: Color(0xFF999999), // 中灰
        success: Color(0xFF4CAF50), // 绿色
        error: Color(0xFFF44336), // 红色
        warning: Color(0xFFFF9800), // 橙色
        divider: Color(0xFFDDDDDD), // 分割线
        mask: Color(0x66FFFFFF), // 遮罩
      );
    } else {
      // 经典主题 + 黑夜模式
      return const AppColorScheme(
        primary: Color(0xFF6A52C7), // 紫色
        secondary: Color(0xFF2D2D44), // 深灰
        surface: Color(0xFF1C1C1F), // 背景色
        background: Color(0xFF111111), // 主色
        cardBackground: Color(0xFF000000), // 主色
        textPrimary: Color(0xFFFFFFFF), // 白色
        textSecondary: Color(0xFF999999), // 中灰
        textTertiary: Color(0xFF666666), // 深灰
        success: Color(0xFF4CAF50), // 绿色
        error: Color(0xFFF44336), // 红色
        warning: Color(0xFFFF9800), // 橙色
        divider: Color(0xFF29292B), // 分割线
        mask: Color(0x66000000), // 遮罩
      );
    }
  }

  /// 紫色主题方案
  static AppColorScheme _purpleScheme(Brightness brightness) {
    if (brightness == Brightness.light) {
      // 紫色主题 + 白天模式
      return const AppColorScheme(
        primary: Color(0xFF9C27B0), // 深紫色
        secondary: Color(0xFFF3E5F5), // 浅紫背景
        surface: Color(0xFFFFFFFF), // 白色
        background: Color(0xFFF3E5F5), // 浅紫背景
        cardBackground: Color(0xFFFFFFFF), // 主色
        textPrimary: Color(0xFF000000), // 黑色
        textSecondary: Color(0xFF666666), // 深灰
        textTertiary: Color(0xFF999999), // 中灰
        success: Color(0xFF4CAF50), // 绿色
        error: Color(0xFFF44336), // 红色
        warning: Color(0xFFFF9800), // 橙色
        divider: Color(0xFFDDDDDD), // 分割线
        mask: Color(0x66FFFFFF), // 遮罩
      );
    } else {
      // 紫色主题 + 黑夜模式
      return const AppColorScheme(
        primary: Color(0xFF9C27B0), // 深紫色
        secondary: Color(0xFF2D1B69), // 深紫背景
        surface: Color(0xFF1A0B2E), // 深紫背景
        background: Color(0xFF0D0621), // 最深紫背景
        cardBackground: Color(0xFF000000), // 主色
        textPrimary: Color(0xFFFFFFFF), // 白色
        textSecondary: Color(0xFFB39DDB), // 浅紫
        textTertiary: Color(0xFF9575CD), // 中紫
        success: Color(0xFF4CAF50), // 绿色
        error: Color(0xFFF44336), // 红色
        warning: Color(0xFFFF9800), // 橙色
        divider: Color(0xFF29292B), // 分割线
        mask: Color(0x66000000), // 遮罩
      );
    }
  }

  /// 蓝色主题方案
  static AppColorScheme _blueScheme(Brightness brightness) {
    if (brightness == Brightness.light) {
      // 蓝色主题 + 白天模式
      return const AppColorScheme(
        primary: Color(0xFF2196F3), // 蓝色
        secondary: Color(0xFFE3F2FD), // 浅蓝背景
        surface: Color(0xFFFFFFFF), // 白色
        background: Color(0xFFE3F2FD), // 浅蓝背景
        cardBackground: Color(0xFFFFFFFF), // 主色
        textPrimary: Color(0xFF000000), // 黑色
        textSecondary: Color(0xFF666666), // 深灰
        textTertiary: Color(0xFF999999), // 中灰
        success: Color(0xFF4CAF50), // 绿色
        error: Color(0xFFF44336), // 红色
        warning: Color(0xFFFF9800), // 橙色
        divider: Color(0xFFDDDDDD), // 分割线
        mask: Color(0x66FFFFFF), // 遮罩
      );
    } else {
      // 蓝色主题 + 黑夜模式
      return const AppColorScheme(
        primary: Color(0xFF2196F3), // 蓝色
        secondary: Color(0xFF1E3A8A), // 深蓝背景
        surface: Color(0xFF1E1E2E), // 深蓝背景
        background: Color(0xFF0F172A), // 最深蓝背景
        cardBackground: Color(0xFF000000), // 主色
        textPrimary: Color(0xFFFFFFFF), // 白色
        textSecondary: Color(0xFF93C5FD), // 浅蓝
        textTertiary: Color(0xFF60A5FA), // 中蓝
        success: Color(0xFF4CAF50), // 绿色
        error: Color(0xFFF44336), // 红色
        warning: Color(0xFFFF9800), // 橙色
        divider: Color(0xFF29292B), // 分割线
        mask: Color(0x66000000), // 遮罩
      );
    }
  }

  /// 绿色主题方案
  static AppColorScheme _greenScheme(Brightness brightness) {
    if (brightness == Brightness.light) {
      // 绿色主题 + 白天模式
      return const AppColorScheme(
        primary: Color(0xFF4CAF50), // 绿色
        secondary: Color(0xFFE8F5E8), // 浅绿背景
        surface: Color(0xFFFFFFFF), // 白色
        background: Color(0xFFE8F5E8), // 浅绿背景
        cardBackground: Color(0xFFFFFFFF), // 白色卡片
        textPrimary: Color(0xFF000000), // 黑色
        textSecondary: Color(0xFF666666), // 深灰
        textTertiary: Color(0xFF999999), // 中灰
        success: Color(0xFF4CAF50), // 绿色
        error: Color(0xFFF44336), // 红色
        warning: Color(0xFFFF9800), // 橙色
        divider: Color(0xFFDDDDDD), // 分割线
        mask: Color(0x66FFFFFF), // 遮罩
      );
    } else {
      // 绿色主题 + 黑夜模式
      return const AppColorScheme(
        primary: Color(0xFF4CAF50), // 绿色
        secondary: Color(0xFF1B5E20), // 深绿背景
        surface: Color(0xFF0D1B0D), // 深绿背景
        background: Color(0xFF0A150A), // 最深绿背景
        cardBackground: Color(0xFF000000), // 黑色卡片
        textPrimary: Color(0xFFFFFFFF), // 白色
        textSecondary: Color(0xFFA5D6A7), // 浅绿
        textTertiary: Color(0xFF81C784), // 中绿
        success: Color(0xFF4CAF50), // 绿色
        error: Color(0xFFF44336), // 红色
        warning: Color(0xFFFF9800), // 橙色
        divider: Color(0xFF29292B), // 分割线
        mask: Color(0x66000000), // 遮罩
      );
    }
  }

  /// 橙色主题方案
  static AppColorScheme _orangeScheme(Brightness brightness) {
    if (brightness == Brightness.light) {
      // 橙色主题 + 白天模式
      return const AppColorScheme(
        primary: Color(0xFFFF9800), // 橙色
        secondary: Color(0xFFFFF3E0), // 浅橙背景
        surface: Color(0xFFFFFFFF), // 白色
        background: Color(0xFFFFF3E0), // 浅橙背景
        cardBackground: Color(0xFFFFFFFF), // 白色卡片
        textPrimary: Color(0xFF000000), // 黑色
        textSecondary: Color(0xFF666666), // 深灰
        textTertiary: Color(0xFF999999), // 中灰
        success: Color(0xFF4CAF50), // 绿色
        error: Color(0xFFF44336), // 红色
        warning: Color(0xFFFF9800), // 橙色
        divider: Color(0xFFDDDDDD), // 分割线
        mask: Color(0x66FFFFFF), // 遮罩
      );
    } else {
      // 橙色主题 + 黑夜模式
      return const AppColorScheme(
        primary: Color(0xFFFF9800), // 橙色
        secondary: Color(0xFFE65100), // 深橙背景
        surface: Color(0xFF1A0E00), // 深橙背景
        background: Color(0xFF0D0700), // 最深橙背景
        cardBackground: Color(0xFF000000), // 黑色卡片
        textPrimary: Color(0xFFFFFFFF), // 白色
        textSecondary: Color(0xFFFFB74D), // 浅橙
        textTertiary: Color(0xFFFFA726), // 中橙
        success: Color(0xFF4CAF50), // 绿色
        error: Color(0xFFF44336), // 红色
        warning: Color(0xFFFF9800), // 橙色
        divider: Color(0xFF29292B), // 分割线
        mask: Color(0x66000000), // 遮罩
      );
    }
  }

  /// 粉色主题方案
  static AppColorScheme _pinkScheme(Brightness brightness) {
    if (brightness == Brightness.light) {
      // 粉色主题 + 白天模式
      return const AppColorScheme(
        primary: Color(0xFFE91E63), // 粉色
        secondary: Color(0xFFFCE4EC), // 浅粉背景
        surface: Color(0xFFFFFFFF), // 白色
        background: Color(0xFFFCE4EC), // 浅粉背景
        cardBackground: Color(0xFFFFFFFF), // 白色卡片
        textPrimary: Color(0xFF000000), // 黑色
        textSecondary: Color(0xFF666666), // 深灰
        textTertiary: Color(0xFF999999), // 中灰
        success: Color(0xFF4CAF50), // 绿色
        error: Color(0xFFF44336), // 红色
        warning: Color(0xFFFF9800), // 橙色
        divider: Color(0xFFDDDDDD), // 分割线
        mask: Color(0x66FFFFFF), // 遮罩
      );
    } else {
      // 粉色主题 + 黑夜模式
      return const AppColorScheme(
        primary: Color(0xFFE91E63), // 粉色
        secondary: Color(0xFF880E4F), // 深粉背景
        surface: Color(0xFF1A0A0F), // 深粉背景
        background: Color(0xFF0D0508), // 最深粉背景
        cardBackground: Color(0xFF000000), // 黑色卡片
        textPrimary: Color(0xFFFFFFFF), // 白色
        textSecondary: Color(0xFFF8BBD9), // 浅粉
        textTertiary: Color(0xFFF48FB1), // 中粉
        success: Color(0xFF4CAF50), // 绿色
        error: Color(0xFFF44336), // 红色
        warning: Color(0xFFFF9800), // 橙色
        divider: Color(0xFF29292B), // 分割线
        mask: Color(0x66000000), // 遮罩
      );
    }
  }

  /// 青色主题方案
  static AppColorScheme _cyanScheme(Brightness brightness) {
    if (brightness == Brightness.light) {
      // 青色主题 + 白天模式
      return const AppColorScheme(
        primary: Color(0xFF00BCD4), // 青色
        secondary: Color(0xFFE0F2F1), // 浅青背景
        surface: Color(0xFFFFFFFF), // 白色
        background: Color(0xFFE0F2F1), // 浅青背景
        cardBackground: Color(0xFFFFFFFF), // 白色卡片
        textPrimary: Color(0xFF000000), // 黑色
        textSecondary: Color(0xFF666666), // 深灰
        textTertiary: Color(0xFF999999), // 中灰
        success: Color(0xFF4CAF50), // 绿色
        error: Color(0xFFF44336), // 红色
        warning: Color(0xFFFF9800), // 橙色
        divider: Color(0xFFDDDDDD), // 分割线
        mask: Color(0x66FFFFFF), // 遮罩
      );
    } else {
      // 青色主题 + 黑夜模式
      return const AppColorScheme(
        primary: Color(0xFF00BCD4), // 青色
        secondary: Color(0xFF006064), // 深青背景
        surface: Color(0xFF0A1A1B), // 深青背景
        background: Color(0xFF050D0E), // 最深青背景
        cardBackground: Color(0xFF000000), // 黑色卡片
        textPrimary: Color(0xFFFFFFFF), // 白色
        textSecondary: Color(0xFF80DEEA), // 浅青
        textTertiary: Color(0xFF4DD0E1), // 中青
        success: Color(0xFF4CAF50), // 绿色
        error: Color(0xFFF44336), // 红色
        warning: Color(0xFFFF9800), // 橙色
        divider: Color(0xFF29292B), // 分割线
        mask: Color(0x66000000), // 遮罩
      );
    }
  }

  /// 靛蓝主题方案
  static AppColorScheme _indigoScheme(Brightness brightness) {
    if (brightness == Brightness.light) {
      // 靛蓝主题 + 白天模式
      return const AppColorScheme(
        primary: Color(0xFF3F51B5), // 靛蓝
        secondary: Color(0xFFE8EAF6), // 浅靛背景
        surface: Color(0xFFFFFFFF), // 白色
        background: Color(0xFFE8EAF6), // 浅靛背景
        cardBackground: Color(0xFFFFFFFF), // 白色卡片
        textPrimary: Color(0xFF000000), // 黑色
        textSecondary: Color(0xFF666666), // 深灰
        textTertiary: Color(0xFF999999), // 中灰
        success: Color(0xFF4CAF50), // 绿色
        error: Color(0xFFF44336), // 红色
        warning: Color(0xFFFF9800), // 橙色
        divider: Color(0xFFDDDDDD), // 分割线
        mask: Color(0x66FFFFFF), // 遮罩
      );
    } else {
      // 靛蓝主题 + 黑夜模式
      return const AppColorScheme(
        primary: Color(0xFF3F51B5), // 靛蓝
        secondary: Color(0xFF1A237E), // 深靛背景
        surface: Color(0xFF0A0E1A), // 深靛背景
        background: Color(0xFF05070D), // 最深靛背景
        cardBackground: Color(0xFF000000), // 黑色卡片
        textPrimary: Color(0xFFFFFFFF), // 白色
        textSecondary: Color(0xFF9FA8DA), // 浅靛
        textTertiary: Color(0xFF7986CB), // 中靛
        success: Color(0xFF4CAF50), // 绿色
        error: Color(0xFFF44336), // 红色
        warning: Color(0xFFFF9800), // 橙色
        divider: Color(0xFF29292B), // 分割线
        mask: Color(0x66000000), // 遮罩
      );
    }
  }
}
