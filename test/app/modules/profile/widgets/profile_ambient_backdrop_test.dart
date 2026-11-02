import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/design/theme/theme_manager.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/modules/profile/widgets/profile_ambient_backdrop.dart';

/// T30 验收：我的页顶部背景为品牌色到页面背景的渐变，不再使用 Lottie。
void main() {
  for (final brightness in Brightness.values) {
    testWidgets('${brightness.name} 顶部背景为品牌渐变', (tester) async {
      final original = ThemeManager.currentBrightness.value;
      addTearDown(() => ThemeManager.currentBrightness.value = original);
      ThemeManager.currentBrightness.value = brightness;
      final c = brightness == Brightness.dark ? ZhColors.dark : ZhColors.light;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness, extensions: [c]),
          home: const Scaffold(
            body: SizedBox(
              height: 260,
              child: ProfileAmbientBackdrop(hero: true),
            ),
          ),
        ),
      );
      await tester.pump();

      final gradients = tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .map((box) => box.decoration)
          .whereType<BoxDecoration>()
          .map((d) => d.gradient)
          .whereType<LinearGradient>()
          .toList();
      expect(gradients, isNotEmpty);
      final hero = gradients.first;
      expect(hero.colors.first.r, closeTo(c.brand.r, 0.01));
      expect(hero.colors.first.g, closeTo(c.brand.g, 0.01));
      expect(hero.colors.first.b, closeTo(c.brand.b, 0.01));
      expect(hero.colors.last, c.bg);
      expect(
        find.byWidgetPredicate(
          (w) => w.runtimeType.toString().contains('Lottie'),
        ),
        findsNothing,
      );
      expect(tester.hasRunningAnimations, isFalse);
    });
  }
}
