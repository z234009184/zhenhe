import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';
import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/design/theme/theme_manager.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';

/// T14 验收：外观三选一、旧设置迁移、跟随系统与配色映射。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  final tempPath = Directory.systemTemp
      .createTempSync('zhenhe_theme_manager_test')
      .path;

  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          return tempPath;
        });
    await GetStorage.init();
  });

  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
  });

  setUp(() async {
    await GetStorage().erase();
  });

  tearDown(() async {
    await GetStorage().erase();
    TestWidgetsFlutterBinding.instance.platformDispatcher
        .clearPlatformBrightnessTestValue();
  });

  test('新用户默认深色', () {
    ThemeManager.init();
    expect(ThemeManager.currentAppearance.value, AppAppearance.dark);
    expect(ThemeManager.currentBrightness.value, Brightness.dark);
    expect(GetStorage().read('appearance_mode'), 'dark');
  });

  test('旧键 selected_brightness=light 迁移为浅色并写入新键', () {
    GetStorage().write('selected_brightness', 'light');
    ThemeManager.init();
    expect(ThemeManager.currentAppearance.value, AppAppearance.light);
    expect(ThemeManager.currentBrightness.value, Brightness.light);
    expect(GetStorage().read('appearance_mode'), 'light');
  });

  test('旧键 selected_brightness=dark 迁移为深色', () {
    GetStorage().write('selected_brightness', 'dark');
    ThemeManager.init();
    expect(ThemeManager.currentAppearance.value, AppAppearance.dark);
    expect(GetStorage().read('appearance_mode'), 'dark');
  });

  test('新键优先于旧键', () {
    GetStorage().write('selected_brightness', 'dark');
    GetStorage().write('appearance_mode', 'light');
    ThemeManager.init();
    expect(ThemeManager.currentAppearance.value, AppAppearance.light);
  });

  test('旧键只读不删', () {
    GetStorage().write('selected_theme', 'purple');
    GetStorage().write('selected_brightness', 'light');
    ThemeManager.init();
    expect(GetStorage().read('selected_theme'), 'purple');
    expect(GetStorage().read('selected_brightness'), 'light');
  });

  test('无法识别的存储值回落为深色', () {
    GetStorage().write('appearance_mode', 'sepia');
    ThemeManager.init();
    expect(ThemeManager.currentAppearance.value, AppAppearance.dark);
    expect(ThemeManager.currentBrightness.value, Brightness.dark);
  });

  test('setAppearance 持久化并更新生效亮度', () {
    ThemeManager.init();
    ThemeManager.setAppearance(AppAppearance.light);
    expect(GetStorage().read('appearance_mode'), 'light');
    expect(ThemeManager.currentBrightness.value, Brightness.light);

    ThemeManager.init();
    expect(ThemeManager.currentAppearance.value, AppAppearance.light);
  });

  testWidgets('跟随系统随平台亮度即时变化', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    ThemeManager.init();
    ThemeManager.setAppearance(AppAppearance.system);
    expect(GetStorage().read('appearance_mode'), 'system');
    expect(ThemeManager.currentBrightness.value, Brightness.light);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pump();
    expect(ThemeManager.currentBrightness.value, Brightness.dark);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pump();
    expect(ThemeManager.currentBrightness.value, Brightness.light);
  });

  testWidgets('非跟随系统时忽略平台亮度变化', (tester) async {
    ThemeManager.init();
    ThemeManager.setAppearance(AppAppearance.dark);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pump();
    expect(ThemeManager.currentBrightness.value, Brightness.dark);
  });

  test('外观名称', () {
    expect(ThemeManager.getAppearanceName(AppAppearance.system), '跟随系统');
    expect(ThemeManager.getAppearanceName(AppAppearance.light), '浅色');
    expect(ThemeManager.getAppearanceName(AppAppearance.dark), '深色');
  });

  for (final entry in {
    AppAppearance.dark: ZhColors.dark,
    AppAppearance.light: ZhColors.light,
  }.entries) {
    test('AppColors 映射到 ZhColors：${entry.key.name}', () {
      ThemeManager.init();
      ThemeManager.setAppearance(entry.key);
      final z = entry.value;
      expect(AppColors.primary, z.brand);
      expect(AppColors.secondary, z.brand);
      expect(AppColors.background, z.bg);
      expect(AppColors.cardBackground, z.surface);
      expect(AppColors.surface, z.elevated);
      expect(AppColors.textPrimary, z.textPrimary);
      expect(AppColors.textSecondary, z.textSecondary);
      expect(AppColors.textTertiary, z.textTertiary);
      expect(AppColors.success, z.success);
      expect(AppColors.error, z.error);
      expect(AppColors.warning, z.warning);
      expect(AppColors.divider, z.divider);
      expect(AppColors.mask, z.scrim);
    });
  }
}
