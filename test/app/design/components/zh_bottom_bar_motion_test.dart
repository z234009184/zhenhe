import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/design/components/zh_bottom_bar.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';

const _items = [
  ZhNavItem(label: '影视', icon: Icons.movie_outlined, selectedIcon: Icons.movie),
  ZhNavItem(
    label: '短剧',
    icon: Icons.smartphone_outlined,
    selectedIcon: Icons.smartphone,
  ),
  ZhNavItem(label: '直播', icon: Icons.tv_outlined, selectedIcon: Icons.tv),
  ZhNavItem(
    label: '文音',
    icon: Icons.headphones_outlined,
    selectedIcon: Icons.headphones,
  ),
  ZhNavItem(
    label: '我的',
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
  ),
];

Widget _app({
  required ValueNotifier<int> selected,
  bool reduceMotion = false,
  List<ZhNavItem> items = _items,
  ZhColors colors = ZhColors.dark,
  double textScale = 1,
  ValueChanged<int>? onTap,
}) {
  return MaterialApp(
    theme: ThemeData(extensions: [colors]),
    home: MediaQuery(
      data: MediaQueryData(
        disableAnimations: reduceMotion,
        textScaler: TextScaler.linear(textScale),
      ),
      child: Scaffold(
        bottomNavigationBar: ValueListenableBuilder<int>(
          valueListenable: selected,
          builder: (_, index, _) => ZhBottomBar(
            items: items,
            currentIndex: index,
            onTap: onTap ?? (index) => selected.value = index,
          ),
        ),
      ),
    ),
  );
}

Finder _capsules() => find.byWidgetPredicate(
  (widget) =>
      widget is DecoratedBox &&
      widget.decoration is ShapeDecoration &&
      (widget.decoration as ShapeDecoration).shape is StadiumBorder,
);

void main() {
  testWidgets('选中胶囊经过中间位置，连续切换最终跟随最后一次选择', (tester) async {
    final selected = ValueNotifier(0);
    addTearDown(selected.dispose);
    await tester.pumpWidget(_app(selected: selected));
    expect(_capsules(), findsOneWidget);
    final start = tester.getCenter(_capsules()).dx;
    await tester.tap(find.text('我的'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final middle = tester.getCenter(_capsules()).dx;
    expect(middle, greaterThan(start));
    expect(middle, lessThan(tester.getCenter(find.text('我的')).dx));
    await tester.tap(find.text('短剧'));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(_capsules()).dx,
      closeTo(tester.getCenter(find.text('短剧')).dx, 0.1),
    );
    expect(selected.value, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('减少动态效果时图标不缩放位移，标签与选中语义仍同步', (tester) async {
    final selected = ValueNotifier(0);
    addTearDown(selected.dispose);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_app(selected: selected, reduceMotion: true));
    final before = tester.getRect(find.byIcon(Icons.person_outline));
    await tester.tap(find.text('我的'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));
    expect(tester.getRect(find.byIcon(Icons.person)), before);
    expect(
      tester.getSemantics(find.bySemanticsLabel('我的')),
      matchesSemantics(
        label: '我的',
        isButton: true,
        isSelected: true,
        isInMutuallyExclusiveGroup: true,
        hasTapAction: true,
        hasSelectedState: true,
        isFocusable: true,
        hasFocusAction: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('按下图标缩小，取消按压后恢复且不切换页面', (tester) async {
    final selected = ValueNotifier(0);
    addTearDown(selected.dispose);
    await tester.pumpWidget(_app(selected: selected));
    final icon = find.byIcon(Icons.person_outline);
    Rect paintedRect() =>
        Rect.fromPoints(tester.getTopLeft(icon), tester.getBottomRight(icon));
    final initial = paintedRect();
    final gesture = await tester.startGesture(tester.getCenter(icon));
    // 等待手势确认和反馈完成；避免等到 Tooltip 长按识别后取消点击。
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 150));
    expect(paintedRect().width, lessThan(initial.width));
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(paintedRect(), initial);
    expect(selected.value, 0);
  });

  for (final colors in [ZhColors.dark, ZhColors.light]) {
    testWidgets('窄屏大字体与五项切两项保持布局和命中区域（${colors.brightnessLabel}）', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final selected = ValueNotifier(4);
      addTearDown(selected.dispose);
      await tester.pumpWidget(
        _app(selected: selected, colors: colors, textScale: 2),
      );
      for (final item in _items) {
        final hit = find.ancestor(
          of: find.text(item.label),
          matching: find.byType(InkWell),
        );
        final size = tester.getSize(hit);
        expect(size.width, greaterThanOrEqualTo(44));
        expect(size.height, greaterThanOrEqualTo(44));
      }
      selected.value = 1;
      await tester.pumpWidget(
        _app(
          selected: selected,
          colors: colors,
          textScale: 2,
          items: [_items.first, _items.last],
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getCenter(_capsules()).dx,
        closeTo(tester.getCenter(find.text('我的')).dx, 0.1),
      );
      expect(tester.takeException(), isNull);
    });
  }
}

extension on ZhColors {
  String get brightnessLabel => identical(this, ZhColors.dark) ? '深色' : '浅色';
}
