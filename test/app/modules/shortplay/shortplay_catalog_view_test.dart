import 'package:zhenhe/app/design/theme/theme_manager.dart';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_catalog_controller.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_catalog_view.dart';
import 'package:zhenhe/app/routes/app_pages.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class ViewApi implements ShortplayCatalogApi {
  @override
  Future<ShortplayCatalogPage> fetchCatalog({
    required ShortplayCategory category,
    required ShortplayAudience audience,
    ShortplayCursor? cursor,
    required CancelToken cancelToken,
  }) async => ShortplayCatalogPage(
    items: List.generate(
      30,
      (i) => ShortplaySeries(
        id: '$i',
        title: '剧目$i',
        intro: '剧情简介',
        episodeCount: 30,
      ),
    ),
  );
  @override
  void dispose() {}
}

class CategoryViewApi extends ViewApi {
  final requests = <(ShortplayCategory, ShortplayAudience)>[];
  @override
  Future<ShortplayCatalogPage> fetchCatalog({
    required ShortplayCategory category,
    required ShortplayAudience audience,
    ShortplayCursor? cursor,
    required CancelToken cancelToken,
  }) async {
    requests.add((category, audience));
    return ShortplayCatalogPage(
      items: List.generate(
        30,
        (i) => ShortplaySeries(
          id: '${category.name}-$i',
          title: '${category.label}${audience.label}剧目$i',
          intro: '剧情简介',
          episodeCount: 30,
        ),
      ),
    );
  }
}

void main() {
  tearDown(Get.reset);
  testWidgets('首页分享入口打开独立识别路由并保留目录', (tester) async {
    final c = Get.put(ShortplayCatalogController(api: ViewApi()));
    await tester.pumpWidget(
      GetMaterialApp(
        home: const ShortplayCatalogView(),
        getPages: [
          GetPage(
            name: Routes.SHORTPLAY_SHARE,
            page: () => const Scaffold(body: Text('识别页面')),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('分享链接识别'));
    await tester.pumpAndSettle();
    expect(find.text('识别页面'), findsOneWidget);
    Get.back<void>();
    await tester.pumpAndSettle();
    expect(c.category, ShortplayCategory.recommend);
    expect(find.text('剧目0'), findsOneWidget);
  });
  testWidgets('分类列表跟随左右拖动，快速点选保持同步，返回保留各自滚动', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = CategoryViewApi();
    final c = Get.put(ShortplayCatalogController(api: api));
    await tester.pumpWidget(GetMaterialApp(home: const ShortplayCatalogView()));
    await tester.pumpAndSettle();
    final firstList = find.byKey(const ValueKey('shortplay-list-recommend'));
    await tester.drag(firstList, const Offset(0, -300));
    await tester.pumpAndSettle();
    final firstOffset = c.current.scrollOffset;
    expect(firstOffset, greaterThan(0));
    final drag = await tester.startGesture(tester.getCenter(firstList));
    await drag.moveBy(const Offset(-25, 0));
    await tester.pump();
    await drag.moveBy(const Offset(-100, 0));
    await tester.pump();
    expect(tester.getTopLeft(firstList).dx, lessThan(-30));
    await drag.moveBy(const Offset(-200, 0));
    await drag.up();
    await tester.pumpAndSettle();
    expect(c.category, ShortplayCategory.live);
    final liveList = find.byKey(const ValueKey('shortplay-list-live'));
    await tester.drag(liveList, const Offset(0, -250));
    await tester.pumpAndSettle();
    final liveOffset = c.current.scrollOffset;
    expect(liveOffset, greaterThan(0));
    await tester.tap(find.text('漫剧').hitTestable());
    await tester.pumpAndSettle();
    expect(c.category, ShortplayCategory.comic);
    expect(find.text('漫剧全部剧目0').hitTestable(), findsOneWidget);
    await tester.tap(find.text('真人剧').hitTestable());
    await tester.pumpAndSettle();
    expect(c.category, ShortplayCategory.live);
    expect(c.current.scrollOffset, closeTo(liveOffset, 1));
    await tester.tap(find.text('推荐').hitTestable());
    await tester.pumpAndSettle();
    expect(c.category, ShortplayCategory.recommend);
    expect(c.current.scrollOffset, closeTo(firstOffset, 1));
    expect(
      api.requests.where((r) => r.$1 == ShortplayCategory.recommend).length,
      1,
    );
    expect(find.text('女频'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  for (final brightness in Brightness.values) {
    testWidgets('$brightness 八套主题320窄屏大字体目录无溢出', (tester) async {
      final original = ThemeManager.currentBrightness.value;
      final originalTheme = ThemeManager.currentTheme.value;
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        ThemeManager.currentBrightness.value = original;
        ThemeManager.currentTheme.value = originalTheme;
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      ThemeManager.currentBrightness.value = brightness;
      Get.put(ShortplayCatalogController(api: ViewApi()));
      for (final mode in AppThemeMode.values) {
        ThemeManager.currentTheme.value = mode;
        await tester.pumpWidget(
          GetMaterialApp(
            theme: ThemeData(brightness: brightness),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: const ShortplayCatalogView(),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  }
  for (final brightness in Brightness.values) {
    testWidgets('$brightness 窄屏目录筛选与直接播放返回保留滚动', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final c = Get.put(ShortplayCatalogController(api: ViewApi()));
      await tester.pumpWidget(
        GetMaterialApp(
          theme: ThemeData(brightness: brightness),
          home: const ShortplayCatalogView(),
          getPages: [
            GetPage(
              name: Routes.SHORTPLAY_PLAYER,
              page: () => Scaffold(
                body: Text('播放：${(Get.arguments as ShortplaySeries).title}'),
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('检查原生库'), findsNothing);
      expect(find.text('推荐'), findsOneWidget);
      await tester.tap(find.text('真人剧'));
      await tester.pumpAndSettle();
      expect(c.category, ShortplayCategory.live);
      expect(find.text('女频'), findsNothing);
      await tester.drag(
        find.byKey(const ValueKey('shortplay-list-live')),
        const Offset(0, -350),
      );
      await tester.pumpAndSettle();
      final offset = c.current.scrollOffset;
      expect(offset, greaterThan(0));
      final tile = find.descendant(
        of: find.byKey(const ValueKey('shortplay-list-live')),
        matching: find.byKey(const ValueKey('shortplay-series-4')),
      );
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.text('播放：剧目4'), findsOneWidget);
      Get.back();
      await tester.pumpAndSettle();
      expect(c.current.scrollOffset, greaterThan(0));
      expect(tester.takeException(), isNull);
    });
  }
}
