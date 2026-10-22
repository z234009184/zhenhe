import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:zhenhe/app/modules/shortplay/models/shortplay_player_layout.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_episode_pager.dart';
import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Route;
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'controllers/shortplay_cache_first_test.dart'
    show CacheApi, series, episodes;
import 'controllers/shortplay_dual_player_route_test.dart' show MultiPlayer;
import 'controllers/shortplay_prewarm_route_test.dart' show Route, settle;
import '../../services/shortplay/shortplay_prewarm_service_test.dart'
    show Bridge;

void main() {
  for (final scenario in [
    'normal',
    'reduceMotion',
    'manualSwipe',
    'panel',
    'panelDuringAdvance',
    'background',
    'stop',
    'manual',
  ]) {
    testWidgets('自动连播走分页和预备交接：$scenario', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      tester.view.physicalSize = const Size(390, 700);
      tester.view.devicePixelRatio = 1;
      final api = CacheApi();
      final bridge = Bridge();
      final native = MultiPlayer();
      final pagerEnabled = ValueNotifier(scenario != 'panel');
      addTearDown(pagerEnabled.dispose);
      final route = Route(api: api, prewarmNative: bridge);
      route.onInit();
      route.playback.value = ShortplayPlaybackController(
        native: native,
        acquire: () async => true,
        release: () async {},
        awake: (_) async {},
      );
      route.isVisible.value = route.nativeReady.value = true;
      route.selectedSeries.value = series;
      route.episodes.assignAll([
        ...episodes,
        const ShortplayEpisode(
          seriesId: 's',
          videoId: 'three',
          index: 2,
          title: '三',
        ),
      ]);
      bridge.changes.add(ShortplayNetwork.wifi);
      addTearDown(() async {
        await tester.runAsync(route.close);
        route.onClose();
        await native.stream.close();
        await bridge.changes.close();
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        debugDefaultTargetPlatformOverride = null;
      });
      await tester.runAsync(() async {
        await route.selectEpisode(0);
        await settle();
      });
      final prepared = route.prepared.preview.value!;
      final previewTexture = prepared.textureId.value;
      expect(native.created, hasLength(2));
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: scenario == 'reduceMotion'),
            child: child!,
          ),
          home: Scaffold(
            body: ValueListenableBuilder<bool>(
              valueListenable: pagerEnabled,
              builder: (context, enabled, _) => ShortplayEpisodePager(
                controller: route,
                layout: ShortplayPlayerLayout.calculate(
                  size: const Size(390, 700),
                  aspectRatio: 9 / 16,
                  panelProgress: 0,
                  footerExtent: 0,
                ),
                enabled: enabled,
                video: const ColoredBox(color: Colors.black),
                overlay: const SizedBox(),
                metadata: const SizedBox(),
                onTap: () {},
                onBoundary: (_) {},
              ),
            ),
          ),
        ),
      );
      final pages = tester.widget<PageView>(find.byType(PageView)).controller!;
      if (scenario == 'manualSwipe') {
        await tester.drag(find.byType(PageView), const Offset(0, -550));
      } else {
        await tester.runAsync(() async {
          native.event(1, 'completed', true);
          native.event(1, 'completed', true);
          await Future<void>.delayed(Duration.zero);
        });
      }
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      if (!['reduceMotion', 'manualSwipe', 'panel'].contains(scenario)) {
        expect(route.selectedEpisodeIndex, 0, reason: '应先翻页，翻页结束后才交接播放器');
        expect(pages.page, allOf(greaterThan(0), lessThan(1)));
        expect(
          tester
              .widget<Texture>(
                find.byKey(const ValueKey('shortplay-prepared-frame')),
              )
              .textureId,
          previewTexture,
        );
      }
      if (scenario == 'background') {
        route.didChangeAppLifecycleState(AppLifecycleState.paused);
      } else if (scenario == 'stop') {
        await tester.runAsync(route.stopPlayback);
      } else if (scenario == 'manual') {
        await tester.runAsync(() => route.selectEpisode(2));
      } else if (scenario == 'panelDuringAdvance') {
        pagerEnabled.value = false;
      }
      await tester.pumpAndSettle();
      await tester.runAsync(settle);
      await tester.pumpAndSettle();
      if (scenario == 'background' || scenario == 'stop') {
        expect(route.selectedEpisodeIndex, 0);
        expect(pages.page, 0);
        expect(native.created, hasLength(2));
        expect(native.audible, isEmpty);
      } else if (scenario == 'manual') {
        expect(route.selectedEpisodeIndex, 2);
        expect(pages.page, 2);
        expect(native.audible, hasLength(1));
      } else {
        expect(route.selectedEpisodeIndex, 1);
        expect(pages.page, 1);
        expect(identical(route.playback.value, prepared), true);
        expect(route.playback.value!.textureId.value, previewTexture);
        expect(api.resolved.where((id) => id == 'two'), hasLength(1));
        expect(route.prepared.preview.value?.renderEpisodeId.value, 'three');
        expect(native.created, hasLength(3));
        expect(native.maxCount, lessThanOrEqualTo(2));
        expect(native.audible, hasLength(1));
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(route.close);
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
