import 'package:zhenhe/app/modules/home/controllers/home_controller.dart';
import 'package:zhenhe/app/routes/app_pages.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/modules/home/views/home_category_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('滑动首页内容切换分类时，分类栏自动显示选中项', (tester) async {
    tester.view.physicalSize = const Size(375, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = TabController(length: 6, vsync: tester);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeCategoryNavigation(
            controller: controller,
            categories: const ['推荐', '电视剧', '电影', '综艺', '动漫', '纪录片'],
            onOpenShortDrama: () {},
          ),
        ),
      ),
    );
    controller.animateTo(5);
    await tester.pumpAndSettle();
    expect(find.text('纪录片').hitTestable(), findsOneWidget);
  });

  for (final width in [375.0, 1024.0]) {
    testWidgets('宽度 $width 的短剧入口跳转后保留首页分类', (tester) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = TabController(
        length: 6,
        vsync: tester,
        initialIndex: 5,
      );
      addTearDown(controller.dispose);
      final home = HomeController();
      addTearDown(Get.reset);
      await tester.pumpWidget(
        GetMaterialApp(
          getPages: [
            GetPage(
              name: Routes.SHORT_VIDEO,
              page: () => const Scaffold(body: Text('短剧独立页面')),
            ),
          ],
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: HomeCategoryNavigation(
                  controller: controller,
                  categories: const ['推荐', '电视剧', '电影', '综艺', '动漫', '纪录片'],
                  onOpenShortDrama: home.onJumpShortDrama,
                ),
              );
            },
          ),
        ),
      );
      await tester.ensureVisible(find.text('短剧'));
      await tester.pumpAndSettle();
      expect(
        tester.getCenter(find.text('短剧')).dx,
        greaterThan(tester.getCenter(find.text('纪录片')).dx),
      );
      await tester.tap(find.text('短剧'));
      await tester.pumpAndSettle();
      expect(find.text('短剧独立页面'), findsOneWidget);
      await home.onJumpShortDrama(); // 已打开时再次触发不得压入重复路由。
      await tester.pumpAndSettle();
      expect(controller.index, 5);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      expect(controller.index, 5);
      expect(find.text('短剧'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
