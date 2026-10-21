import 'package:flutter/material.dart';
import '../colors/app_colors.dart';

/// 应用文字样式系统
class AppTextStyles {
  // 显示样式
  static TextStyle get displayLarge => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 32,
    fontWeight: FontWeight.bold,
    fontFamily: 'HarmonyOS_Sans',
    decoration: TextDecoration.none,
  );

  static TextStyle get displayMedium => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 28,
    fontWeight: FontWeight.bold,
    fontFamily: 'HarmonyOS_Sans',
    decoration: TextDecoration.none,
  );

  static TextStyle get displaySmall => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 24,
    fontWeight: FontWeight.bold,
    fontFamily: 'HarmonyOS_Sans',
    decoration: TextDecoration.none,
  );

  // 标题样式
  static TextStyle get headlineLarge => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 22,
    fontWeight: FontWeight.bold,
    fontFamily: 'HarmonyOS_Sans',
    decoration: TextDecoration.none,
  );

  static TextStyle get headlineMedium => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 20,
    fontWeight: FontWeight.bold,
    fontFamily: 'HarmonyOS_Sans',
    decoration: TextDecoration.none,
  );

  static TextStyle get headlineSmall => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 18,
    fontWeight: FontWeight.bold,
    fontFamily: 'HarmonyOS_Sans',
    decoration: TextDecoration.none,
  );

  // 正文样式
  static TextStyle get bodyLarge => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 16,
    fontWeight: FontWeight.normal,
    fontFamily: 'HarmonyOS_Sans',
    decoration: TextDecoration.none,
  );

  static TextStyle get bodyMedium => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 14,
    fontWeight: FontWeight.normal,
    fontFamily: 'HarmonyOS_Sans',
    decoration: TextDecoration.none,
  );

  static TextStyle get bodySmall => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 12,
    fontWeight: FontWeight.normal,
    fontFamily: 'HarmonyOS_Sans',
    decoration: TextDecoration.none,
  );

  // 标签样式
  static TextStyle get labelLarge => TextStyle(
    color: AppColors.textSecondary,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    fontFamily: 'HarmonyOS_Sans',
    decoration: TextDecoration.none,
  );

  static TextStyle get labelMedium => TextStyle(
    color: AppColors.textSecondary,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    fontFamily: 'HarmonyOS_Sans',
    decoration: TextDecoration.none,
  );

  static TextStyle get labelSmall => TextStyle(
    color: AppColors.textTertiary,
    fontSize: 10,
    fontWeight: FontWeight.w500,
    fontFamily: 'HarmonyOS_Sans',
    decoration: TextDecoration.none,
  );

  // 特殊样式
  static TextStyle get caption => TextStyle(
    color: AppColors.textTertiary,
    fontSize: 11,
    fontWeight: FontWeight.normal,
    fontFamily: 'HarmonyOS_Sans',
    decoration: TextDecoration.none,
  );

  static TextStyle get overline => TextStyle(
    color: AppColors.textTertiary,
    fontSize: 10,
    fontWeight: FontWeight.normal,
    fontFamily: 'HarmonyOS_Sans',
    decoration: TextDecoration.none,
  );
}
