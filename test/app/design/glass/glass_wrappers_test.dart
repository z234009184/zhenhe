import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/common/liquid_glass_widget.dart';
import 'package:zhenhe/app/design/components/zh_icon_button.dart';
import 'package:zhenhe/app/design/glass/app_glass_ui.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';

/// T28 验收：玻璃依赖移除后，项目自有封装保持对外行为并改由 Zh 组件实现。
Widget _wrap(Widget child) => MaterialApp(
  theme: ThemeData(extensions: const [ZhColors.dark]),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  test('pubspec 与 lib 不再依赖两个玻璃包', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec.contains('liquid_glass_widgets'), isFalse);
    expect(pubspec.contains('adaptive_platform_ui'), isFalse);
    for (final file
        in Directory('lib')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))) {
      final source = file.readAsStringSync();
      expect(
        source.contains('package:liquid_glass_widgets/') ||
            source.contains('package:adaptive_platform_ui/'),
        isFalse,
        reason: file.path,
      );
    }
  });

  testWidgets('导航按钮由 ZhIconButton 实现，保留点击、禁用与键盘操作', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _wrap(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            LiquidGlassButton(
              isNavigationAction: true,
              icon: Icons.search,
              semanticLabel: '搜索',
              onTap: () => taps++,
            ),
            const LiquidGlassButton(
              isNavigationAction: true,
              icon: Icons.share,
              semanticLabel: '分享',
            ),
          ],
        ),
      ),
    );
    expect(find.byType(ZhIconButton), findsNWidgets(2));
    expect(find.byTooltip('搜索'), findsOneWidget);
    final size = tester.getSize(find.byType(ZhIconButton).first);
    expect(size.width, greaterThanOrEqualTo(44));
    await tester.tap(find.byTooltip('搜索'));
    expect(taps, 1);
    await tester.tap(find.byTooltip('分享'), warnIfMissed: false);
    expect(tester.takeException(), isNull);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(taps, 2);
  });

  testWidgets('正文按钮显示文字并可点击', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _wrap(LiquidGlassButton(label: '正文按钮', onTap: () => taps++)),
    );
    await tester.tap(find.text('正文按钮'));
    expect(taps, 1);
  });

  testWidgets('返回按钮点击区不小于 44，边缘也可点击', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_wrap(AppGlassBackButton(onTap: () => taps++)));
    final rect = tester.getRect(find.byType(AppGlassBackButton));
    expect(rect.width, greaterThanOrEqualTo(44));
    expect(rect.height, greaterThanOrEqualTo(44));
    expect(find.byTooltip('返回'), findsOneWidget);
    await tester.tapAt(rect.topLeft + const Offset(3, 3));
    expect(taps, 1);
  });

  testWidgets('LiquidGlassBackButton 可返回上一页，根页面不显示', (tester) async {
    await tester.pumpWidget(
      GetMaterialApp(
        theme: ThemeData(extensions: const [ZhColors.dark]),
        home: Scaffold(
          body: Column(
            children: [
              const LiquidGlassBackButton(),
              TextButton(
                onPressed: () => Get.to(
                  () => const Scaffold(
                    body: Center(child: LiquidGlassBackButton()),
                  ),
                ),
                child: const Text('打开'),
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.byTooltip('返回'), findsNothing);
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('打开'), findsOneWidget);
  });

  testWidgets('开关回调与禁用态', (tester) async {
    bool? changed;
    await tester.pumpWidget(
      _wrap(LiquidGlassSwitch(value: false, onChanged: (v) => changed = v)),
    );
    await tester.tap(find.byType(LiquidGlassSwitch));
    await tester.pump();
    expect(changed, isTrue);

    changed = null;
    await tester.pumpWidget(
      _wrap(
        LiquidGlassSwitch(
          value: false,
          enabled: false,
          onChanged: (v) => changed = v,
        ),
      ),
    );
    await tester.tap(find.byType(LiquidGlassSwitch), warnIfMissed: false);
    await tester.pump();
    expect(changed, isNull);
  });

  testWidgets('分段控件回调选中索引', (tester) async {
    int? picked;
    await tester.pumpWidget(
      _wrap(
        AppGlassSegmentedControl(
          labels: const ['账号', '扫码'],
          selectedIndex: 0,
          onSelected: (i) => picked = i,
        ),
      ),
    );
    await tester.tap(find.text('扫码'));
    await tester.pump();
    expect(picked, 1);
  });
}
