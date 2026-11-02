import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '../colors/app_color_scheme.dart';

/// 应用外观偏好。
enum AppAppearance { system, light, dark }

/// 应用级主题管理器，亮度观察者随应用保持注册。
class ThemeManager {
  static final Rx<AppAppearance> currentAppearance = AppAppearance.dark.obs;
  static final Rx<Brightness> currentBrightness = Brightness.dark.obs;

  static const String _appearanceKey = 'appearance_mode';
  static const String _brightnessKey = 'selected_brightness';
  static final _observer = _AppearanceObserver();
  static bool _observerRegistered = false;

  /// 每次初始化均重新读取偏好，旧键保留供兼容读取。
  static void init() {
    if (!_observerRegistered) {
      WidgetsBinding.instance.addObserver(_observer);
      _observerRegistered = true;
    }

    final storage = GetStorage();
    final hasAppearance = storage.hasData(_appearanceKey);
    final saved = storage.read<dynamic>(
      hasAppearance ? _appearanceKey : _brightnessKey,
    );
    final appearance = hasAppearance
        ? AppAppearance.values.firstWhere(
            (value) => value.name == saved,
            orElse: () => AppAppearance.dark,
          )
        : saved == 'light'
        ? AppAppearance.light
        : AppAppearance.dark;
    currentAppearance.value = appearance;
    if (!hasAppearance) {
      storage.write(_appearanceKey, appearance.name);
    }
    _updateBrightness();
  }

  /// 保存外观偏好并立即同步生效亮度与系统栏。
  static void setAppearance(AppAppearance appearance) {
    currentAppearance.value = appearance;
    GetStorage().write(_appearanceKey, appearance.name);
    _updateBrightness();
  }

  static void _updateBrightness() {
    currentBrightness.value = switch (currentAppearance.value) {
      AppAppearance.system =>
        WidgetsBinding.instance.platformDispatcher.platformBrightness,
      AppAppearance.light => Brightness.light,
      AppAppearance.dark => Brightness.dark,
    };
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

  /// 获取当前生效亮度对应的品牌配色。
  static AppColorScheme get currentColorScheme =>
      AppColorScheme.getScheme(currentBrightness.value);

  /// 获取外观名称。
  static String getAppearanceName(AppAppearance appearance) {
    return switch (appearance) {
      AppAppearance.system => '跟随系统',
      AppAppearance.light => '浅色',
      AppAppearance.dark => '深色',
    };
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

/// 通过框架观察者接收系统亮度变化，不覆盖框架的平台回调。
class _AppearanceObserver with WidgetsBindingObserver {
  @override
  void didChangePlatformBrightness() {
    if (ThemeManager.currentAppearance.value == AppAppearance.system) {
      ThemeManager._updateBrightness();
    }
  }
}
