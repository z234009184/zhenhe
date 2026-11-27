import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/design/theme/theme.dart';
import 'package:zhenhe/app/design/theme/theme_manager.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/tokens/zh_metrics.dart';
import 'package:zhenhe/app/design/tokens/zh_typography.dart';

/// T13 验收：令牌值、对比度与字号以 docs/design/zhenhe_design.md §2 为准。
double _luminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  group('ZhColors 色值与规范一致', () {
    test('深色', () {
      const c = ZhColors.dark;
      expect(c.bg, const Color(0xFF141820));
      expect(c.surface, const Color(0xFF1E2430));
      expect(c.elevated, const Color(0xFF293141));
      expect(c.brand, const Color(0xFFC4DC82));
      expect(c.onBrand, const Color(0xFF141820));
      expect(c.textPrimary, const Color(0xFFF3F5FA));
      expect(c.textSecondary, const Color(0xFFC0C7D4));
      expect(c.textTertiary, const Color(0xFF9CA7BB));
      expect(c.divider, const Color(0x14FFFFFF));
      expect(c.success, const Color(0xFF3DD68C));
      expect(c.warning, const Color(0xFFF5B544));
      expect(c.error, const Color(0xFFFF5C6C));
      expect(c.scrim, const Color(0x99000000));
    });

    test('浅色', () {
      const c = ZhColors.light;
      expect(c.bg, const Color(0xFFF4F6FB));
      expect(c.surface, const Color(0xFFFFFFFF));
      expect(c.elevated, const Color(0xFFE8EDF5));
      expect(c.brand, const Color(0xFF47651C));
      expect(c.onBrand, const Color(0xFFFFFFFF));
      expect(c.textPrimary, const Color(0xFF1D293B));
      expect(c.textSecondary, const Color(0xFF526078));
      expect(c.textTertiary, const Color(0xFF69788E));
      expect(c.divider, const Color(0x14000000));
      expect(c.success, const Color(0xFF0A7F4C));
      expect(c.warning, const Color(0xFF9A600A));
      expect(c.error, const Color(0xFFD02A38));
      expect(c.scrim, const Color(0x66000000));
    });
  });

  group('对比度满足规范 §2.1', () {
    for (final entry in {'深色': ZhColors.dark, '浅色': ZhColors.light}.entries) {
      test(entry.key, () {
        final c = entry.value;
        final layers = {
          'bg': c.bg,
          'surface': c.surface,
          'elevated': c.elevated,
        };
        for (final layer in layers.entries) {
          void atLeast(String name, Color fg, double min) {
            final ratio = _contrast(fg, layer.value);
            expect(
              ratio,
              greaterThanOrEqualTo(min),
              reason:
                  '${entry.key} $name 相对 ${layer.key} 为 ${ratio.toStringAsFixed(2)}',
            );
          }

          atLeast('textPrimary', c.textPrimary, 4.5);
          atLeast('textSecondary', c.textSecondary, 4.5);
          atLeast('textTertiary', c.textTertiary, 3.0);
          atLeast('brand', c.brand, 3.0);
          atLeast('coin', c.coin, 4.5);
          for (final accent in [c.coral, c.blue, c.violet, c.teal, c.amber]) {
            atLeast('内容强调色', accent, 4.5);
            expect(_contrast(c.onBrand, accent), greaterThanOrEqualTo(4.5));
          }
          final semanticMin = layer.key == 'surface' ? 4.5 : 3.0;
          atLeast('success', c.success, semanticMin);
          atLeast('warning', c.warning, semanticMin);
          atLeast('error', c.error, semanticMin);
        }
        expect(_contrast(c.onBrand, c.brand), greaterThanOrEqualTo(4.5));
      });
    }
  });

  group('ZhColors ThemeExtension', () {
    test('lerp 两端', () {
      expect(ZhColors.dark.lerp(ZhColors.light, 0), ZhColors.dark);
      expect(ZhColors.dark.lerp(ZhColors.light, 1), ZhColors.light);
    });

    test('多彩令牌在主题过渡与副本中保留', () {
      final dark = ZhColors.dark;
      final light = ZhColors.light;
      final blended = dark.lerp(light, 0.5);
      final copy = dark.copyWith(bg: light.bg);
      expect(copy.violet, dark.violet);
      expect(copy.teal, dark.teal);
      for (final triple in [
        (blended.coral, dark.coral, light.coral),
        (blended.blue, dark.blue, light.blue),
        (blended.violet, dark.violet, light.violet),
        (blended.teal, dark.teal, light.teal),
        (blended.amber, dark.amber, light.amber),
      ]) {
        expect(triple.$1, Color.lerp(triple.$2, triple.$3, 0.5));
      }
    });

    test('copyWith 只替换指定字段', () {
      final c = ZhColors.dark.copyWith(brand: const Color(0xFF000001));
      expect(c.brand, const Color(0xFF000001));
      expect(c.bg, ZhColors.dark.bg);
      expect(c.textPrimary, ZhColors.dark.textPrimary);
    });

    for (final brightness in Brightness.values) {
      testWidgets('of 在无扩展时按亮度回落：${brightness.name}', (tester) async {
        late ZhColors resolved;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: Builder(
              builder: (context) {
                resolved = ZhColors.of(context);
                return const SizedBox();
              },
            ),
          ),
        );
        expect(
          resolved,
          brightness == Brightness.dark ? ZhColors.dark : ZhColors.light,
        );
      });
    }

    for (final brightness in Brightness.values) {
      test('AppTheme 注册当前亮度的 ZhColors：${brightness.name}', () {
        final original = ThemeManager.currentBrightness.value;
        addTearDown(() => ThemeManager.currentBrightness.value = original);
        ThemeManager.currentBrightness.value = brightness;
        expect(
          AppTheme.theme().extension<ZhColors>(),
          brightness == Brightness.dark ? ZhColors.dark : ZhColors.light,
        );
      });

      test('Material 品牌色上的前景符合主题对比度：${brightness.name}', () {
        final original = ThemeManager.currentBrightness.value;
        addTearDown(() => ThemeManager.currentBrightness.value = original);
        ThemeManager.currentBrightness.value = brightness;
        final scheme = AppTheme.theme().colorScheme;
        expect(scheme.secondary, isNot(scheme.primary));
        expect(
          _contrast(scheme.onPrimary, scheme.primary),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrast(scheme.onSecondary, scheme.secondary),
          greaterThanOrEqualTo(4.5),
        );
      });
    }
  });

  group('ZhTypography', () {
    test('字号、字重、行高与颜色', () {
      const c = ZhColors.dark;
      final expected = <String, (TextStyle, double, FontWeight, double, Color)>{
        'display': (
          ZhTypography.display(c),
          28,
          FontWeight.w600,
          1.3,
          c.textPrimary,
        ),
        'title': (
          ZhTypography.title(c),
          20,
          FontWeight.w600,
          1.3,
          c.textPrimary,
        ),
        'headline': (
          ZhTypography.headline(c),
          17,
          FontWeight.w600,
          1.3,
          c.textPrimary,
        ),
        'body': (ZhTypography.body(c), 15, FontWeight.w400, 1.5, c.textPrimary),
        'callout': (
          ZhTypography.callout(c),
          13,
          FontWeight.w400,
          1.5,
          c.textSecondary,
        ),
        'caption': (
          ZhTypography.caption(c),
          12,
          FontWeight.w400,
          1.5,
          c.textSecondary,
        ),
      };
      for (final e in expected.entries) {
        final (style, size, weight, height, color) = e.value;
        expect(style.fontSize, size, reason: '${e.key} 字号');
        expect(style.fontWeight, weight, reason: '${e.key} 字重');
        expect(style.height, height, reason: '${e.key} 行高');
        expect(style.color, color, reason: '${e.key} 颜色');
      }
    });
  });

  group('尺寸与动效常量', () {
    test('间距、圆角、尺寸', () {
      expect(
        [
          ZhSpace.xs,
          ZhSpace.sm,
          ZhSpace.md,
          ZhSpace.lg,
          ZhSpace.xl,
          ZhSpace.xxl,
        ],
        [4.0, 8.0, 12.0, 16.0, 24.0, 32.0],
      );
      expect(ZhSpace.pagePhone, 16.0);
      expect(ZhSpace.pageWide, 24.0);
      expect(
        [ZhRadius.poster, ZhRadius.card, ZhRadius.sheet],
        [8.0, 12.0, 16.0],
      );
      expect(ZhSize.minTap, 44.0);
      expect(ZhSize.button, 48.0);
      expect(ZhSize.input, 48.0);
      expect(ZhSize.navBar, 64.0);
      expect(ZhSize.formMaxWidth, 480.0);
      expect(ZhSize.contentMaxWidth, 1200.0);
    });

    test('动效与模糊', () {
      expect(ZhMotion.fast, const Duration(milliseconds: 150));
      expect(ZhMotion.normal, const Duration(milliseconds: 250));
      expect(ZhMotion.curve, Curves.easeOut);
      expect(ZhBlur.sigma, 20.0);
      expect(ZhBlur.overlayOpacity, 0.8);
    });
  });
}
