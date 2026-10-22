// 原生标题栏以 MediaQuery 传递避让距离；直接验证页面提交给外框的 body，
// 不依赖桌面测试宿主的 iOS 版本，也不创建原生工具栏平台视图。
import 'package:adaptive_platform_ui/src/toolbar/toolbar_chrome_scope.dart';
import 'package:adaptive_platform_ui/src/widgets/ios26/ios26_scaffold.dart';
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
    testWidgets('${history ? '记录' : '搜索'}内容避让状态栏和原生标题栏', (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      final f = ShortplayStorageFixture();
      await tester.runAsync(f.open);
      addTearDown(() async {
        Get.reset();
        await tester.runAsync(f.close);
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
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
      final scaffold = tester.widget<AppGlassNavigationScaffold>(
        find.byType(AppGlassNavigationScaffold),
      );
      // 用依赖的真实 iOS26Scaffold 承接原页面 body，复现导航栏覆盖布局。
      await tester.pumpWidget(
        GetMaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(393, 852),
              padding: EdgeInsets.only(top: 62, bottom: 34),
              viewPadding: EdgeInsets.only(top: 62, bottom: 34),
            ),
            child: ToolbarChromeScope(
              hostsToolbar: true,
              hostsDuoControls: false,
              child: Material(
                child: IOS26Scaffold(
                  title: scaffold.title,
                  children: [scaffold.body],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final content = history
          ? find.byKey(const ValueKey('shortplay-series-s'))
          : find.byKey(const ValueKey('shortplay-search-input'));
      // 62 状态栏 + 44 原生标题栏 + 12 页面内边距，仅避让一次。
      expect(tester.getTopLeft(content).dy, closeTo(118, 0.01));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
