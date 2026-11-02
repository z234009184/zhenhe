import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/common/cached_network_image_widget.dart';
import 'package:zhenhe/app/design/components/zh_button.dart';
import 'package:zhenhe/app/design/components/zh_empty_state.dart';
import 'package:zhenhe/app/design/components/zh_error_retry.dart';
import 'package:zhenhe/app/design/components/zh_list_tile.dart';
import 'package:zhenhe/app/design/components/zh_loading.dart';
import 'package:zhenhe/app/design/components/zh_poster_card.dart';
import 'package:zhenhe/app/design/components/zh_section.dart';
import 'package:zhenhe/app/design/components/zh_skeleton.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/tokens/zh_metrics.dart';

/// T16 验收：内容类组件。
Widget _wrap(
  Widget child,
  ZhColors colors, {
  double textScale = 1,
  bool disableAnimations = false,
}) {
  return MaterialApp(
    theme: ThemeData(
      brightness: identical(colors, ZhColors.dark)
          ? Brightness.dark
          : Brightness.light,
      extensions: [colors],
    ),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
        disableAnimations: disableAnimations,
      ),
      child: child!,
    ),
    home: Scaffold(
      body: SingleChildScrollView(
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    ),
  );
}

void main() {
  for (final entry in {'深色': ZhColors.dark, '浅色': ZhColors.light}.entries) {
    final name = entry.key;
    final c = entry.value;

    group('ZhPosterCard（$name）', () {
      testWidgets('竖版比例 2:3、横版 16:9', (tester) async {
        await tester.pumpWidget(
          _wrap(
            const Row(
              children: [
                SizedBox(width: 120, child: ZhPosterCard(title: '竖版')),
                SizedBox(
                  width: 200,
                  child: ZhPosterCard(
                    title: '横版',
                    aspect: ZhPosterAspect.landscape,
                  ),
                ),
              ],
            ),
            c,
          ),
        );
        final ratios = tester
            .widgetList<AspectRatio>(find.byType(AspectRatio))
            .map((w) => w.aspectRatio)
            .toList();
        expect(ratios, containsAll([2 / 3, 16 / 9]));
      });

      testWidgets('无图片时显示占位图标', (tester) async {
        await tester.pumpWidget(
          _wrap(
            const SizedBox(width: 120, child: ZhPosterCard(title: '无图')),
            c,
          ),
        );
        expect(find.byIcon(Icons.movie_outlined), findsOneWidget);
        expect(find.byType(CachedNetworkImageWidget), findsNothing);
      });

      testWidgets('有图片时使用 CachedNetworkImageWidget', (tester) async {
        await tester.pumpWidget(
          _wrap(
            const SizedBox(
              width: 120,
              child: ZhPosterCard(
                title: '有图',
                imageUrl: 'https://example.com/poster.jpg',
              ),
            ),
            c,
          ),
        );
        expect(find.byType(CachedNetworkImageWidget), findsOneWidget);
      });

      testWidgets('进度条宽度比例等于 progress，并裁剪到 0–1', (tester) async {
        Future<double?> factorFor(double? progress) async {
          await tester.pumpWidget(
            _wrap(
              SizedBox(
                width: 120,
                child: ZhPosterCard(title: '进度', progress: progress),
              ),
              c,
            ),
          );
          final boxes = find.byType(FractionallySizedBox);
          if (boxes.evaluate().isEmpty) return null;
          return tester.widget<FractionallySizedBox>(boxes.first).widthFactor;
        }

        expect(await factorFor(0.5), 0.5);
        expect(await factorFor(1.5), 1.0);
        expect(await factorFor(-0.2), 0.0);
        expect(await factorFor(null), isNull);
      });

      testWidgets('标题最多两行，副标题与角标显示', (tester) async {
        await tester.pumpWidget(
          _wrap(
            const SizedBox(
              width: 120,
              child: ZhPosterCard(
                title: '流浪地球',
                subtitle: '2023 · 科幻',
                badge: '更新至 12 集',
              ),
            ),
            c,
          ),
        );
        final title = tester.widget<Text>(find.text('流浪地球'));
        expect(title.maxLines, 2);
        expect(title.overflow, TextOverflow.ellipsis);
        expect(title.style?.color, c.textPrimary);
        expect(find.text('2023 · 科幻'), findsOneWidget);
        expect(find.text('更新至 12 集'), findsOneWidget);
      });

      testWidgets('320 宽、2 倍字体下长标题不溢出', (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          _wrap(
            Row(
              children: [
                for (var i = 0; i < 3; i++)
                  Expanded(
                    child: ZhPosterCard(
                      title: '这是一个非常非常长的影视剧名称用来测试换行与省略',
                      subtitle: '2026 · 剧情 · 悬疑 · 犯罪',
                      badge: '更新至第 128 集',
                      progress: 0.3,
                      onTap: () {},
                    ),
                  ),
              ],
            ),
            c,
            textScale: 2,
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      });

      testWidgets('点击回调', (tester) async {
        var count = 0;
        await tester.pumpWidget(
          _wrap(
            SizedBox(
              width: 120,
              child: ZhPosterCard(title: '点击', onTap: () => count++),
            ),
            c,
          ),
        );
        await tester.tap(find.byType(ZhPosterCard));
        expect(count, 1);
      });
    });

    group('ZhSection（$name）', () {
      testWidgets('有 onMore 时显示「更多」并回调', (tester) async {
        var count = 0;
        await tester.pumpWidget(
          _wrap(
            ZhSection(
              title: '本周热门',
              onMore: () => count++,
              child: const SizedBox(height: 10),
            ),
            c,
          ),
        );
        expect(find.text('本周热门'), findsOneWidget);
        await tester.tap(find.text('更多'));
        expect(count, 1);
      });

      testWidgets('无 onMore 时不显示「更多」', (tester) async {
        await tester.pumpWidget(
          _wrap(const ZhSection(title: '本周热门', child: SizedBox(height: 10)), c),
        );
        expect(find.text('更多'), findsNothing);
      });
    });

    group('ZhListTile（$name）', () {
      testWidgets('标题、副标题、图标、点击与最小高度', (tester) async {
        var count = 0;
        await tester.pumpWidget(
          _wrap(
            ZhListTile(
              title: '清除缓存',
              subtitle: '已用 120 MB',
              leading: Icons.delete_outline,
              onTap: () => count++,
            ),
            c,
          ),
        );
        expect(
          tester.widget<Text>(find.text('清除缓存')).style?.color,
          c.textPrimary,
        );
        expect(find.text('已用 120 MB'), findsOneWidget);
        expect(find.byIcon(Icons.delete_outline), findsOneWidget);
        expect(
          tester.getSize(find.byType(ZhListTile)).height,
          greaterThanOrEqualTo(ZhSize.minTap),
        );
        await tester.tap(find.byType(ZhListTile));
        expect(count, 1);
      });

      testWidgets('destructive 标题为 error', (tester) async {
        await tester.pumpWidget(
          _wrap(ZhListTile(title: '退出登录', destructive: true, onTap: () {}), c),
        );
        expect(tester.widget<Text>(find.text('退出登录')).style?.color, c.error);
      });
    });

    group('状态组件（$name）', () {
      testWidgets('ZhEmptyState 显示文字与操作', (tester) async {
        var count = 0;
        await tester.pumpWidget(
          _wrap(
            ZhEmptyState(
              title: '还没有收藏',
              message: '看到喜欢的片子点一下心形',
              actionLabel: '去看看',
              onAction: () => count++,
            ),
            c,
          ),
        );
        expect(find.text('还没有收藏'), findsOneWidget);
        expect(find.text('看到喜欢的片子点一下心形'), findsOneWidget);
        expect(find.byIcon(Icons.inbox_outlined), findsOneWidget);
        await tester.tap(find.widgetWithText(ZhButton, '去看看'));
        expect(count, 1);
      });

      testWidgets('ZhEmptyState 无 actionLabel 时无按钮', (tester) async {
        await tester.pumpWidget(_wrap(const ZhEmptyState(title: '空'), c));
        expect(find.byType(ZhButton), findsNothing);
      });

      testWidgets('ZhLoading 显示进度与文字', (tester) async {
        await tester.pumpWidget(_wrap(const ZhLoading(message: '加载中'), c));
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.text('加载中'), findsOneWidget);
      });

      testWidgets('ZhErrorRetry 默认文案并回调重试', (tester) async {
        var count = 0;
        await tester.pumpWidget(_wrap(ZhErrorRetry(onRetry: () => count++), c));
        expect(find.text('加载失败'), findsOneWidget);
        await tester.tap(find.widgetWithText(ZhButton, '重试'));
        expect(count, 1);
      });

      testWidgets('ZhSkeleton 尺寸正确，默认有闪烁动画', (tester) async {
        await tester.pumpWidget(
          _wrap(const ZhSkeleton(width: 100, height: 20), c),
        );
        expect(tester.getSize(find.byType(ZhSkeleton)), const Size(100, 20));
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.hasRunningAnimations, isTrue);
      });

      testWidgets('ZhSkeleton 在减少动态效果时无持续动画', (tester) async {
        await tester.pumpWidget(
          _wrap(
            const ZhSkeleton(width: 100, height: 20),
            c,
            disableAnimations: true,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.hasRunningAnimations, isFalse);
      });
    });
  }
}
