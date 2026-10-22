import 'package:zhenhe/app/common/liquid_glass_widget.dart';
import 'package:zhenhe/app/design/glass/app_glass_side_navigation_rail.dart';
import 'package:zhenhe/app/design/glass/app_glass_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() {
  testWidgets('导航按钮保留禁用态及键盘操作，正文按钮不启用新玻璃', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              LiquidGlassButton(
                isNavigationAction: true,
                icon: Icons.refresh,
                semanticLabel: '刷新',
                onTap: () => taps++,
              ),
              const LiquidGlassButton(
                isNavigationAction: true,
                icon: Icons.delete,
                semanticLabel: '删除',
              ),
              LiquidGlassButton(label: '正文按钮', onTap: () {}),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(GlassButton), findsNWidgets(2));
    await tester.tap(find.byTooltip('删除'));
    expect(taps, 0);
    await tester.tap(find.byTooltip('刷新'));
    expect(taps, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(taps, 2);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
  });

  testWidgets('返回按钮缩小后外圈仍可点击', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(child: AppGlassBackButton(onTap: () => taps++)),
        ),
      ),
    );
    final target = find.byType(AppGlassButtonHitTarget);
    expect(tester.getSize(target), const Size(44, 44));
    expect(tester.getSize(find.byType(GlassButton)), const Size(36, 36));
    await tester.tapAt(tester.getTopLeft(target) + const Offset(1, 22));
    expect(taps, 1);
  });

  testWidgets('侧栏明暗切换时背景和未选中文字一起切换', (tester) async {
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: Scaffold(
            body: AppGlassSideNavigationRail(
              selectedIndex: 0,
              onSelected: (_) {},
              extended: true,
              reviewMode: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      final container = tester.widget<GlassContainer>(
        find.byType(GlassContainer),
      );
      expect(
        rail.unselectedLabelTextStyle!.color,
        brightness == Brightness.light
            ? Colors.black87
            : AppGlassTheme.controlMuted,
      );
      expect(
        container.settings?.glassColor,
        brightness == Brightness.light ? const Color(0x99FFFFFF) : null,
      );
      expect(tester.takeException(), isNull);
    }
  });
}
