import 'package:zhenhe/app/design/theme/theme_manager.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../colors/color_font.dart';
import '../tokens/zh_colors.dart';

class AppTheme {
  static CupertinoThemeData cupertinoTheme() {
    return CupertinoThemeData(
      brightness: ThemeManager.currentBrightness.value,
      scaffoldBackgroundColor: AppColors.background,
      primaryColor: AppColors.primary,
      barBackgroundColor: AppColors.background,
      textTheme: CupertinoTextThemeData(
        primaryColor: AppColors.textPrimary,
        textStyle: TextStyle(decoration: TextDecoration.none),
      ),
    );
  }

  static ThemeData theme() {
    return ThemeData(
      extensions: [
        ThemeManager.currentBrightness.value == Brightness.dark
            ? ZhColors.dark
            : ZhColors.light,
      ],
      cupertinoOverrideTheme: cupertinoTheme(),
      fontFamily: 'HarmonyOS_Sans',
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
          TargetPlatform.iOS: ZoomPageTransitionsBuilder(),
        },
      ),
      colorScheme: ColorScheme(
        brightness: ThemeManager.currentBrightness.value,
        primary: AppColors.primary,
        onPrimary: AppColors.textPrimary,
        secondary: AppColors.secondary,
        onSecondary: AppColors.textPrimary,
        error: AppColors.error,
        onError: AppColors.textPrimary,
        surface: AppColors.surface,
        onSurface: AppColors.textPrimary,
      ),
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      primaryColor: AppColors.primary,
      primaryColorDark: AppColors.primary,
      primaryColorLight: AppColors.primary,
      splashFactory: const NoSplashFactory(),
      scaffoldBackgroundColor: AppColors.background,
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: AppColors.primary,
        selectedItemColor: AppColors.textPrimary,
        selectedLabelStyle: AppTextStyle.xiBodyLarge,
        unselectedLabelStyle: AppTextStyle.xiBodyLarge.copyWith(
          color: AppColors.textSecondary,
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: AppColors.background,
        indicatorColor: AppColors.cardBackground,
        selectedIconTheme: IconThemeData(color: AppColors.textPrimary),
        selectedLabelTextStyle: AppTextStyle.xiBodyLarge,
        unselectedLabelTextStyle: AppTextStyle.xiBodyLarge.copyWith(
          color: AppColors.textSecondary,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        systemOverlayStyle: ThemeManager.systemUiOverlayStyle,
        titleTextStyle: AppTextStyle.headlineSmall,
        elevation: 0,
        centerTitle: true,
        toolbarHeight: 44,
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          splashFactory: const NoSplashFactory(),
          textStyle: AppTextStyle.headlineSmall,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          minimumSize: Size.zero,
          side: BorderSide(width: 1, color: AppColors.textPrimary),
          foregroundColor: AppColors.textPrimary,
        ),
      ),
      tabBarTheme: TabBarThemeData(labelColor: AppColors.textPrimary),
      textTheme: TextTheme(
        displayLarge: AppTextStyle.displayLarge,
        displayMedium: AppTextStyle.displayMedium,
        displaySmall: AppTextStyle.displaySmall,
        headlineLarge: AppTextStyle.headlineLarge,
        headlineMedium: AppTextStyle.headlineMedium,
        headlineSmall: AppTextStyle.headlineSmall,
        bodyLarge: AppTextStyle.bodyLarge,
        bodyMedium: AppTextStyle.bodyMedium,
        bodySmall: AppTextStyle.bodySmall,
        labelLarge: AppTextStyle.labelLarge,
        titleLarge: AppTextStyle.headlineLarge,
        titleMedium: AppTextStyle.headlineMedium,
        titleSmall: AppTextStyle.headlineSmall,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: AppColors.textPrimary,
        textColor: AppColors.textPrimary,
        minVerticalPadding: 0,
      ),
      iconTheme: IconThemeData(color: AppColors.textPrimary),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.primary),
      ),
      buttonTheme: ButtonThemeData(minWidth: 20),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        linearMinHeight: 8,
        year2023: false,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.background,
        titleTextStyle: AppTextStyle.headlineMedium,
        contentTextStyle: AppTextStyle.bodyLarge,
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }
}

class NoSplashFactory extends InteractiveInkFeatureFactory {
  const NoSplashFactory();

  @override
  InteractiveInkFeature create({
    required MaterialInkController controller,
    required RenderBox referenceBox,
    required Offset position,
    required Color color,
    required TextDirection textDirection,
    bool containedInkWell = false,
    RectCallback? rectCallback,
    BorderRadius? borderRadius,
    ShapeBorder? customBorder,
    double? radius,
    VoidCallback? onRemoved,
  }) {
    return NoSplash(
      controller: controller,
      referenceBox: referenceBox,
      color: color,
      onRemoved: onRemoved,
    );
  }
}

/// 不显示水波纹效果
class NoSplash extends InteractiveInkFeature {
  NoSplash({
    required MaterialInkController controller,
    required super.referenceBox,
    required super.color,
    super.onRemoved,
  }) : super(controller: controller) {
    controller.addInkFeature(this);
  }

  @override
  void paintFeature(Canvas canvas, Matrix4 transform) {}
}
