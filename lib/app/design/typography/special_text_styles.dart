import 'package:flutter/material.dart';
import '../colors/app_colors.dart';

/// 特殊字体样式
class SpecialTextStyles {
  // 系统字体样式
  static TextStyle get xiDisplayLarge => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 32,
    fontWeight: FontWeight.normal,
    decoration: TextDecoration.none,
  );

  static TextStyle get xiHeadlineLarge => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 22,
    fontWeight: FontWeight.normal,
    decoration: TextDecoration.none,
  );

  static TextStyle get xiHeadlineMedium => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 20,
    fontWeight: FontWeight.normal,
    decoration: TextDecoration.none,
  );

  static TextStyle get xiHeadlineSmall => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 18,
    fontWeight: FontWeight.normal,
    decoration: TextDecoration.none,
  );

  static TextStyle get xiBodyLarge => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 16,
    fontWeight: FontWeight.normal,
    decoration: TextDecoration.none,
  );

  static TextStyle get xiBodyMedium => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 14,
    fontWeight: FontWeight.normal,
    decoration: TextDecoration.none,
  );

  static TextStyle get xiBodySmall => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 12,
    fontWeight: FontWeight.normal,
    decoration: TextDecoration.none,
  );

  // 系统等宽数字样式
  static TextStyle get dinDisplayLarge => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 32,
    fontFeatures: const [FontFeature.tabularFigures()],
    fontWeight: FontWeight.bold,
    decoration: TextDecoration.none,
  );

  static TextStyle get dinHeadlineLarge => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 22,
    fontFeatures: const [FontFeature.tabularFigures()],
    fontWeight: FontWeight.bold,
    decoration: TextDecoration.none,
  );

  static TextStyle get dinHeadlineMedium => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 20,
    fontFeatures: const [FontFeature.tabularFigures()],
    fontWeight: FontWeight.bold,
    decoration: TextDecoration.none,
  );

  static TextStyle get dinHeadlineSmall => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 18,
    fontFeatures: const [FontFeature.tabularFigures()],
    fontWeight: FontWeight.bold,
    decoration: TextDecoration.none,
  );

  static TextStyle get dinBodyLarge => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 16,
    fontFeatures: const [FontFeature.tabularFigures()],
    fontWeight: FontWeight.bold,
    decoration: TextDecoration.none,
  );

  static TextStyle get dinBodyMedium => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 14,
    fontFeatures: const [FontFeature.tabularFigures()],
    fontWeight: FontWeight.bold,
    decoration: TextDecoration.none,
  );

  static TextStyle get dinBodySmall => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 12,
    fontFeatures: const [FontFeature.tabularFigures()],
    fontWeight: FontWeight.bold,
    decoration: TextDecoration.none,
  );

  // 中等字重的系统等宽数字样式
  static TextStyle get dinMediumBodyLarge => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 16,
    fontFeatures: const [FontFeature.tabularFigures()],
    fontWeight: FontWeight.w500,
    decoration: TextDecoration.none,
  );

  static TextStyle get dinMediumBodyMedium => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 14,
    fontFeatures: const [FontFeature.tabularFigures()],
    fontWeight: FontWeight.w500,
    decoration: TextDecoration.none,
  );

  static TextStyle get dinMediumBodySmall => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 12,
    fontFeatures: const [FontFeature.tabularFigures()],
    fontWeight: FontWeight.w500,
    decoration: TextDecoration.none,
  );
}
