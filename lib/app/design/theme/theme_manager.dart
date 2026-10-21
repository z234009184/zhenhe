import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '../colors/app_color_scheme.dart';

/// 主题模式枚举
enum AppThemeMode { dark, purple, blue, green, orange, pink, cyan, indigo }

/// 主题管理器
class ThemeManager {
  static final Rx<AppThemeMode> currentTheme = AppThemeMode.dark.obs;
  static final Rx<Brightness> currentBrightness = Brightness.dark.obs;

  // 主题存储键
  static const String _themeKey = 'selected_theme';
  static const String _brightnessKey = 'selected_brightness';

  /// 初始化主题管理器
  static void init() {
    _loadSavedTheme();
    _loadSavedBrightness();

    // 初始化系统栏样式
    _applySystemUiOverlayStyle();
  }

  /// 切换主题模式
  static void switchTheme(AppThemeMode mode) {
    currentTheme.value = mode;
    GetStorage().write(_themeKey, mode.name);
    _applySystemUiOverlayStyle();
  }

  /// 切换亮度模式（白天/黑夜）
  static void switchBrightness(Brightness brightness) {
    currentBrightness.value = brightness;
    GetStorage().write(_brightnessKey, brightness.name);

    // 更新系统栏颜色和按钮明暗
    _applySystemUiOverlayStyle();
  }

  /// 当前应用主题对应的完整系统栏样式。
  static SystemUiOverlayStyle get systemUiOverlayStyle {
    final isDark = currentBrightness.value == Brightness.dark;

    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      systemStatusBarContrastEnforced: false,
      systemNavigationBarColor: currentColorScheme.background,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: isDark
          ? Brightness.light
          : Brightness.dark,
      systemNavigationBarContrastEnforced: false,
    );
  }

  /// 在保留当前 App 导航栏配置的前提下，覆盖状态栏图标明暗。
  ///
  /// [foregroundBrightness] 表示状态栏图标的亮度；iOS 使用的
  /// [SystemUiOverlayStyle.statusBarBrightness] 与图标亮度取反。
  static SystemUiOverlayStyle systemUiOverlayStyleWithStatusBarForeground(
    Brightness foregroundBrightness,
  ) {
    return systemUiOverlayStyle.copyWith(
      statusBarIconBrightness: foregroundBrightness,
      statusBarBrightness: foregroundBrightness == Brightness.light
          ? Brightness.dark
          : Brightness.light,
    );
  }

  /// 将当前应用主题同步到系统栏。
  static void _applySystemUiOverlayStyle() {
    SystemChrome.setSystemUIOverlayStyle(systemUiOverlayStyle);
  }

  /// 获取当前颜色方案
  static AppColorScheme get currentColorScheme {
    return AppColorScheme.getScheme(
      currentTheme.value,
      currentBrightness.value,
    );
  }

  /// 加载保存的主题
  static void _loadSavedTheme() {
    final saved = GetStorage().read(_themeKey);
    if (saved != null) {
      try {
        currentTheme.value = AppThemeMode.values.firstWhere(
          (e) => e.name == saved,
          orElse: () => AppThemeMode.dark,
        );
      } catch (e) {
        currentTheme.value = AppThemeMode.dark;
      }
    }
  }

  /// 加载保存的亮度
  static void _loadSavedBrightness() {
    final saved = GetStorage().read(_brightnessKey);
    if (saved != null) {
      try {
        currentBrightness.value = Brightness.values.firstWhere(
          (e) => e.name == saved,
          orElse: () => Brightness.dark,
        );
      } catch (e) {
        currentBrightness.value = Brightness.dark;
      }
    }
  }

  /// 获取主题名称
  static String getThemeName(AppThemeMode mode) {
    switch (mode) {
      case AppThemeMode.dark:
        return '经典';
      case AppThemeMode.purple:
        return '紫色';
      case AppThemeMode.blue:
        return '蓝色';
      case AppThemeMode.green:
        return '绿色';
      case AppThemeMode.orange:
        return '橙色';
      case AppThemeMode.pink:
        return '粉色';
      case AppThemeMode.cyan:
        return '青色';
      case AppThemeMode.indigo:
        return '靛蓝';
    }
  }

  /// 获取亮度名称
  static String getBrightnessName(Brightness brightness) {
    switch (brightness) {
      case Brightness.dark:
        return '黑夜模式';
      case Brightness.light:
        return '白天模式';
    }
  }
}
