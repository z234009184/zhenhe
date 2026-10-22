import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/data/shortplay/shortplay_playback_record.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_search_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_history_controller.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_search_view.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_history_view.dart';
import 'package:zhenhe/app/routes/app_pages.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'shortplay_storage_fixture.dart';

class ImmediateSearch implements ShortplaySearchApi {
  @override
  Future<ShortplaySearchPage> searchSeries(
    String keyword, {
    int offset = 0,
    required CancelToken cancelToken,
  }) async => const ShortplaySearchPage(
    items: [
      ShortplaySeries(id: 's', title: '目标剧', intro: '剧情简介', episodeCount: 60),
    ],
  );
  @override
  void dispose() {}
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('320窄屏字体1.4 $brightness 搜索历史提交和删除、结果直达播放', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      final f = ShortplayStorageFixture();
      await tester.runAsync(f.open);
      await tester.runAsync(() => f.library.addSearch('旧搜索'));
      final c = Get.put(
        ShortplaySearchController(library: f.library, api: ImmediateSearch()),
      );
      addTearDown(() async {
        Get.reset();
        await tester.runAsync(f.close);
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        debugDefaultTargetPlatformOverride = null;
      });
      await tester.pumpWidget(
        GetMaterialApp(
          theme: ThemeData(brightness: brightness),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.4)),
            child: child!,
          ),
          home: const ShortplaySearchView(),
          getPages: [
            GetPage(
              name: Routes.SHORTPLAY_PLAYER,
              page: () => const Scaffold(body: Text('播放目标')),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('旧搜索'), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('删除这条搜索'));
        await f.box.queue.add(() async {});
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pumpAndSettle();
      expect(find.text('旧搜索'), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('shortplay-search-input')),
        '测试',
      );
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await f.box.queue.add(() async {});
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pumpAndSettle();
      expect(find.text('目标剧'), findsOneWidget);
      expect(c.keyword, '测试');
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('shortplay-series-s')));
      await tester.pumpAndSettle();
      expect(Get.currentRoute, Routes.SHORTPLAY_PLAYER);
      expect((Get.arguments as ShortplaySeries).id, 's');
      debugDefaultTargetPlatformOverride = null;
    });
  }
  testWidgets('记录页隐藏锁定内容，展示进度并向播放页传递明确续播快照', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    final f = ShortplayStorageFixture();
    await tester.runAsync(f.open);
    const record = ShortplayPlaybackRecord(
      series: ShortplaySeries(id: 's', title: '记录剧', tags: ['悬疑']),
      episodeId: 'v2',
      episodeIndex: 2,
      episodeCount: 60,
      positionMs: 12000,
      durationMs: 68000,
      updatedAtMs: 123456,
    );
    await tester.runAsync(
      () => f.library.saveProgress(f.library.beginWatching('s'), record),
    );
    Get.put(
      ShortplayHistoryController(
        library: f.library,
        unlock: () async => true,
        onDenied: () {},
      ),
    );
    addTearDown(() async {
      Get.reset();
      await tester.runAsync(f.close);
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      debugDefaultTargetPlatformOverride = null;
    });
    await tester.pumpWidget(
      GetMaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(1.4)),
          child: child!,
        ),
        home: const ShortplayHistoryView(),
        getPages: [
          GetPage(
            name: Routes.SHORTPLAY_PLAYER,
            page: () => const Scaffold(body: Text('播放目标')),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('记录剧'), findsOneWidget);
    expect(find.text('第3集 / 全60集 · 0:12 / 1:08'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('shortplay-series-s')));
    await tester.pumpAndSettle();
    final args = Get.arguments as ShortplayPlayerRequest;
    expect(args.resumeRecord?.episodeId, 'v2');
    expect(args.resumeRecord?.positionMs, 12000);
    debugDefaultTargetPlatformOverride = null;
  });
}
