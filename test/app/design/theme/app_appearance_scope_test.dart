import 'package:zhenhe/app/design/theme/app_appearance_scope.dart';
import 'package:zhenhe/app/design/theme/theme.dart';
import 'package:zhenhe/app/design/theme/theme_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Brightness originalBrightness;
  late AppThemeMode originalTheme;

  setUp(() {
    originalBrightness = ThemeManager.currentBrightness.value;
    originalTheme = ThemeManager.currentTheme.value;
  });

  tearDown(() {
    ThemeManager.currentBrightness.value = originalBrightness;
    ThemeManager.currentTheme.value = originalTheme;
  });

  testWidgets('应用外观覆盖系统外观并支持运行时切换', (tester) async {
    var appBrightness = Brightness.dark;
    late StateSetter updateAppearance;

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(platformBrightness: Brightness.light),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: StatefulBuilder(
            builder: (context, setState) {
              updateAppearance = setState;
              return AppAppearanceScope(
                brightness: appBrightness,
                systemUiOverlayStyle: const SystemUiOverlayStyle(),
                child: Builder(
                  builder: (context) =>
                      Text(MediaQuery.platformBrightnessOf(context).name),
                ),
              );
            },
          ),
        ),
      ),
    );

    expect(find.text('dark'), findsOneWidget);

    updateAppearance(() {
      appBrightness = Brightness.light;
    });
    await tester.pump();

    expect(find.text('light'), findsOneWidget);
  });

  testWidgets('系统黑夜时应用白天外观仍保持白天', (tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(platformBrightness: Brightness.dark),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: AppAppearanceScope(
            brightness: Brightness.light,
            systemUiOverlayStyle: const SystemUiOverlayStyle(),
            child: Builder(
              builder: (context) =>
                  Text(MediaQuery.platformBrightnessOf(context).name),
            ),
          ),
        ),
      ),
    );

    expect(find.text('light'), findsOneWidget);
  });

  test('Cupertino 主题显式使用应用亮度', () {
    ThemeManager.currentBrightness.value = Brightness.dark;
    expect(AppTheme.cupertinoTheme().brightness, Brightness.dark);

    ThemeManager.currentBrightness.value = Brightness.light;
    expect(AppTheme.cupertinoTheme().brightness, Brightness.light);
  });

  testWidgets('Material AppBar 从全局主题继承应用状态栏样式', (tester) async {
    ThemeManager.currentTheme.value = AppThemeMode.dark;
    ThemeManager.currentBrightness.value = Brightness.light;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme(),
        home: Scaffold(appBar: AppBar(title: const Text('标题'))),
      ),
    );

    final regionFinder = find.descendant(
      of: find.byType(AppBar),
      matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
    );
    final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
      regionFinder,
    );

    expect(region.value.statusBarIconBrightness, Brightness.dark);
    expect(region.value.statusBarBrightness, Brightness.light);
  });

  test('深色背景可强制白色状态栏前景且保留 App 导航栏配置', () {
    ThemeManager.currentTheme.value = AppThemeMode.dark;
    ThemeManager.currentBrightness.value = Brightness.light;

    final style = ThemeManager.systemUiOverlayStyleWithStatusBarForeground(
      Brightness.light,
    );

    expect(style.statusBarIconBrightness, Brightness.light);
    expect(style.statusBarBrightness, Brightness.dark);
    expect(style.systemNavigationBarColor, const Color(0xFFF0F0F0));
    expect(style.systemNavigationBarIconBrightness, Brightness.dark);
    expect(style.systemNavigationBarContrastEnforced, isFalse);
  });

  test('黑夜模式生成完整的深色系统栏样式', () {
    ThemeManager.currentTheme.value = AppThemeMode.dark;
    ThemeManager.currentBrightness.value = Brightness.dark;

    final style = ThemeManager.systemUiOverlayStyle;
    final appBarStyle = AppTheme.theme().appBarTheme.systemOverlayStyle;

    expect(style.statusBarColor, Colors.transparent);
    expect(style.statusBarIconBrightness, Brightness.light);
    expect(style.statusBarBrightness, Brightness.dark);
    expect(style.systemNavigationBarColor, const Color(0xFF111111));
    expect(style.systemNavigationBarDividerColor, Colors.transparent);
    expect(style.systemNavigationBarIconBrightness, Brightness.light);
    expect(style.systemNavigationBarContrastEnforced, isFalse);
    expect(style.systemStatusBarContrastEnforced, isFalse);
    expect(appBarStyle, style);
  });

  test('白天模式生成完整的浅色系统栏样式', () {
    ThemeManager.currentTheme.value = AppThemeMode.dark;
    ThemeManager.currentBrightness.value = Brightness.light;

    final style = ThemeManager.systemUiOverlayStyle;
    final appBarStyle = AppTheme.theme().appBarTheme.systemOverlayStyle;

    expect(style.statusBarColor, Colors.transparent);
    expect(style.statusBarIconBrightness, Brightness.dark);
    expect(style.statusBarBrightness, Brightness.light);
    expect(style.systemNavigationBarColor, const Color(0xFFF0F0F0));
    expect(style.systemNavigationBarDividerColor, Colors.transparent);
    expect(style.systemNavigationBarIconBrightness, Brightness.dark);
    expect(style.systemNavigationBarContrastEnforced, isFalse);
    expect(style.systemStatusBarContrastEnforced, isFalse);
    expect(appBarStyle, style);
  });
}
