import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_catalog_controller.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_catalog_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'shortplay_catalog_view_test.dart' show ViewApi;

void main() {
  tearDown(Get.reset);
  testWidgets('桌面目录按窗口宽度切换网格，不暴露下载入口并保留目录状态', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final c = Get.put(ShortplayCatalogController(api: ViewApi()));
    for (final brightness in Brightness.values) {
      for (final width in [600.0, 960.0, 1440.0, 1920.0]) {
        tester.view.physicalSize = Size(width, 900);
        await tester.pumpWidget(
          GetMaterialApp(
            theme: ThemeData(brightness: brightness),
            home: const ShortplayCatalogView(),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byType(SliverGrid),
          width >= 720 ? findsOneWidget : findsNothing,
        );
        expect(find.byTooltip('短剧缓存'), findsNothing);
        expect(c.current.items.length, 30);
        expect(tester.takeException(), isNull);
      }
    }
    debugDefaultTargetPlatformOverride = null;
  });
}
