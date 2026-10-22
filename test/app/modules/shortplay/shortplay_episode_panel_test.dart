import 'dart:async';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_player_route_controller.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_player_view.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'controllers/shortplay_playback_controller_test.dart'
    show FakePlayer, source;
import 'controllers/shortplay_interaction_controller_test.dart'
    show FakeEnvironment;

class PanelApi implements ShortplayApi {
  @override
  Future<List<ShortplaySeries>> fetchSeries({
    required CancelToken cancelToken,
  }) async => [];
  @override
  Future<List<ShortplayEpisode>> fetchEpisodes(
    String id, {
    required CancelToken cancelToken,
  }) async => [];
  @override
  Future<ShortplayMediaSource> resolve(
    ShortplayEpisode episode, {
    required CancelToken cancelToken,
  }) => source(cancelToken);
  @override
  void dispose() {}
}

class PanelRoute extends ShortplayPlayerRouteController {
  PanelRoute(ShortplaySeries series, {super.environment})
    : super(series: series, api: PanelApi());
  @override
  void onReady() {}
}

Future<void> settleEpisodePage(WidgetTester tester) async {
  final pages = tester.widget<PageView>(find.byType(PageView)).controller!;
  for (var i = 0; i < 80; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (!pages.position.isScrollingNotifier.value) return;
  }
  fail('剧集分页动画未结束');
}

