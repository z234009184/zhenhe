import 'dart:async';
import 'dart:io';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_player_route_controller.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_player_view.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_device.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_shortplay_api.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_transport.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_library_service.dart';
import 'package:zhenhe/app/services/media_playback_coordinator.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:integration_test/integration_test.dart';
import 'package:window_manager/window_manager.dart';

class ProbeRoute extends ShortplayPlayerRouteController {
  ProbeRoute({
    required super.series,
    required super.api,
    required super.library,
  });
  @override
  void onReady() {}
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('桌面正式后端与页面完成播放、切集、历史和退出', (tester) async {
    await windowManager.ensureInitialized();
    final directory = await Directory.systemTemp.createTemp('shortplay-route-');
    final storage = GetStorage('desktop_route', directory.path);
    await storage.initStorage;
    final api = HongguoShortplayApi(
      transport: HongguoTransport(
        dio: Dio(),
        device: HongguoDevice(storage: storage),
      ),
    );
    final page = await api.fetchCatalog(
      category: ShortplayCategory.recommend,
      audience: ShortplayAudience.all,
      cancelToken: CancelToken(),
    );
    expect(page.items.isNotEmpty, isTrue);
    final library = ShortplayLibraryService(
      storage: storage,
      identity: () => null,
      historyEnabled: () => true,
    );
    final coordinator = Get.put(MediaPlaybackCoordinator());
    await coordinator.initialize();
    var c = Get.put<ShortplayPlayerRouteController>(
      ProbeRoute(series: page.items.first, api: api, library: library),
    );
    addTearDown(() async {
      await c.close();
      Get.reset();
      library.onClose();
      await storage.erase();
      await directory.delete(recursive: true);
    });
    await tester.pumpWidget(GetMaterialApp(home: const ShortplayPlayerView()));
    unawaited(c.open());
    Future<void> waitReady() async {
      final end = DateTime.now().add(const Duration(seconds: 60));
      while (DateTime.now().isBefore(end)) {
        await tester.pump();
        final p = c.playback.value;
        if (p?.firstFrame.value == true &&
            !p!.isBusy.value &&
            !c.isSwitchingEpisode.value &&
            !c.opening.value) {
          return;
        }
        if (!c.opening.value && c.openError.value.isNotEmpty) {
          fail('打开失败：${c.openError.value}');
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      fail('正式后端首帧等待超时：${c.playback.value?.message.value}');
    }

    await waitReady();
    final player = c.playback.value!;
    expect(player.renderSurface.value?.video, isNotNull);
    await player.seek(const Duration(seconds: 10));
    await player.setVolume(.3);
    await c.settings.setSpeed(1.5);
    await Future<void>.delayed(const Duration(seconds: 2));
    expect(player.positionMs.value, greaterThanOrEqualTo(9000));
    await player.pause();
    await c.flushPlaybackRecord();
    final record = library.resumeRecord(page.items.first.id);
    expect(record, isNotNull);
    expect(player.supportsPreparation, isFalse);
    expect(c.prewarm, isNull);
    if (c.episodes.length > 1) {
      unawaited(c.nextEpisode());
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await waitReady();
      expect(c.selectedEpisodeIndex, 1);
      expect(player.resourceStats['activePlayers'], 1);
    }
    await player.seek(const Duration(seconds: 12));
    await Future<void>.delayed(const Duration(seconds: 1));
    await player.pause();
    await c.flushPlaybackRecord();
    final saved = library.resumeRecord(page.items.first.id)!;
    expect(saved.positionMs, greaterThanOrEqualTo(11000));
    await c.close();
    expect(player.hasSession, isFalse);
    expect(player.resourceStats['activePlayers'], 0);
    await tester.pumpWidget(const SizedBox.shrink());
    await Get.delete<ShortplayPlayerRouteController>(force: true);
    c = Get.put<ShortplayPlayerRouteController>(
      ProbeRoute(
        series: page.items.first,
        api: HongguoShortplayApi(
          transport: HongguoTransport(
            dio: Dio(),
            device: HongguoDevice(storage: storage),
          ),
        ),
        library: library,
      ),
    );
    await tester.pumpWidget(GetMaterialApp(home: const ShortplayPlayerView()));
    unawaited(c.open());
    await waitReady();
    expect(c.selectedEpisodeIndex, saved.episodeIndex);
    expect(
      c.playback.value!.positionMs.value,
      greaterThanOrEqualTo(saved.positionMs - 2000),
    );
    await c.close();
    await tester.pumpWidget(const SizedBox.shrink());
  }, timeout: const Timeout(Duration(minutes: 4)));
}
