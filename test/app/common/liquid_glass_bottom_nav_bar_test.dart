import 'package:zhenhe/app/common/liquid_glass_bottom_nav_bar.dart';
import 'package:zhenhe/app/common/widgets/liquid_glass_tab_bar.dart';
import 'package:zhenhe/app/design/glass/app_glass_side_navigation_rail.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('三个入口共用一条玻璃轨道并显示选中透镜', (tester) async {
    final tapped = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: LiquidGlassBottomNavBar(
            items: [
              TabItem(label: '首页', icon: Icons.home),
              TabItem(label: '电视', icon: Icons.tv),
              TabItem(label: '我的', icon: Icons.person),
            ],
            currentIndex: 0,
            onTap: tapped.add,
          ),
        ),
      ),
    );

    final glassBar = tester.widget<GlassTabBar>(find.byType(GlassTabBar));
    expect(glassBar.tabs.length, 3);
    expect(glassBar.showIndicator, isTrue);
    await tester.tap(find.text('电视').first);
    expect(tapped, [1]);
    await tester.tap(find.text('我的').last);
    expect(tapped, [1, 2]);
  });

  testWidgets('审核模式仅保留工具与我的，键盘可聚焦入口', (tester) async {
    final tapped = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: LiquidGlassBottomNavBar(
            items: [
              TabItem(label: '工具', icon: Icons.movie),
              TabItem(label: '我的', icon: Icons.person),
            ],
            currentIndex: 1,
            onTap: tapped.add,
          ),
        ),
      ),
    );

    expect(find.text('首页'), findsNothing);
    expect(find.text('电视'), findsNothing);
    final glassBar = tester.widget<GlassTabBar>(find.byType(GlassTabBar));
    expect(glassBar.tabs.length, 2);
    expect(glassBar.selectedIndex, 1);
    await tester.tap(find.text('工具').first);
    expect(tapped, [0]);
    await tester.tap(find.text('我的').last);
    expect(tapped, [0, 1]);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    expect(FocusManager.instance.primaryFocus, isNotNull);
  });

  testWidgets('宽屏侧栏按原有索引切换并支持键盘焦点', (tester) async {
    final tapped = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              AppGlassSideNavigationRail(
                selectedIndex: 0,
                onSelected: tapped.add,
                extended: true,
                reviewMode: false,
              ),
              const Expanded(child: SizedBox()),
            ],
          ),
        ),
      ),
    );
    // 默认入口为新的五个一级 Tab：影视、短剧、直播、文音、我的。
    await tester.tap(find.text('直播'));
    expect(tapped, [2]);
    expect(find.text('短剧'), findsOneWidget);
    await tester.tap(find.text('我的'));
    expect(tapped, [2, 4]);
    expect(find.byType(Focus), findsWidgets);
  });
}
