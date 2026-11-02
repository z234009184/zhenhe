import 'package:flutter/material.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/design/components/zh_bottom_bar.dart';
import 'package:zhenhe/app/design/components/zh_dialogs.dart';
import 'package:zhenhe/app/design/components/zh_navigation_bar.dart';
import 'package:zhenhe/app/design/components/zh_side_rail.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/tokens/zh_metrics.dart';

/// T17 验收：框架与弹层组件。
const _items = [
  ZhNavItem(label: '影视', icon: Icons.movie_outlined, selectedIcon: Icons.movie),
  ZhNavItem(
    label: '短剧',
    icon: Icons.smartphone_outlined,
    selectedIcon: Icons.smartphone,
  ),
  ZhNavItem(
    label: '我的',
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
  ),
];

Widget _app(ZhColors colors, Widget home) {
  return MaterialApp(
    theme: ThemeData(
      brightness: identical(colors, ZhColors.dark)
          ? Brightness.dark
          : Brightness.light,
      extensions: [colors],
    ),
    navigatorObservers: [FlutterSmartDialog.observer],
    builder: FlutterSmartDialog.init(),
    home: home,
  );
}

Color? _firstMaterialColor(WidgetTester tester, Finder of) {
  return tester
      .widget<Material>(
        find.descendant(of: of, matching: find.byType(Material)).first,
      )
      .color;
}

/// 用一个按钮触发弹层，并把结果写回 [onResult]。
Widget _launcher<T>(
  Future<T> Function(BuildContext context) open,
  void Function(T value) onResult,
) {
  return Scaffold(
    body: Builder(
      builder: (context) => Center(
        child: TextButton(
          onPressed: () async => onResult(await open(context)),
          child: const Text('打开'),
        ),
      ),
    ),
  );
}

