import 'dart:async';

import 'package:zhenhe/app/data/douban_movie_detail_entity.dart';
import 'package:zhenhe/app/modules/celebrity_detail/controllers/celebrity_detail_controller.dart';
import 'package:zhenhe/app/modules/celebrity_detail/views/celebrity_detail_view.dart';
import 'package:zhenhe/app/services/douban_load_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.testMode = true;
  });

  tearDown(() async {
    await Get.delete<CelebrityDetailController>(force: true);
    Get.reset();
  });

  testWidgets('加载和失败状态始终展示返回按钮', (tester) async {
    final completer =
        Completer<DoubanLoadResult<DoubanCelebrityDetailEntity>>();
    Get.put(
      CelebrityDetailController(
        celebrityIdOverride: '1001',
        loader: (celebrityId, {forceRefresh = false}) => completer.future,
      ),
    );

    await tester.pumpWidget(const MaterialApp(home: CelebrityDetailView()));
    await tester.pump();

    expect(find.byKey(const ValueKey('celebrity_back_button')), findsOneWidget);
    expect(find.text('正在加载影人信息…'), findsOneWidget);

    completer.complete(
      DoubanLoadResult.failure(
        const DoubanFailure(DoubanFailureType.blocked, 'blocked'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('celebrity_back_button')), findsOneWidget);
    expect(find.text('暂时无法获取影人信息'), findsOneWidget);
    expect(find.text('返回上一页'), findsOneWidget);
    expect(find.text('豆瓣正在进行访问验证，请稍后重试'), findsOneWidget);
  });

  testWidgets('加载状态点击返回按钮会退出影人详情页', (tester) async {
    final completer =
        Completer<DoubanLoadResult<DoubanCelebrityDetailEntity>>();
    Get.put(
      CelebrityDetailController(
        celebrityIdOverride: '1001',
        loader: (celebrityId, {forceRefresh = false}) => completer.future,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const CelebrityDetailView(),
                      ),
                    );
                  },
                  child: const Text('打开影人详情'),
                ),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('打开影人详情'));
    await tester.pumpAndSettle();
    expect(find.text('正在加载影人信息…'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('celebrity_back_button')));
    await tester.pumpAndSettle();

    expect(find.text('打开影人详情'), findsOneWidget);
  });

  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets('${brightness.name} 模式下窄屏内容正常展示', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Get.put(
        CelebrityDetailController(
          celebrityIdOverride: '1001',
          loader: (celebrityId, {forceRefresh = false}) async {
            return DoubanLoadResult.success(_testCelebrity);
          },
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            brightness: brightness,
            colorScheme: ColorScheme.fromSeed(
              seedColor: Colors.blue,
              brightness: brightness,
            ),
          ),
          home: const CelebrityDetailView(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('测试影人'), findsWidgets);
      expect(find.text('个人资料'), findsOneWidget);
      expect(find.text('人物简介'), findsOneWidget);
      expect(find.text('代表作品'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('大屏使用双列基本信息布局且无溢出', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Get.put(
      CelebrityDetailController(
        celebrityIdOverride: '1001',
        loader: (celebrityId, {forceRefresh = false}) async {
          return DoubanLoadResult.success(_testCelebrity);
        },
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        ),
        home: const CelebrityDetailView(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('测试影人'), findsWidgets);
    expect(find.text('豆瓣'), findsOneWidget);
    expect(find.text('代表作品'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

final _testCelebrity = DoubanCelebrityDetailEntity(
  id: '1001',
  name: '测试影人',
  nameEn: 'Test Person',
  gender: '女',
  birthDate: '1990-01-01',
  birthPlace: '中国',
  constellation: '摩羯座',
  profession: '演员 / 导演',
  aka: const ['测试别名'],
  summary: '用于验证白天、黑夜和响应式布局的人物简介。',
  topWorks: [
    DoubanWorkSimple(id: '1292052', title: '测试作品', rating: '8.8', year: '2026'),
  ],
);
