import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/design/components/zh_bottom_bar.dart';
import 'package:zhenhe/app/design/components/zh_button.dart';
import 'package:zhenhe/app/design/components/zh_feature_header.dart';
import 'package:zhenhe/app/design/components/zh_segmented.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';

void main() {
  for (final brightness in Brightness.values) {
    final c = brightness == Brightness.dark ? ZhColors.dark : ZhColors.light;

    testWidgets('首页标题窄屏双倍字号可换行，保留操作和标题语义 $brightness', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var taps = 0;
      final semantics = tester.ensureSemantics();

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness, extensions: [c]),
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Scaffold(
              body: SingleChildScrollView(
                child: ZhFeatureHeader(
                  title: '发现好故事',
                  subtitle: '精选片单与最近观看，随时继续精彩。',
                  icon: Icons.movie_outlined,
                  accent: c.coral,
                  trailing: ZhButton(label: '查看片单', onPressed: () => taps++),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getSemantics(find.text('发现好故事')),
        matchesSemantics(label: '发现好故事', isHeader: true),
      );
      await tester.tap(find.text('查看片单'));
      expect(taps, 1);
      semantics.dispose();
    });

    testWidgets('分频道色保留分段与导航的选择交互 $brightness', (tester) async {
      var segment = 0;
      var tab = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness, extensions: [c]),
          home: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              body: Center(
                child: ZhSegmented<int>(
                  segments: const [(0, '音乐'), (1, '阅读')],
                  selected: segment,
                  accent: segment == 0 ? c.violet : c.teal,
                  onChanged: (value) => setState(() => segment = value),
                ),
              ),
              bottomNavigationBar: ZhBottomBar(
                items: [
                  ZhNavItem(
                    label: '影视',
                    icon: Icons.movie_outlined,
                    selectedIcon: Icons.movie,
                    accent: c.brand,
                  ),
                  ZhNavItem(
                    label: '短剧',
                    icon: Icons.smart_display_outlined,
                    selectedIcon: Icons.smart_display,
                    accent: c.coral,
                  ),
                ],
                currentIndex: tab,
                onTap: (value) => setState(() => tab = value),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('阅读'));
      await tester.tap(find.text('短剧'));
      await tester.pumpAndSettle();
      expect(segment, 1);
      expect(tab, 1);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.smart_display)).color,
        c.coral,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
