import 'dart:io';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/design/theme/theme_manager.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_cache_controller.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_cache_view.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_download_panel.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_cache_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'shortplay_cache_management_test.dart' show CacheMemory;
import '../../services/shortplay/shortplay_cache_service_test.dart' show Reader;

Color? labelColor(WidgetTester tester, Finder chip) => tester
    .widget<RichText>(
      find.descendant(of: chip, matching: find.byType(RichText)).first,
    )
    .text
    .style
    ?.color;
ThemeData theme(Brightness brightness) =>
    ThemeData(brightness: brightness).copyWith(
      chipTheme: const ChipThemeData(
        backgroundColor: Colors.black,
        labelStyle: TextStyle(color: Colors.white),
        secondaryLabelStyle: TextStyle(color: Colors.white),
      ),
    );

class QueueUiController extends ShortplayCacheController {
  QueueUiController(super.service);
  @override
  void onReady() {}
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('$brightness 缓存筛选和清晰度不继承深色标签配色', (tester) async {
      final original = ThemeManager.currentBrightness.value,
          originalTheme = ThemeManager.currentTheme.value;
      addTearDown(() {
        ThemeManager.currentBrightness.value = original;
        ThemeManager.currentTheme.value = originalTheme;
        Get.reset();
      });
      ThemeManager.currentBrightness.value = brightness;
      final cache = CacheMemory();
      Get.put(ShortplayCacheController(cache));
      for (final mode in AppThemeMode.values) {
        ThemeManager.currentTheme.value = mode;
        await tester.pumpWidget(
          GetMaterialApp(
            theme: theme(brightness),
            home: const ShortplayCacheView(),
          ),
        );
        await tester.pumpAndSettle();
        for (final caption in ['全部', '进行中', '已完成', '已暂停', '异常']) {
          final chip = find.ancestor(
            of: find.text(caption),
            matching: find.byType(ChoiceChip),
          );
          expect(
            labelColor(tester, chip),
            caption == '全部' ? AppColors.primary : AppColors.textSecondary,
          );
          expect(
            tester.widget<ChoiceChip>(chip).backgroundColor,
            AppColors.textPrimary.withValues(alpha: .045),
          );
        }
        await tester.pumpWidget(
          MaterialApp(
            theme: theme(brightness),
            home: Scaffold(
              body: ShortplayDownloadPanel(
                series: const ShortplaySeries(id: 's', title: '剧'),
                episodes: const [
                  ShortplayEpisode(
                    seriesId: 's',
                    videoId: 'v',
                    index: 0,
                    title: '集',
                  ),
                ],
                currentIndex: 0,
                definitions: const ['720p', '540p'],
                definition: '720p',
                cache: cache,
                onClose: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final caption in ['720P', '540P']) {
          final chip = find.ancestor(
            of: find.text(caption),
            matching: find.byType(ChoiceChip),
          );
          expect(
            labelColor(tester, chip),
            caption == '720P' ? AppColors.primary : AppColors.textSecondary,
          );
          expect(
            tester.widget<ChoiceChip>(chip).backgroundColor,
            AppColors.textPrimary.withValues(alpha: .045),
          );
        }
        await tester.pumpWidget(const SizedBox());
      }
    });
  }
  testWidgets('队列只有一个全局按钮，暂停继续切换且处理时禁用', (tester) async {
    late Directory dir;
    late ShortplayCacheService cache;
    const series = ShortplaySeries(id: 's', title: '剧');
    const eps = [
      ShortplayEpisode(seriesId: 's', videoId: 'v', index: 0, title: '集'),
    ];
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('shortplay_toggle_');
      cache = ShortplayCacheService(
        directory: dir,
        reader: Reader(),
        resolve: (e, d, c) => throw StateError('后台不应解析'),
      );
      await cache.initialize();
      await cache.setForeground(false);
      await cache.enqueue(series, eps, eps, '720p');
    });
    final c = Get.put<ShortplayCacheController>(QueueUiController(cache));
    addTearDown(() async {
      Get.reset();
      await tester.runAsync(() async {
        await cache.shutdown();
        await dir.delete(recursive: true);
      });
    });
    await tester.pumpWidget(const GetMaterialApp(home: ShortplayCacheView()));
    await tester.pumpAndSettle();
    expect(find.text('全部暂停'), findsOneWidget);
    expect(find.text('继续全部'), findsNothing);
    await tester.runAsync(() async {
      await tester.tap(find.text('全部暂停'));
      await cache.waitIdle();
    });
    await tester.pumpAndSettle();
    expect(cache.queueRunning.value, isFalse);
    expect(cache.jobs.single.state, ShortplayCacheState.paused);
    expect(find.text('全部暂停'), findsNothing);
    expect(find.text('继续全部'), findsOneWidget);
    c.operating.add('_test');
    await tester.pump();
    expect(
      tester
          .widget<TextButton>(
            find.ancestor(
              of: find.text('继续全部'),
              matching: find.byType(TextButton),
            ),
          )
          .onPressed,
      isNull,
    );
    c.operating.clear();
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('继续全部'));
      await cache.waitIdle();
    });
    await tester.pumpAndSettle();
    expect(cache.queueRunning.value, isTrue);
    expect(cache.jobs.single.state, ShortplayCacheState.queued);
    expect(find.text('全部暂停'), findsOneWidget);
    expect(find.text('继续全部'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
