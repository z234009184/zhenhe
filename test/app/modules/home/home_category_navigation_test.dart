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
          ),
        ),
      ),
    );
    controller.animateTo(5);
    await tester.pumpAndSettle();
    expect(find.text('纪录片').hitTestable(), findsOneWidget);
  });

  testWidgets('首页分类栏不再显示短剧入口', (tester) async {
    final controller = TabController(length: 6, vsync: tester);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeCategoryNavigation(
            controller: controller,
            categories: const ['推荐', '电视剧', '电影', '综艺', '动漫', '纪录片'],
          ),
        ),
      ),
    );
    expect(find.text('短剧'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