void main() {
  for (final fixture in [
    (size: const Size(390, 844), scale: 1.0, titles: false),
    (size: const Size(844, 390), scale: 1.0, titles: false),
    (size: const Size(320, 640), scale: 1.4, titles: false),
    (size: const Size(320, 568), scale: 2.0, titles: false),
    (size: const Size(568, 320), scale: 2.0, titles: false),
    (size: const Size(320, 480), scale: 2.0, titles: false),
    (size: const Size(390, 844), scale: 1.0, titles: true),
    (size: const Size(390, 844), scale: 2.0, titles: false),
  ]) {
    testWidgets(
      '${fixture.size} 字体${fixture.scale} ${fixture.titles ? '标题' : '编号'}选集缩小同一纹理、定位当前集，返回只关闭面板',
      (tester) async {
        final size = fixture.size;
        final longDrama = size.width == 390 && fixture.scale == 2;
        final count = longDrama ? 300 : 70;
        final currentIndex = longDrama ? 275 : 35;
        final lastIndex = longDrama ? 299 : 69;
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final series = ShortplaySeries(
          id: 's',
          title: '测试剧',
          intro: List.filled(30, '很长的剧情介绍。').join(),
          tags: const ['悬疑', '玄学'],
        );
        final environment = FakeEnvironment();
        final route = Get.put<ShortplayPlayerRouteController>(
          PanelRoute(series, environment: environment),
        );
        route.isVisible.value = true;
        route.nativeReady.value = true;
        route.selectedSeries.value = series;
        route.episodes.assignAll(
          List.generate(
            count,
            (i) => ShortplayEpisode(
              seriesId: 's',
              videoId: 'v$i',
              index: i,
              title: fixture.titles ? '有效标题$i' : '整剧简介',
            ),
          ),
        );
        final native = FakePlayer();
        final player = ShortplayPlaybackController(
          native: native,
          acquire: () async => true,
          release: () async {},
          awake: (_) async {},
        );
        route.playback.value = player;
        await route.selectEpisode(currentIndex);
        native.event('progress', {
          'positionMs': 10000,
          'durationMs': 68000,
          'bufferedMs': 40000,
        });
        addTearDown(() async {
          await tester.runAsync(route.close);
          Get.reset();
          await native.stream.close();
        });
        await tester.pumpWidget(
          GetMaterialApp(
            theme: ThemeData(
              brightness: size.width == 320
                  ? Brightness.light
                  : Brightness.dark,
            ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(fixture.scale),
                padding: size.width > size.height
                    ? const EdgeInsets.fromLTRB(44, 0, 44, 21)
                    : EdgeInsets.zero,
              ),
              child: child!,
            ),
            home: const ShortplayPlayerView(),
          ),
        );
        await tester.pumpAndSettle();
        if (size.width > size.height) {
          final viewport = tester.getRect(
            find.byKey(const ValueKey('shortplay-video-viewport')),
          );
          expect(viewport.height, size.height);
          expect(
            tester.getTopLeft(find.text('测试剧')).dx,
            greaterThanOrEqualTo(44),
          );
          expect(
            tester
                .getTopLeft(
                  find.byKey(const ValueKey('shortplay-toggle-playback')),
                )
                .dx,
            greaterThanOrEqualTo(44),
          );
          expect(
            tester
                .getBottomRight(
                  find.byKey(const ValueKey('shortplay-fullscreen')),
                )
                .dx,
            lessThanOrEqualTo(size.width - 44),
          );
          final calls = List<String>.of(native.calls);
          await tester.tap(
            find.byKey(const ValueKey('shortplay-video-gesture')),
          );
          await tester.pumpAndSettle();
          expect(route.interactions.controlsVisible.value, false);
          expect(player.playing.value, true);
          await tester.tap(
            find.byKey(const ValueKey('shortplay-video-gesture')),
          );
          await tester.pumpAndSettle();
          expect(route.interactions.controlsVisible.value, true);
          expect(native.calls, calls);
          await tester.tap(
            find.byKey(const ValueKey('shortplay-toggle-playback')),
          );
          await tester.pumpAndSettle();
          expect(player.playing.value, false);
          await tester.tap(
            find.byKey(const ValueKey('shortplay-video-gesture')),
          );
          await tester.pumpAndSettle();
          expect(route.interactions.controlsVisible.value, false);
          expect(player.playing.value, false);
          await tester.tap(
            find.byKey(const ValueKey('shortplay-video-gesture')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('shortplay-toggle-playback')),
          );
          await tester.pumpAndSettle();
          expect(player.playing.value, true);
        }
        expect(find.byTooltip('上一集'), findsNothing);
        expect(find.byTooltip('下一集'), findsNothing);
        expect(find.text('悬疑'), findsOneWidget);
        expect(
          tester
              .getRect(find.byKey(const ValueKey('shortplay-video-viewport')))
              .top,
          0,
        );
        if (fixture.scale == 1 && !fixture.titles && size.width == 390) {
          final before = tester.getRect(
            find.byKey(const ValueKey('shortplay-video-frame')),
          );
          final calls = List<String>.of(native.calls);
          final gesture = await tester.startGesture(
            tester.getCenter(
              find.byKey(const ValueKey('shortplay-video-gesture')),
            ),
          );
          await gesture.moveBy(const Offset(0, -20));
          await gesture.moveBy(const Offset(0, -120));
          await tester.pump();
          final dragged = tester.getRect(
            find.byKey(const ValueKey('shortplay-video-frame')),
          );
          expect(dragged.top, lessThan(before.top - 80));
          expect(
            tester
                .getRect(
                  find.byKey(ValueKey('shortplay-page-${currentIndex + 1}')),
                )
                .top,
            lessThan(size.height - 70),
          );
          expect(route.selectedEpisodeIndex, currentIndex);
          expect(native.calls, calls);
          await gesture.cancel();
          await tester.pumpAndSettle();
          expect(route.selectedEpisodeIndex, currentIndex);
          expect(
            tester.getRect(find.byKey(const ValueKey('shortplay-video-frame'))),
            before,
          );
        }
        final swipeDistance =
            tester
                .getSize(find.byKey(const ValueKey('shortplay-video-viewport')))
                .height *
            .72;
        await tester.runAsync(() async {
          await tester.drag(
            find.byKey(const ValueKey('shortplay-video-gesture')),
            Offset(0, -swipeDistance),
          );
          await tester.pumpAndSettle();
          final until = DateTime.now().add(const Duration(seconds: 3));
          while (route.isSwitchingEpisode.value &&
              DateTime.now().isBefore(until)) {
            await Future<void>.delayed(Duration.zero);
          }
        });
        await tester.pumpAndSettle();
        expect(route.selectedEpisodeIndex, currentIndex + 1);
        await tester.runAsync(() async {
          await tester.drag(
            find.byKey(const ValueKey('shortplay-video-gesture')),
            Offset(0, swipeDistance),
          );
          await tester.pumpAndSettle();
          final until = DateTime.now().add(const Duration(seconds: 3));
          while (route.isSwitchingEpisode.value &&
              DateTime.now().isBefore(until)) {
            await Future<void>.delayed(Duration.zero);
          }
        });
        await tester.pumpAndSettle();
        expect(route.selectedEpisodeIndex, currentIndex);
        // 每次创建都由本集事件给出时间轴，不能依赖上一次会话的缓存值。
        native.event('progress', {
          'positionMs': 10000,
          'durationMs': 68000,
          'bufferedMs': 40000,
        });
        await tester.pump();
        if (fixture.scale == 1 && !fixture.titles && size.width == 390) {
          final seekGesture = await tester.startGesture(
            tester.getCenter(find.byKey(const ValueKey('shortplay-progress'))),
          );
          await seekGesture.moveBy(const Offset(35, 0));
          await tester.pump();
          expect(route.interactions.gestureActive.value, true);
          native.event('completed', true);
          await tester.pump();
          expect(route.selectedEpisodeIndex, currentIndex);
          await tester.runAsync(() async {
            await seekGesture.up();
            await Future<void>.delayed(Duration.zero);
          });
          await tester.pumpAndSettle();
          expect(route.selectedEpisodeIndex, currentIndex);
          expect(player.playing.value, true);
          await tester.tap(
            find.byKey(const ValueKey('shortplay-video-gesture')),
          );
          await tester.pumpAndSettle();
          expect(player.playing.value, false);
          final beforeGesture = route.selectedEpisodeIndex;
          await tester.runAsync(() async {
            await tester.drag(
              find.byKey(const ValueKey('shortplay-video-gesture')),
              const Offset(100, 0),
            );
            await Future<void>.delayed(Duration.zero);
          });
          await tester.pumpAndSettle();
          expect(native.seekPosition, greaterThan(10000));
          expect(route.selectedEpisodeIndex, beforeGesture);
          expect(player.playing.value, false);
          for (final x in [24.0, size.width - 24]) {
            final viewport = tester.getRect(
              find.byKey(const ValueKey('shortplay-video-viewport')),
            );
            for (final direction in [-1, 1]) {
              await tester.runAsync(() async {
                await tester.dragFrom(
                  Offset(x, viewport.center.dy),
                  Offset(0, direction * swipeDistance),
                );
                await tester.pumpAndSettle();
                final until = DateTime.now().add(const Duration(seconds: 3));
                while (route.isSwitchingEpisode.value &&
                    DateTime.now().isBefore(until)) {
                  await Future<void>.delayed(Duration.zero);
                }
              });
              await tester.pumpAndSettle();
              expect(
                route.selectedEpisodeIndex,
                direction < 0 ? beforeGesture + 1 : beforeGesture,
                reason: '左右边缘上下滑动也应切集',
              );
              expect(environment.brightness, .5);
              expect(environment.volume, .4);
            }
          }
          await tester.runAsync(player.pause);
          await tester.pumpAndSettle();
          final createsBeforeOrientation = List<String>.of(native.calls);
          await tester.tap(find.byKey(const ValueKey('shortplay-fullscreen')));
          await tester.pumpAndSettle();
          expect(route.interactions.isLandscape.value, true);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(route.interactions.isLandscape.value, false);
          expect(environment.orientations, [true, false]);
          expect(native.calls, createsBeforeOrientation);
          expect(player.playing.value, false);
          await tester.runAsync(() async {
            await tester.drag(
              find.byKey(const ValueKey('shortplay-video-gesture')),
              Offset(0, -(size.height - 70) * .72),
            );
            await tester.pumpAndSettle();
            final until = DateTime.now().add(const Duration(seconds: 3));
            while (route.isSwitchingEpisode.value &&
                DateTime.now().isBefore(until)) {
              await Future<void>.delayed(Duration.zero);
            }
          });
          await tester.pumpAndSettle();
          expect(route.selectedEpisodeIndex, currentIndex + 1);
          await tester.runAsync(() async {
            await tester.drag(
              find.byKey(const ValueKey('shortplay-video-gesture')),
              Offset(0, swipeDistance),
            );
            await tester.pumpAndSettle();
            final until = DateTime.now().add(const Duration(seconds: 3));
            while (route.isSwitchingEpisode.value &&
                DateTime.now().isBefore(until)) {
              await Future<void>.delayed(Duration.zero);
            }
          });
          await tester.pumpAndSettle();
          expect(route.selectedEpisodeIndex, currentIndex);
          await tester.tap(
            find.byKey(const ValueKey('shortplay-video-gesture')),
          );
          await tester.pumpAndSettle();
          expect(player.playing.value, false);
          await tester.tapAt(tester.getCenter(find.byTooltip('继续播放')));
          await tester.pumpAndSettle();
          expect(player.playing.value, true);
          final episodeBeforeSeek = route.selectedEpisodeIndex;
          await tester.drag(
            find.byKey(const ValueKey('shortplay-progress')),
            const Offset(50, 0),
          );
          await tester.pumpAndSettle();
          expect(route.selectedEpisodeIndex, episodeBeforeSeek);
        }
        final callsBeforePanel = List<String>.of(native.calls);
        final textureElement = tester.element(find.byType(Texture));
        final original = tester.getRect(
          find.byKey(const ValueKey('shortplay-video-frame')),
        );
        await tester.tap(find.byKey(const ValueKey('shortplay-open-episodes')));
        await tester.pumpAndSettle();
        final shrunk = tester.getRect(
          find.byKey(const ValueKey('shortplay-video-frame')),
        );
        final panel = tester.getRect(
          find.byKey(const ValueKey('shortplay-episode-panel')),
        );
        expect(shrunk.width / shrunk.height, closeTo(9 / 16, .001));
        expect(shrunk.width, lessThanOrEqualTo(original.width));
        if (size.width > size.height) {
          expect(shrunk.right, lessThanOrEqualTo(panel.left));
        } else {
          expect(shrunk.bottom, lessThanOrEqualTo(panel.top));
          expect(shrunk.height, lessThan(original.height));
        }
        expect(tester.element(find.byType(Texture)), same(textureElement));
        expect(
          native.calls.where((v) => v == 'create').length,
          fixture.scale == 1 && !fixture.titles && size.width == 390 ? 9 : 3,
        );
        expect(native.calls, callsBeforePanel);
        expect(player.playing.value, true);
        if (longDrama) {
          expect(find.text('271–300'), findsOneWidget);
          expect(
            tester.getRect(find.text('271–300')).center.dx,
            inInclusiveRange(panel.left, panel.right),
          );
        }
        expect(
          find.byKey(ValueKey('shortplay-episode-$currentIndex')),
          findsOneWidget,
        );
        if (fixture.titles) {
          await tester.tap(find.byTooltip('标题选集'));
          await tester.pumpAndSettle();
          expect(
            find.byKey(ValueKey('shortplay-episode-$currentIndex')),
            findsOneWidget,
          );
        } else {
          expect(find.byTooltip('标题选集'), findsNothing);
        }
        await tester.ensureVisible(find.text('展开简介'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('展开简介'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('shortplay-episode-panel')),
          findsNothing,
        );
        expect(
          tester.getRect(find.byKey(const ValueKey('shortplay-video-frame'))),
          original,
        );
        expect(player.playing.value, true);
        await tester.tap(find.byKey(const ValueKey('shortplay-open-episodes')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text(longDrama ? '271–300' : '61–70'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(longDrama ? '271–300' : '61–70'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(ValueKey('shortplay-episode-$lastIndex')),
          56,
          scrollable: find
              .descendant(
                of: find.byKey(const ValueKey('shortplay-episode-panel')),
                matching: find.byType(Scrollable),
              )
              .last,
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(ValueKey('shortplay-episode-$lastIndex')),
          );
          final deadline = DateTime.now().add(const Duration(seconds: 3));
          while (route.isSwitchingEpisode.value &&
              DateTime.now().isBefore(deadline)) {
            await Future<void>.delayed(Duration.zero);
          }
        });
        await tester.pumpAndSettle();
        expect(route.selectedEpisodeIndex, lastIndex);
        expect(
          find.byKey(const ValueKey('shortplay-episode-panel')),
          findsNothing,
        );
        expect(
          native.calls.where((v) => v == 'create').length,
          fixture.scale == 1 && !fixture.titles && size.width == 390 ? 10 : 4,
        );
        expect(tester.takeException(), isNull);
        if (fixture.scale == 1 && !fixture.titles && size.width == 390) {
          final before = List<String>.of(native.calls);
          await tester.drag(
            find.byKey(const ValueKey('shortplay-video-gesture')),
            const Offset(0, -120),
          );
          await tester.pump();
          expect(route.selectedEpisodeIndex, lastIndex);
          expect(native.calls, before);
          expect(find.text('已经是最后一集'), findsOneWidget);
          await tester.pump(const Duration(seconds: 3));
          await tester.runAsync(() => route.selectEpisode(currentIndex));
          await tester.pumpAndSettle();
          final creates = native.calls.where((call) => call == 'create').length;
          final pause = await tester.runAsync(() async => Completer<void>());
          native.pendingPause = pause;
          addTearDown(() {
            if (!pause!.isCompleted) pause.complete();
          });
          // 原生停止尚未确认时连续翻两页，旧纹理保持在原页，不移到新页。
          for (var offset = 1; offset <= 2; offset++) {
            await tester.runAsync(() async {
              await tester.drag(
                find.byKey(const ValueKey('shortplay-video-gesture')),
                Offset(0, -(size.height - 70) * .72),
              );
              await settleEpisodePage(tester);
            });
            expect(route.selectedEpisodeIndex, currentIndex + offset);
            expect(player.renderEpisodeId.value, 'v$currentIndex');
            expect(player.textureId.value, 12);
            expect(
              native.calls.where((call) => call == 'create').length,
              creates,
            );
            expect(
              tester
                  .getRect(find.byKey(const ValueKey('shortplay-video-frame')))
                  .bottom,
              lessThanOrEqualTo(.01),
            );
          }
          await tester.runAsync(() async {
            native.pendingPause = null;
            pause!.complete();
            final deadline = DateTime.now().add(const Duration(seconds: 3));
            while (route.isSwitchingEpisode.value &&
                DateTime.now().isBefore(deadline)) {
              await Future<void>.delayed(Duration.zero);
            }
          });
          await tester.pumpAndSettle();
          expect(player.renderEpisodeId.value, 'v${currentIndex + 2}');
          expect(
            native.calls.where((call) => call == 'create').length,
            creates + 1,
          );
          native.failDispose = true;
          addTearDown(() => native.failDispose = false);
          await tester.runAsync(() async {
            await tester.drag(
              find.byKey(const ValueKey('shortplay-video-gesture')),
              Offset(0, -(size.height - 70) * .72),
            );
            await settleEpisodePage(tester);
            final deadline = DateTime.now().add(const Duration(seconds: 3));
            while (route.isSwitchingEpisode.value &&
                DateTime.now().isBefore(deadline)) {
              await Future<void>.delayed(Duration.zero);
            }
          });
          await tester.pumpAndSettle();
          expect(route.selectedEpisodeIndex, currentIndex + 3);
          expect(player.renderEpisodeId.value, 'v${currentIndex + 2}');
          final viewport = tester.getRect(
            find.byKey(const ValueKey('shortplay-video-viewport')),
          );
          expect(viewport.contains(tester.getCenter(find.text('重新播放'))), true);
          await tester.runAsync(() async {
            await tester.binding.handlePopRoute();
            // handlePopRoute 不等待页面异步清理；给停止失败的 Future 完成回调。
            await Future<void>.delayed(Duration.zero);
          });
          await tester.pumpAndSettle();
          expect(route.selectedEpisodeIndex, -1);
          expect(viewport.contains(tester.getCenter(find.text('重试返回'))), true);
        }
        debugDefaultTargetPlatformOverride = null;
      },
    );
  }
}
