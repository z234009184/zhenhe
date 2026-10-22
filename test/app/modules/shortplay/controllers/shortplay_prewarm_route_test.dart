import 'dart:async';
import 'package:get/get.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_player_route_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../../services/shortplay/shortplay_prewarm_service_test.dart'
    show Bridge;
import 'shortplay_cache_first_test.dart' show CacheApi, series, episodes;
import 'shortplay_playback_controller_test.dart' show FakePlayer;
import 'shortplay_player_route_controller_test.dart' show Probe;
import 'shortplay_interaction_controller_test.dart' show FakeEnvironment;

class FailingWarmPlayer extends FakePlayer {
  bool failWarm = true, failFresh = false;
  VoidCallback? onFailure;
  @override
  Future<NativePlaybackHandle> create({
    required String requestId,
    required int generation,
    required String url,
    required String keyHex,
  }) async {
    loadError = failWarm && Uri.parse(url).fragment.startsWith('danbo-prewarm-')
        ? {'code': -11800}
        : failFresh && !failWarm
        ? {'code': -11800}
        : null;
    if (loadError != null) {
      failWarm = false;
      onFailure?.call();
    }
    return super.create(
      requestId: requestId,
      generation: generation,
      url: url,
      keyHex: keyHex,
    );
  }
}

class Route extends ShortplayPlayerRouteController {
  Route({required super.api, required super.prewarmNative})
    : super(series: series, native: Probe(), environment: FakeEnvironment());
  @override
  void onReady() {}
}

Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Route route;
  late Bridge bridge;
  late CacheApi api;
  late FakePlayer native;
  late ShortplayPlaybackController player;
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    bridge = Bridge();
    api = CacheApi();
    native = FakePlayer();
    route = Route(api: api, prewarmNative: bridge);
    route.onInit();
    player = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    route.playback.value = player;
    route.isVisible.value = route.nativeReady.value = true;
    route.selectedSeries.value = series;
    route.episodes.assignAll(episodes);
    bridge.changes.add(ShortplayNetwork.wifi);
  });
  tearDown(() async {
    await route.close();
    route.onClose();
    await native.stream.close();
    await bridge.changes.close();
    debugDefaultTargetPlatformOverride = null;
  });
  test('当前首帧后预热下一集，切集消耗隔离来源不再解析', () async {
    await route.selectEpisode(0);
    await settle();
    expect(api.resolved, ['one', 'two']);
    expect(bridge.calls, hasLength(1));
    await route.selectEpisode(1);
    await settle();
    expect(api.resolved, ['one', 'two']);
    expect(player.source.value!.url.fragment, startsWith('danbo-prewarm-'));
    expect(route.prewarm!.hits, 1);
  });
  test('加载中滑动切集取消预热，用已解析原地址立即起播', () async {
    bridge.gate = Completer();
    await route.selectEpisode(0);
    await settle();
    await route.selectEpisode(1).timeout(const Duration(seconds: 1));
    expect(player.renderEpisodeId.value, 'two');
    expect(player.source.value!.url.fragment, isEmpty);
    expect(bridge.cancelled, isNotEmpty);
    bridge.gate!.complete(true);
    await settle();
    expect(route.prewarm!.readyCount, 0);
  });
  test('后台和内存警告清空，内存警告后当前集不重新预热', () async {
    await route.selectEpisode(0);
    await settle();
    expect(route.prewarm!.readyCount, 1);
    route.didHaveMemoryPressure();
    await settle();
    expect(route.prewarm!.readyCount, 0);
    native.event('progress', {'positionMs': 2000, 'durationMs': 68000});
    await settle();
    expect(route.prewarm!.readyCount, 0);
    route.didChangeAppLifecycleState(AppLifecycleState.paused);
    await settle();
    expect(route.prewarm!.readyCount, 0);
  });
  test('暂停停止新增预热，退出清空且迟到原生结果不可回写', () async {
    bridge.gate = Completer();
    await route.selectEpisode(0);
    await settle();
    await player.pause();
    await settle();
    expect(bridge.cancelled, isNotEmpty);
    await route.close();
    bridge.gate!.complete(true);
    await settle();
    expect(route.prewarm!.readyCount, 0);
  });
  test('预热源加载失败自动重新解析一次，最后恢复正常播放', () async {
    await player.stop();
    await native.stream.close();
    native = FailingWarmPlayer();
    player = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    route.playback.value = player;
    await route.selectEpisode(0);
    await settle();
    await route.selectEpisode(1);
    await settle();
    expect(player.firstFrame.value, true);
    expect(player.playing.value, true);
    expect(api.resolved.where((e) => e == 'two'), hasLength(2));
    expect(player.source.value!.url.fragment, isEmpty);
  });
  test('返回上一集复用本次成功来源，不重复请求解析', () async {
    await route.selectEpisode(0);
    await settle();
    await route.selectEpisode(1);
    await settle();
    await route.selectEpisode(0);
    await settle();
    expect(player.firstFrame.value, true);
    expect(api.resolved.where((e) => e == 'one'), hasLength(1));
  });
  Future<FailingWarmPlayer> replacePlayer() async {
    await player.stop();
    await native.stream.close();
    final replacement = FailingWarmPlayer();
    native = replacement;
    player = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    route.playback.value = player;
    return replacement;
  }

  test('自动重新解析最多一次，持续失败仍可退出', () async {
    final replacement = await replacePlayer();
    await route.selectEpisode(0);
    await settle();
    replacement.failFresh = true;
    await route.selectEpisode(1);
    await settle();
    expect(api.resolved.where((e) => e == 'two'), hasLength(2));
    expect(player.firstFrame.value, false);
    expect(player.isBusy.value, false);
    await route.close().timeout(const Duration(seconds: 1));
    expect(player.hasSession, false);
  });
  test('预热失败时用户暂停，自动重新解析不覆盖暂停意图', () async {
    final replacement = await replacePlayer();
    await route.selectEpisode(0);
    await settle();
    replacement.onFailure = () {
      unawaited(player.pause());
    };
    await route.selectEpisode(1);
    await settle();
    expect(player.firstFrame.value, true);
    expect(player.playing.value, false);
    expect(player.wantsToPlay, false);
  });
  test('停止后不复用上一轮播放来源', () async {
    await route.selectEpisode(0);
    await settle();
    await route.stopPlayback();
    await route.selectEpisode(0);
    await settle();
    expect(api.resolved.where((e) => e == 'one'), hasLength(2));
  });
  test('预热失败同时退出，不启动迟到的自动回退', () async {
    final replacement = await replacePlayer();
    await route.selectEpisode(0);
    await settle();
    Future<void>? closing;
    replacement.onFailure = () {
      closing = route.close();
    };
    await route.selectEpisode(1);
    await closing;
    await settle();
    expect(api.resolved.where((e) => e == 'two'), hasLength(1));
    expect(player.hasSession, false);
    expect(player.isBusy.value, false);
  });
}
