import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/design/theme/theme_manager.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/modules/profile/widgets/profile_ambient_backdrop.dart';

/// T30 验收：我的页顶部背景为暖金到页面背景的静态渐变，不再使用 Lottie。
void main() {
  for (final brightness in Brightness.values) {
    testWidgets('${brightness.name} 顶部背景使用多彩令牌并保持静态', (tester) async {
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
      expect(
        hero.colors.first,
        Color.alphaBlend(c.amber.withValues(alpha: 0.2), c.bg),
      );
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
