import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/modules/history/controllers/history_controller.dart';
import 'package:zhenhe/app/modules/home/controllers/home_controller.dart';
import 'package:zhenhe/app/modules/shortplay/bindings/shortplay_search_binding.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_search_controller.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_search_view.dart';
import 'package:zhenhe/app/routes/app_pages.dart';
import 'shortplay_storage_fixture.dart';

void main() {
  for (final fromHome in [false, true]) {
    testWidgets('${fromHome ? "首页续播" : "历史列表"}的旧短剧只传剧名，不误用旧 ID 和进度', (
      tester,
    ) async {
      final fixture = ShortplayStorageFixture();
      await tester.runAsync(fixture.open);
      Get.put(fixture.library, permanent: true);
      final history = HistoryController();
      final home = HomeController();
      final drama = MovieDetailEntity()
        ..vodId = 123
        ..vodName = '  旧短剧  '
        ..isShortDrama = true
        ..historyPlayIndex = 4
        ..historyPosition = 60;
      addTearDown(() async {
        history.onClose();
        Get.reset();
        await tester.runAsync(fixture.close);
      });
      await tester.pumpWidget(
        GetMaterialApp(
          home: const Scaffold(),
          getPages: [
            GetPage(
              name: Routes.SHORTPLAY_SEARCH,
              page: () => const ShortplaySearchView(),
              binding: ShortplaySearchBinding(),
            ),
            GetPage(
              name: '/short-drama-episode',
              page: () => const Scaffold(body: Text('旧入口')),
            ),
          ],
        ),
      );
      if (fromHome) {
        home.continueWatching(drama);
      } else {
        history.jumpVideoDetail(drama);
      }
      await tester.pumpAndSettle();
      expect(Get.currentRoute, Routes.SHORTPLAY_SEARCH);
      final controller = Get.find<ShortplaySearchController>();
      expect(controller.input.text, '旧短剧');
      expect(controller.submitted, isFalse);
      expect(controller.items, isEmpty);
      expect(fixture.library.searchHistory, isEmpty);
      expect(drama.historyPlayIndex, 4);
      expect(drama.historyPosition, 60);
      expect(drama.isShortDrama, isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  for (final arguments in <Object?>[null, 123, '  ']) {
    testWidgets('搜索入口容忍空或非法参数：$arguments', (tester) async {
      final fixture = ShortplayStorageFixture();
      await tester.runAsync(fixture.open);
      Get.put(fixture.library, permanent: true);
      addTearDown(() async {
        Get.reset();
        await tester.runAsync(fixture.close);
      });
      await tester.pumpWidget(
        GetMaterialApp(
          home: const Scaffold(),
          getPages: [
            GetPage(
              name: Routes.SHORTPLAY_SEARCH,
              page: () => const ShortplaySearchView(),
              binding: ShortplaySearchBinding(),
            ),
          ],
        ),
      );
      Get.toNamed(Routes.SHORTPLAY_SEARCH, arguments: arguments);
      await tester.pumpAndSettle();
      expect(Get.find<ShortplaySearchController>().input.text, isEmpty);
      expect(tester.takeException(), isNull);
    });
  }
}
