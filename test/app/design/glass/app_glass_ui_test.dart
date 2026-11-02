import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/design/glass/app_glass_ui.dart';
import 'package:zhenhe/app/design/theme/theme_manager.dart';
import 'package:zhenhe/app/utils/app_util.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('只有 iOS 26 及以上使用原生玻璃', () {
    expect(
      AppUtil.isNativeLiquidGlassAvailableFor(TargetPlatform.iOS, 26),
      isTrue,
    );
    expect(
      AppUtil.isNativeLiquidGlassAvailableFor(TargetPlatform.iOS, 25),
      isFalse,
    );
    expect(
      AppUtil.isNativeLiquidGlassAvailableFor(TargetPlatform.iOS, 0),
      isFalse,
    );
    for (final platform in [
      TargetPlatform.android,
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
    ]) {
      expect(AppUtil.isNativeLiquidGlassAvailableFor(platform, 26), isFalse);
    }
  });

  test('深浅两种模式保留主色强调，并使用中性深色玻璃表面', () {
    final originalBrightness = ThemeManager.currentBrightness.value;
    addTearDown(() {
      ThemeManager.currentBrightness.value = originalBrightness;
    });

    for (final brightness in Brightness.values) {
      ThemeManager.currentBrightness.value = brightness;
      final data = AppGlassTheme.data;
      final variant = brightness == Brightness.dark ? data.dark : data.light;
      expect(data.brightness, brightness);
      expect(variant.quality, GlassQuality.standard);
      expect(variant.settings?.glassColor, AppGlassTheme.controlSurface);
      expect(variant.glowColors?.primary, AppColors.primary);
    }
  });
}
