import 'dart:async';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/data/shortplay/shortplay_playback_record.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_player_route_controller.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api.dart';
import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class Probe extends MethodChannelShortplayNative {
  int calls = 0;
  @override
  Future<NativeCapabilities> probe() async {
    calls++;
    return const NativeCapabilities(
      platform: 'ios',
      abi: 'arm64',
      pageSize: 16384,
      cryptoAvailable: true,
    );
  }

  @override
  Future<String> sign(String payload) async => 'fixture';
}

class EpisodesApi implements ShortplayApi {
  final result = Completer<List<ShortplayEpisode>>();
  final requested = Completer<void>();
  final resolves = <String>[];
  @override
  Future<List<ShortplaySeries>> fetchSeries({
    required CancelToken cancelToken,
  }) async => [];
  @override
  Future<List<ShortplayEpisode>> fetchEpisodes(
    String id, {
    required CancelToken cancelToken,
  }) {
    if (!requested.isCompleted) requested.complete();
    return result.future;
  }

  @override
  Future<ShortplayMediaSource> resolve(
    ShortplayEpisode episode, {
    required CancelToken cancelToken,
  }) async {
    resolves.add(episode.videoId);
    throw const ShortplayApiException('测试终止在解析边界');
  }

  @override
  void dispose() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('danbo/shortplay_playback');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => call.method == 'debugResourceStats'
          ? {
              'activePlayers': 0,
              'pendingCreates': 0,
              'openStreams': 0,
              'activeRequests': 0,
              'activeTextures': 0,
            }
          : null,
    );
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });
  const series = ShortplaySeries(id: 's', title: '剧');
  const episodes = [
    ShortplayEpisode(seriesId: 's', videoId: 'first', index: 0, title: '1'),
  ];
  test('分享首集参数覆盖第十集历史位置', () async {
    final api = EpisodesApi()
      ..result.complete(
        List.generate(
          10,
          (i) => ShortplayEpisode(
            seriesId: 's',
            videoId: 'v$i',
            index: i,
            title: '${i + 1}',
          ),
        ),
      );
    final c = ShortplayPlayerRouteController(
      series: series,
      api: api,
      native: Probe(),
      request: const ShortplayPlayerRequest(
        series: series,
        episodeIndex: 0,
        initialPositionMs: 0,
        resumeRecord: ShortplayPlaybackRecord(
          series: series,
          episodeId: 'v9',
          episodeIndex: 9,
          episodeCount: 10,
          positionMs: 25000,
          durationMs: 68000,
          updatedAtMs: 1,
        ),
      ),
    );
    await c.open();
    expect(c.selectedEpisodeIndex, 0);
    expect(api.resolves, ['v0']);
    await c.close();
  });
  test('后台期间目录才返回时不开始解析播放', () async {
    final api = EpisodesApi();
    final c = ShortplayPlayerRouteController(
      series: series,
      api: api,
      native: Probe(),
    );
    final opening = c.open();
    await api.requested.future;
    c.didChangeAppLifecycleState(AppLifecycleState.paused);
    api.result.complete(episodes);
    await opening;
    expect(api.resolves, isEmpty);
    c.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await Future<void>.delayed(Duration.zero);
    expect(api.resolves, ['first']);
    await c.close();
  });
  test('打开路由自动准备并解析首集，无需手动自检', () async {
    final api = EpisodesApi()..result.complete(episodes);
    final c = ShortplayPlayerRouteController(
      series: series,
      api: api,
      native: Probe(),
    );
    await c.open();
    expect(api.resolves, ['first']);
    expect(c.selectedEpisode.value?.videoId, 'first');
    await c.close();
  });
  test('加载剧集中退出，迟到目录不得触发播放', () async {
    final api = EpisodesApi();
    final c = ShortplayPlayerRouteController(
      series: series,
      api: api,
      native: Probe(),
    );
    final opening = c.open();
    await api.requested.future;
    await c.close();
    api.result.complete(episodes);
    await opening;
    expect(api.resolves, isEmpty);
    expect(c.episodes, isEmpty);
  });
  test('无效路由参数与桌面禁止加载原生库', () async {
    final probe = Probe();
    final bad = ShortplayPlayerRouteController(series: null, native: probe);
    await bad.open();
    expect(bad.openError.value, isNotEmpty);
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final desktop = ShortplayPlayerRouteController(
      series: series,
      native: probe,
    );
    await desktop.open();
    expect(desktop.openError.value, isNotEmpty);
    expect(probe.calls, 0);
    await bad.close();
    await desktop.close();
  });
}
