import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/data/movie_info_entity.dart';
import 'package:zhenhe/app/data/type_model.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/modules/home/controllers/home_controller.dart';
import 'package:zhenhe/app/modules/home/views/optimized_home_recommend_view.dart';
import 'package:zhenhe/app/routes/app_pages.dart';
import 'package:zhenhe/app/services/vip_service.dart';

class _HomeFixture extends HomeController {
  final fixture = TypeModel(typeName: '国产剧')
    ..movieList = List.generate(
      3,
      (i) => MovieInfoEntity()
        ..title = '可打开的推荐影片$i'
        ..rate = '8.5',
    );
  final discoveryFixture = TypeModel(typeName: '豆瓣高分')
    ..movieList = [MovieInfoEntity()..title = '可打开的发现影片'];

  @override
  List<TypeModel> get hotList => [fixture];
  @override
  List<TypeModel> get discoverList => [discoveryFixture];
  @override
  // 使用预置片单测量页面，不启动真实首页服务和网络初始化。
  // ignore: must_call_super
  void onInit() {}
  @override
  void onReady() {}
  @override
  void onClose() {}
}

class _VipFixture extends VipService {
  final visible = false.obs;
  @override
  bool get showVipPromotion => visible.value;
  @override
  void onReady() {}
  @override
  void onClose() {}
}

void main() {
  tearDown(Get.reset);

  testWidgets('默认字号热门片单恢复紧凑比例', (tester) async {
    Get.put<HomeController>(_HomeFixture());
    Get.put<VipService>(_VipFixture());
    await tester.pumpWidget(
      GetMaterialApp(home: const Scaffold(body: OptimizedHomeRecommendView())),
    );
    await tester.pump();
    final first = tester.getTopLeft(find.text('可打开的推荐影片0'));
    final second = tester.getTopLeft(find.text('可打开的推荐影片1'));
    expect(second.dy - first.dy, 64);
    final horizontal = find
        .byWidgetPredicate(
          (w) => w is ListView && w.scrollDirection == Axis.horizontal,
        )
        .first;
    expect(tester.getSize(horizontal).height, lessThanOrEqualTo(285));
    expect(tester.takeException(), isNull);
  });

  for (final brightness in Brightness.values) {
    testWidgets('$brightness 推荐内容在320宽双倍字体下可读且榜单可打开', (tester) async {
      tester.view.physicalSize = const Size(320, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Get.put<HomeController>(_HomeFixture());
      Get.put<VipService>(_VipFixture());
      await tester.pumpWidget(
        GetMaterialApp(
          theme: ThemeData(
            brightness: brightness,
            extensions: [
              brightness == Brightness.dark ? ZhColors.dark : ZhColors.light,
            ],
          ),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: const Scaffold(body: OptimizedHomeRecommendView()),
          getPages: [
            GetPage(
              name: Routes.WEBPAGE,
              page: () => Scaffold(body: Text('打开榜单：${Get.arguments}')),
            ),
            GetPage(
              name: Routes.SEARCH,
              page: () => Scaffold(body: Text('搜索：${Get.arguments}')),
            ),
          ],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('可打开的推荐影片0'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('搜索：可打开的推荐影片0'), findsOneWidget);
      Get.back<void>();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.ensureVisible(find.text('2025'));
      await tester.tap(find.text('2025'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        find.textContaining('https://movie.douban.com/annual/2025/'),
        findsOneWidget,
      );
      Get.back<void>();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.ensureVisible(find.text('可打开的发现影片'));
      await tester.tap(find.text('可打开的发现影片'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('搜索：可打开的发现影片'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
