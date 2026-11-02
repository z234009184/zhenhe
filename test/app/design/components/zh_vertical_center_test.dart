import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/design/components/zh_bottom_bar.dart';
import 'package:zhenhe/app/design/components/zh_button.dart';
import 'package:zhenhe/app/design/components/zh_chip.dart';
import 'package:zhenhe/app/design/components/zh_list_tile.dart';
import 'package:zhenhe/app/design/components/zh_segmented.dart';
import 'package:zhenhe/app/design/components/zh_side_rail.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/tokens/zh_typography.dart';

/// 文字在可点击区域内垂直居中（误差不超过 1 像素），并采用上下均分的行距。
Widget _wrap(Widget child) => MaterialApp(
  theme: ThemeData(extensions: const [ZhColors.dark]),
  home: Scaffold(body: Center(child: child)),
);

void _expectCentered(WidgetTester tester, Finder box, String text) {
  final textFinder = find.descendant(of: box, matching: find.text(text));
  // 文字框不得被最小高度拉伸，否则字形会画在框顶部而显得偏上。
  final paragraph = tester.renderObject<RenderParagraph>(textFinder);
  expect(
    paragraph.size.height,
    closeTo(paragraph.getMaxIntrinsicHeight(paragraph.size.width), 0.5),
    reason: '「$text」文字框被拉伸',
  );
  final outer = tester.getRect(box);
  final inner = tester.getRect(textFinder);
  expect(
    (inner.center.dy - outer.center.dy).abs(),
    lessThanOrEqualTo(1),
    reason: '「$text」中心 ${inner.center.dy}，容器中心 ${outer.center.dy}',
  );
}

void main() {
  test('所有字号采用上下均分的行距', () {
    const c = ZhColors.dark;
    for (final style in [
      ZhTypography.display(c),
      ZhTypography.title(c),
      ZhTypography.headline(c),
      ZhTypography.body(c),
      ZhTypography.callout(c),
      ZhTypography.caption(c),
    ]) {
      expect(style.leadingDistribution, TextLeadingDistribution.even);
    }
  });

  testWidgets('分段控件文字垂直居中', (tester) async {
    await tester.pumpWidget(
      _wrap(
        ZhSegmented<int>(
          segments: const [(0, '账号登录'), (1, '扫码登录')],
          selected: 0,
          onChanged: (_) {},
        ),
      ),
    );
    for (final label in ['账号登录', '扫码登录']) {
      final segment = find.ancestor(
        of: find.text(label),
        matching: find.byType(InkWell),
      );
      _expectCentered(tester, segment.first, label);
    }
  });

  testWidgets('标签文字垂直居中', (tester) async {
    await tester.pumpWidget(
      _wrap(ZhChip(label: '发现', selected: true, onTap: () {})),
    );
    _expectCentered(tester, find.byType(ZhChip), '发现');
  });

  testWidgets('按钮文字垂直居中', (tester) async {
    await tester.pumpWidget(_wrap(ZhButton(label: '登录', onPressed: () {})));
    _expectCentered(tester, find.byType(ZhButton), '登录');
  });

  testWidgets('列表行单行标题垂直居中', (tester) async {
    await tester.pumpWidget(_wrap(ZhListTile(title: '清除缓存', onTap: () {})));
    _expectCentered(tester, find.byType(ZhListTile), '清除缓存');
  });

  testWidgets('展开侧栏文字垂直居中', (tester) async {
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          height: 400,
          child: ZhSideRail(
            items: const [
              ZhNavItem(
                label: '影视',
                icon: Icons.movie_outlined,
                selectedIcon: Icons.movie,
              ),
            ],
            currentIndex: 0,
            extended: true,
            onTap: (_) {},
          ),
        ),
      ),
    );
    final item = find.ancestor(
      of: find.text('影视'),
      matching: find.byType(InkWell),
    );
    _expectCentered(tester, item.first, '影视');
  });

  testWidgets('底栏图标与文字整体垂直居中', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: const [ZhColors.dark]),
        home: Scaffold(
          bottomNavigationBar: ZhBottomBar(
            items: const [
              ZhNavItem(
                label: '影视',
                icon: Icons.movie_outlined,
                selectedIcon: Icons.movie,
              ),
              ZhNavItem(
                label: '我的',
                icon: Icons.person_outline,
                selectedIcon: Icons.person,
              ),
            ],
            currentIndex: 0,
            onTap: (_) {},
          ),
        ),
      ),
    );
    final item = find
        .ancestor(of: find.text('影视'), matching: find.byType(InkWell))
        .first;
    final outer = tester.getRect(item);
    final icon = tester.getRect(find.byIcon(Icons.movie));
    final label = tester.getRect(find.text('影视'));
    final contentCenter = (icon.top + label.bottom) / 2;
    expect((contentCenter - outer.center.dy).abs(), lessThanOrEqualTo(1));
  });
}