void main() {
  for (final entry in {'深色': ZhColors.dark, '浅色': ZhColors.light}.entries) {
    final name = entry.key;
    final c = entry.value;

    group('ZhNavigationBar（$name）', () {
      testWidgets('高 64，显示标题与操作', (tester) async {
        await tester.pumpWidget(
          _app(
            c,
            Scaffold(
              appBar: ZhNavigationBar(
                title: '设置',
                onBack: () {},
                actions: const [Icon(Icons.share)],
              ),
            ),
          ),
        );
        expect(tester.getSize(find.byType(ZhNavigationBar)).height, 64);
        expect(find.text('设置'), findsOneWidget);
        expect(find.byIcon(Icons.share), findsOneWidget);
      });

      testWidgets('返回按钮触发 onBack，showBack=false 时不显示', (tester) async {
        var count = 0;
        await tester.pumpWidget(
          _app(
            c,
            Scaffold(
              appBar: ZhNavigationBar(title: '设置', onBack: () => count++),
            ),
          ),
        );
        await tester.tap(find.byTooltip('返回'));
        expect(count, 1);

        await tester.pumpWidget(
          _app(
            c,
            const Scaffold(
              appBar: ZhNavigationBar(title: '设置', showBack: false),
            ),
          ),
        );
        expect(find.byTooltip('返回'), findsNothing);
      });

      testWidgets('根页面且无 onBack 时不显示返回，压入的页面显示', (tester) async {
        await tester.pumpWidget(
          _app(
            c,
            Builder(
              builder: (context) => Scaffold(
                appBar: const ZhNavigationBar(title: '一级页面'),
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const Scaffold(
                        appBar: ZhNavigationBar(title: '二级页面'),
                      ),
                    ),
                  ),
                  child: const Text('进入'),
                ),
              ),
            ),
          ),
        );
        expect(find.byTooltip('返回'), findsNothing);
        await tester.tap(find.text('进入'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('返回'), findsOneWidget);
        await tester.tap(find.byTooltip('返回'));
        await tester.pumpAndSettle();
        expect(find.text('一级页面'), findsOneWidget);
      });

      testWidgets('滚动前背景透明，滚动后为半透明 bg 并模糊', (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          _app(
            c,
            Scaffold(
              extendBodyBehindAppBar: true,
              appBar: ZhNavigationBar(
                title: '影视',
                scrollController: controller,
              ),
              body: ListView(
                controller: controller,
                children: [
                  for (var i = 0; i < 50; i++)
                    SizedBox(height: 60, child: Text('第 $i 行')),
                ],
              ),
            ),
          ),
        );
        expect(
          _firstMaterialColor(tester, find.byType(ZhNavigationBar)),
          Colors.transparent,
        );

        controller.jumpTo(200);
        await tester.pumpAndSettle();
        expect(
          _firstMaterialColor(tester, find.byType(ZhNavigationBar)),
          c.bg.withValues(alpha: ZhBlur.overlayOpacity),
        );
        expect(
          find.descendant(
            of: find.byType(ZhNavigationBar),
            matching: find.byType(BackdropFilter),
          ),
          findsOneWidget,
        );

        controller.jumpTo(0);
        await tester.pumpAndSettle();
        expect(
          _firstMaterialColor(tester, find.byType(ZhNavigationBar)),
          Colors.transparent,
        );
      });
    });

    group('ZhBottomBar（$name）', () {
      testWidgets('选中项用 selectedIcon 与 brand，未选中为 textTertiary', (
        tester,
      ) async {
        await tester.pumpWidget(
          _app(
            c,
            Scaffold(
              bottomNavigationBar: ZhBottomBar(
                items: _items,
                currentIndex: 0,
                onTap: (_) {},
              ),
            ),
          ),
        );
        expect(tester.widget<Icon>(find.byIcon(Icons.movie)).color, c.brand);
        expect(tester.widget<Text>(find.text('影视')).style?.color, c.brand);
        expect(
          tester.widget<Icon>(find.byIcon(Icons.person_outline)).color,
          c.textTertiary,
        );
        expect(
          tester.widget<Text>(find.text('我的')).style?.color,
          c.textTertiary,
        );
        expect(find.byIcon(Icons.movie_outlined), findsNothing);
      });

      testWidgets('点击回调对应索引，每项点击区不小于 44', (tester) async {
        int? tapped;
        await tester.pumpWidget(
          _app(
            c,
            Scaffold(
              bottomNavigationBar: ZhBottomBar(
                items: _items,
                currentIndex: 0,
                onTap: (i) => tapped = i,
              ),
            ),
          ),
        );
        await tester.tap(find.text('我的'));
        expect(tapped, 2);
        expect(
          tester.getSize(find.byType(ZhBottomBar)).height,
          greaterThanOrEqualTo(ZhSize.minTap),
        );
      });
    });

    group('ZhSideRail（$name）', () {
      testWidgets('收起时只有图标与 tooltip，展开时显示文字', (tester) async {
        int? tapped;
        Widget rail(bool extended) => _app(
          c,
          Scaffold(
            body: Row(
              children: [
                ZhSideRail(
                  items: _items,
                  currentIndex: 1,
                  extended: extended,
                  onTap: (i) => tapped = i,
                ),
                const Expanded(child: SizedBox()),
              ],
            ),
          ),
        );

        await tester.pumpWidget(rail(false));
        expect(find.text('影视'), findsNothing);
        expect(find.byTooltip('影视'), findsOneWidget);
        expect(
          tester.widget<Icon>(find.byIcon(Icons.smartphone)).color,
          c.brand,
        );
        await tester.tap(find.byIcon(Icons.movie_outlined));
        expect(tapped, 0);

        await tester.pumpWidget(rail(true));
        await tester.pumpAndSettle();
        expect(find.text('影视'), findsOneWidget);
        expect(tester.widget<Text>(find.text('短剧')).style?.color, c.brand);
      });
    });

    group('弹层（$name）', () {
      testWidgets('showZhConfirm 取消返回 false，确定返回 true', (tester) async {
        bool? result;
        await tester.pumpWidget(
          _app(
            c,
            _launcher<bool>(
              (context) => showZhConfirm(
                context: context,
                title: '退出登录',
                message: '退出后需要重新登录',
                destructive: true,
              ),
              (v) => result = v,
            ),
          ),
        );

        await tester.tap(find.text('打开'));
        await tester.pumpAndSettle();
        expect(find.text('退出登录'), findsOneWidget);
        expect(find.text('退出后需要重新登录'), findsOneWidget);
        await tester.tap(find.text('取消'));
        await tester.pumpAndSettle();
        expect(result, isFalse);

        await tester.tap(find.text('打开'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('确定'));
        await tester.pumpAndSettle();
        expect(result, isTrue);
      });

      testWidgets('showZhInput 返回输入值，取消返回 null，关闭后无异常', (tester) async {
        String? result = 'unset';
        await tester.pumpWidget(
          _app(
            c,
            _launcher<String?>(
              (context) => showZhInput(
                context: context,
                title: '重命名',
                initialValue: '我的收藏',
                hint: '请输入名称',
              ),
              (v) => result = v,
            ),
          ),
        );

        await tester.tap(find.text('打开'));
        await tester.pumpAndSettle();
        expect(find.text('我的收藏'), findsOneWidget);
        await tester.enterText(find.byType(TextField), '周末片单');
        await tester.tap(find.text('确定'));
        await tester.pumpAndSettle();
        expect(result, '周末片单');
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('打开'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('取消'));
        await tester.pumpAndSettle();
        expect(result, isNull);
        expect(tester.takeException(), isNull);
      });

      testWidgets('showZhSheet 显示标题与内容并返回值', (tester) async {
        String? result;
        await tester.pumpWidget(
          _app(
            c,
            _launcher<String?>(
              (context) => showZhSheet<String>(
                context: context,
                title: '选择清晰度',
                builder: (sheetContext) => TextButton(
                  onPressed: () => Navigator.of(sheetContext).pop('720P'),
                  child: const Text('720P'),
                ),
              ),
              (v) => result = v,
            ),
          ),
        );

        await tester.tap(find.text('打开'));
        await tester.pumpAndSettle();
        expect(find.text('选择清晰度'), findsOneWidget);
        await tester.tap(find.text('720P'));
        await tester.pumpAndSettle();
        expect(result, '720P');
      });

      testWidgets('showZhToast 显示文字', (tester) async {
        await tester.pumpWidget(_app(c, const Scaffold(body: SizedBox())));
        showZhToast('已加入收藏');
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('已加入收藏'), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
      });
    });
  }
}
