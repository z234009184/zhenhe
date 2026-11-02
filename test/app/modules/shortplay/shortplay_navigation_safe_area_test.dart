// 标题栏统一为 ZhNavigationBar 后，内容只应避让状态栏与 64 高标题栏一次。
import 'package:zhenhe/app/design/components/zh_navigation_bar.dart';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/data/shortplay/shortplay_playback_record.dart';
import 'package:zhenhe/app/design/glass/app_glass_navigation_scaffold.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_history_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_search_controller.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_history_view.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_search_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'shortplay_search_history_view_test.dart' show ImmediateSearch;
import 'shortplay_storage_fixture.dart';

void main() {
  for (final history in [false, true]) {
    testWidgets('${history ? '记录' : '搜索'}内容只避让一次状态栏和标题栏', (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 62, bottom: 34);
      tester.view.viewPadding = const FakeViewPadding(top: 62, bottom: 34);
      final f = ShortplayStorageFixture();
      await tester.runAsync(f.open);
      addTearDown(() async {
        Get.reset();
        await tester.runAsync(f.close);
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.view.resetPadding();
        tester.view.resetViewPadding();
      });
      if (history) {
        await tester.runAsync(
          () => f.library.saveProgress(
            f.library.beginWatching('s'),
            const ShortplayPlaybackRecord(
              series: ShortplaySeries(id: 's', title: '布局测试剧'),
              episodeId: 'e1',
              episodeIndex: 0,
              episodeCount: 1,
              positionMs: 1000,
              durationMs: 60000,
              updatedAtMs: 123456,
            ),
          ),
        );
        Get.put(
          ShortplayHistoryController(
            library: f.library,
            unlock: () async => true,
            onDenied: () {},
          ),
        );
      } else {
        Get.put(
          ShortplaySearchController(library: f.library, api: ImmediateSearch()),
        );
      }
      await tester.pumpWidget(
        GetMaterialApp(
          home: history
              ? const ShortplayHistoryView()
              : const ShortplaySearchView(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AppGlassNavigationScaffold), findsOneWidget);
      expect(find.byType(ZhNavigationBar), findsOneWidget);
      final content = history
          ? find.byKey(const ValueKey('shortplay-series-s'))
          : find.byKey(const ValueKey('shortplay-search-input'));
      // 62 状态栏 + 64 标题栏 + 12 页面内边距，仅避让一次。
      expect(tester.getTopLeft(content).dy, closeTo(138, 0.01));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
