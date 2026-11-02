import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/design/components/zh_button.dart';
import 'package:zhenhe/app/design/components/zh_chip.dart';
import 'package:zhenhe/app/design/components/zh_icon_button.dart';
import 'package:zhenhe/app/design/components/zh_segmented.dart';
import 'package:zhenhe/app/design/components/zh_text_field.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';

/// T15 验收：操作类组件。
Widget _wrap(Widget child, ZhColors colors) {
  return MaterialApp(
    theme: ThemeData(
      brightness: identical(colors, ZhColors.dark)
          ? Brightness.dark
          : Brightness.light,
      extensions: [colors],
    ),
    home: Scaffold(
      body: Center(
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    ),
  );
}

Color? _materialColor(WidgetTester tester, Finder of) {
  return tester
      .widget<Material>(
        find.descendant(of: of, matching: find.byType(Material)).first,
      )
      .color;
}

void main() {
  for (final entry in {'深色': ZhColors.dark, '浅色': ZhColors.light}.entries) {
    final name = entry.key;
    final c = entry.value;

    group('ZhButton（$name）', () {
      testWidgets('主按钮背景为 brand、文字为 onBrand、高 48', (tester) async {
        await tester.pumpWidget(
          _wrap(ZhButton(label: '播放', onPressed: () {}), c),
        );
        expect(_materialColor(tester, find.byType(ZhButton)), c.brand);
        expect(tester.widget<Text>(find.text('播放')).style?.color, c.onBrand);
        expect(tester.getSize(find.byType(ZhButton)).height, 48);
      });

      testWidgets('次按钮背景为 surface、文字为 textPrimary', (tester) async {
        await tester.pumpWidget(
          _wrap(
            ZhButton(
              label: '取消',
              variant: ZhButtonVariant.secondary,
              onPressed: () {},
            ),
            c,
          ),
        );
        expect(_materialColor(tester, find.byType(ZhButton)), c.surface);
        expect(
          tester.widget<Text>(find.text('取消')).style?.color,
          c.textPrimary,
        );
      });

      testWidgets('文字按钮背景透明、文字为 brand', (tester) async {
        await tester.pumpWidget(
          _wrap(
            ZhButton(
              label: '更多',
              variant: ZhButtonVariant.text,
              onPressed: () {},
            ),
            c,
          ),
        );
        expect(
          _materialColor(tester, find.byType(ZhButton)),
          Colors.transparent,
        );
        expect(tester.widget<Text>(find.text('更多')).style?.color, c.brand);
      });

      testWidgets('点击触发回调', (tester) async {
        var count = 0;
        await tester.pumpWidget(
          _wrap(ZhButton(label: '播放', onPressed: () => count++), c),
        );
        await tester.tap(find.byType(ZhButton));
        expect(count, 1);
      });

      testWidgets('禁用态不响应且语义为不可用', (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _wrap(const ZhButton(label: '播放', onPressed: null), c),
        );
        await tester.tap(find.byType(ZhButton), warnIfMissed: false);
        expect(tester.takeException(), isNull);
        expect(
          tester.getSemantics(find.byType(ZhButton)),
          containsSemantics(isButton: true, isEnabled: false),
        );
        handle.dispose();
      });

      testWidgets('加载态显示进度且不触发回调', (tester) async {
        var count = 0;
        await tester.pumpWidget(
          _wrap(
            ZhButton(label: '播放', loading: true, onPressed: () => count++),
            c,
          ),
        );
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        await tester.tap(find.byType(ZhButton), warnIfMissed: false);
        expect(count, 0);
      });

      testWidgets('键盘 Tab 聚焦后 Enter 触发', (tester) async {
        var count = 0;
        await tester.pumpWidget(
          _wrap(ZhButton(label: '播放', onPressed: () => count++), c),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(count, 1);
      });

      testWidgets('带图标时显示图标', (tester) async {
        await tester.pumpWidget(
          _wrap(
            ZhButton(label: '播放', icon: Icons.play_arrow, onPressed: () {}),
            c,
          ),
        );
        expect(find.byIcon(Icons.play_arrow), findsOneWidget);
      });
    });

    group('ZhIconButton（$name）', () {
      testWidgets('点击区不小于 44 且 tooltip 即语义标签', (tester) async {
        var count = 0;
        await tester.pumpWidget(
          _wrap(
            ZhIconButton(
              icon: Icons.search,
              tooltip: '搜索',
              onPressed: () => count++,
            ),
            c,
          ),
        );
        final size = tester.getSize(find.byType(ZhIconButton));
        expect(size.width, greaterThanOrEqualTo(44));
        expect(size.height, greaterThanOrEqualTo(44));
        expect(find.byTooltip('搜索'), findsOneWidget);
        expect(find.bySemanticsLabel('搜索'), findsWidgets);
        await tester.tap(find.byType(ZhIconButton));
        expect(count, 1);
      });

      testWidgets('禁用态不响应', (tester) async {
        await tester.pumpWidget(
          _wrap(
            const ZhIconButton(
              icon: Icons.search,
              tooltip: '搜索',
              onPressed: null,
            ),
            c,
          ),
        );
        await tester.tap(find.byType(ZhIconButton), warnIfMissed: false);
        expect(tester.takeException(), isNull);
      });
    });

    group('ZhTextField（$name）', () {
      testWidgets('高 48，聚焦描边为 brand', (tester) async {
        await tester.pumpWidget(
          _wrap(const ZhTextField(hint: '请输入邮箱', prefixIcon: Icons.mail), c),
        );
        expect(tester.getSize(find.byType(ZhTextField)).height, 48);
        expect(find.text('请输入邮箱'), findsOneWidget);
        final decoration = tester
            .widget<TextField>(find.byType(TextField))
            .decoration!;
        final focused = decoration.focusedBorder! as OutlineInputBorder;
        expect(focused.borderSide.color, c.brand);
      });

      testWidgets('错误态显示文字并使用 error 描边', (tester) async {
        await tester.pumpWidget(
          _wrap(const ZhTextField(hint: '密码', errorText: '密码至少 6 位'), c),
        );
        expect(find.text('密码至少 6 位'), findsOneWidget);
        final decoration = tester
            .widget<TextField>(find.byType(TextField))
            .decoration!;
        expect(
          (decoration.errorBorder! as OutlineInputBorder).borderSide.color,
          c.error,
        );
        expect(
          (decoration.focusedErrorBorder! as OutlineInputBorder)
              .borderSide
              .color,
          c.error,
        );
      });

      testWidgets('输入与提交回调', (tester) async {
        String? changed;
        String? submitted;
        await tester.pumpWidget(
          _wrap(
            ZhTextField(
              hint: '搜索',
              onChanged: (v) => changed = v,
              onSubmitted: (v) => submitted = v,
            ),
            c,
          ),
        );
        await tester.enterText(find.byType(TextField), '流浪地球');
        expect(changed, '流浪地球');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        expect(submitted, '流浪地球');
      });

      testWidgets('obscureText 透传', (tester) async {
        await tester.pumpWidget(
          _wrap(const ZhTextField(hint: '密码', obscureText: true), c),
        );
        expect(
          tester.widget<TextField>(find.byType(TextField)).obscureText,
          isTrue,
        );
      });
    });

    group('ZhSegmented（$name）', () {
      testWidgets('点击未选中项回调对应值', (tester) async {
        String? picked;
        await tester.pumpWidget(
          _wrap(
            ZhSegmented<String>(
              segments: const [('music', '音乐'), ('reading', '阅读')],
              selected: 'music',
              onChanged: (v) => picked = v,
            ),
            c,
          ),
        );
        expect(find.text('音乐'), findsOneWidget);
        await tester.tap(find.text('阅读'));
        expect(picked, 'reading');
      });

      testWidgets('选中项文字为 onBrand，未选中为 textSecondary', (tester) async {
        await tester.pumpWidget(
          _wrap(
            ZhSegmented<int>(
              segments: const [(0, '音乐'), (1, '阅读')],
              selected: 0,
              onChanged: (_) {},
            ),
            c,
          ),
        );
        expect(tester.widget<Text>(find.text('音乐')).style?.color, c.onBrand);
        expect(
          tester.widget<Text>(find.text('阅读')).style?.color,
          c.textSecondary,
        );
      });
    });

    group('ZhChip（$name）', () {
      testWidgets('选中态背景 brand、文字 onBrand；未选中文字 textSecondary', (tester) async {
        await tester.pumpWidget(
          _wrap(
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ZhChip(label: '电影', selected: true, onTap: () {}),
                ZhChip(label: '剧集', onTap: () {}),
              ],
            ),
            c,
          ),
        );
        expect(
          _materialColor(tester, find.widgetWithText(ZhChip, '电影')),
          c.brand,
        );
        expect(tester.widget<Text>(find.text('电影')).style?.color, c.onBrand);
        expect(
          tester.widget<Text>(find.text('剧集')).style?.color,
          c.textSecondary,
        );
      });

      testWidgets('点击回调', (tester) async {
        var count = 0;
        await tester.pumpWidget(
          _wrap(ZhChip(label: '电影', onTap: () => count++), c),
        );
        await tester.tap(find.byType(ZhChip));
        expect(count, 1);
      });
    });
  }
}
