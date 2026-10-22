import 'dart:async';

import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_validation_controller.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_validation_view.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api.dart';
import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class _ProbeNative extends MethodChannelShortplayNative {
  @override
  Future<NativeCapabilities> probe() async => const NativeCapabilities(
    platform: 'android',
    abi: 'arm64-v8a',
    pageSize: 4096,
    cryptoAvailable: true,
  );

  @override
  Future<String> sign(String payload) async => 'fixture-signature';
}

class _ResolveRequest {
  _ResolveRequest(this.episode, this.token);

  final ShortplayEpisode episode;
  final CancelToken token;
  final completer = Completer<ShortplayMediaSource>();
}

class _SwitchApi implements ShortplayApi {
  final resolves = <_ResolveRequest>[];

  @override
  Future<List<ShortplaySeries>> fetchSeries({
    required CancelToken cancelToken,
  }) async => const [];

  @override
  Future<List<ShortplayEpisode>> fetchEpisodes(
    String seriesId, {
    required CancelToken cancelToken,
  }) async => const [];

  @override
  Future<ShortplayMediaSource> resolve(
    ShortplayEpisode episode, {
    required CancelToken cancelToken,
  }) {
    final request = _ResolveRequest(episode, cancelToken);
    resolves.add(request);
    return request.completer.future;
  }

  @override
  void dispose() {}
}

class _NativeSession {
  const _NativeSession({
    required this.requestId,
    required this.generation,
    required this.playerId,
    required this.url,
  });

  final String requestId;
  final int generation;
  final int playerId;
  final String url;
}

class _SwitchNative implements ShortplayPlayback {
  final eventsController = StreamController<NativePlaybackEvent>.broadcast(
    sync: true,
  );
  final sessions = <_NativeSession>[];
  final activePlayerIds = <int>{};
  int maxActivePlayers = 0;
  int _nextPlayerId = 1;

  @override
  Stream<NativePlaybackEvent> get events => eventsController.stream;

  @override
  Future<NativePlaybackHandle> create({
    required String requestId,
    required int generation,
    required String url,
    required String keyHex,
  }) async {
    final playerId = _nextPlayerId++;
    final session = _NativeSession(
      requestId: requestId,
      generation: generation,
      playerId: playerId,
      url: url,
    );
    sessions.add(session);
    activePlayerIds.add(playerId);
    maxActivePlayers = maxActivePlayers < activePlayerIds.length
        ? activePlayerIds.length
        : maxActivePlayers;
    emit(session, 'firstFrame', true);
    return NativePlaybackHandle(playerId, playerId + 100);
  }

  @override
  Future<void> cancelCreate(String requestId) async {}

  @override
  Future<void> play(int playerId) async {
    final session = sessions.singleWhere((item) => item.playerId == playerId);
    emit(session, 'playing', true);
  }

  @override
  Future<void> pause(int playerId) async {
    final session = sessions.singleWhere((item) => item.playerId == playerId);
    emit(session, 'playing', false);
  }

  @override
  Future<void> seek(int playerId, int positionMs) async {}

  @override
  Future<void> setSpeed(int id, double speed) async {}
  @override
  Future<void> dispose(int playerId) async {
    activePlayerIds.remove(playerId);
  }

  @override
  Future<Map<String, int>> resourceStats() async => {
    'activePlayers': activePlayerIds.length,
    'pendingCreates': 0,
    'openStreams': activePlayerIds.length,
    'activeRequests': activePlayerIds.length,
    'activeTextures': activePlayerIds.length,
  };

  void emit(_NativeSession session, String type, [Object? value]) {
    eventsController.add(
      NativePlaybackEvent(
        requestId: session.requestId,
        generation: session.generation,
        playerId: session.playerId,
        type: type,
        value: value,
      ),
    );
  }
}

const _series = ShortplaySeries(id: 'series', title: '切集测试');
const _episodes = [
  ShortplayEpisode(
    seriesId: 'series',
    videoId: 'video-1',
    index: 0,
    title: '第一集',
  ),
  ShortplayEpisode(
    seriesId: 'series',
    videoId: 'video-2',
    index: 1,
    title: '第二集',
  ),
  ShortplayEpisode(
    seriesId: 'series',
    videoId: 'video-3',
    index: 2,
    title: '第三集',
  ),
];

ShortplayMediaSource _sourceFor(ShortplayEpisode episode) =>
    ShortplayMediaSource(
      url: Uri.parse('https://private.invalid/${episode.videoId}'),
      keyHex: '0123456789abcdef0123456789abcdef',
      codec: 'h264',
    );

Future<void> _waitUntil(bool Function() condition) async {
  for (var i = 0; i < 100; i++) {
    if (condition()) return;
    await Future<void>.delayed(Duration.zero);
  }
  fail('等待异步状态超时');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _SwitchApi api;
  late _SwitchNative native;
  late ShortplayValidationController controller;

  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    api = _SwitchApi();
    native = _SwitchNative();
    controller = ShortplayValidationController(
      native: _ProbeNative(),
      api: api,
    );
    controller.playback.value = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    await controller.enterTab();
    await controller.checkNativeLibraries();
    controller.selectedSeries.value = _series;
    controller.episodes.assignAll(_episodes);
  });

  tearDown(() async {
    await controller.close();
    await native.eventsController.close();
    Get.reset();
  });

  test('快速选择1到2到3且解析逆序迟到时只创建最后一集播放器', () async {
    final first = controller.selectEpisode(0);
    await _waitUntil(() => api.resolves.length == 1);
    final second = controller.selectEpisode(1);
    await _waitUntil(() => api.resolves.length == 2);
    final third = controller.selectEpisode(2);
    await _waitUntil(() => api.resolves.length == 3);

    api.resolves[2].completer.complete(_sourceFor(_episodes[2]));
    await third;
    api.resolves[1].completer.complete(_sourceFor(_episodes[1]));
    api.resolves[0].completer.complete(_sourceFor(_episodes[0]));
    await Future.wait([first, second]);

    expect(native.sessions.map((item) => item.url), [contains('video-3')]);
    expect(controller.selectedEpisode.value?.videoId, 'video-3');
    expect(native.maxActivePlayers, 1);
    expect(controller.isSwitchingEpisode.value, isFalse);
  });

  test('旧播放器进度和完成事件不能覆盖新集且当前完成不自动连播', () async {
    final first = controller.selectEpisode(0);
    await _waitUntil(() => api.resolves.length == 1);
    api.resolves[0].completer.complete(_sourceFor(_episodes[0]));
    await first;
    final oldSession = native.sessions.single;

    final second = controller.selectEpisode(1);
    await _waitUntil(() => api.resolves.length == 2);
    api.resolves[1].completer.complete(_sourceFor(_episodes[1]));
    await second;
    final currentSession = native.sessions.last;
    final resolveCount = api.resolves.length;

    native.emit(oldSession, 'progress', {
      'positionMs': 45000,
      'durationMs': 60000,
    });
    native.emit(oldSession, 'completed', true);
    expect(controller.selectedEpisode.value?.videoId, 'video-2');
    expect(controller.playback.value!.positionMs.value, isNot(45000));
    expect(controller.playback.value!.playing.value, isTrue);

    native.emit(currentSession, 'completed', true);
    await Future<void>.delayed(Duration.zero);
    expect(api.resolves, hasLength(resolveCount));
    expect(controller.selectedEpisode.value?.videoId, 'video-2');
  });

  test('首末集禁用越界切换且不会发起解析', () async {
    final first = controller.selectEpisode(0);
    await _waitUntil(() => api.resolves.length == 1);
    api.resolves.single.completer.complete(_sourceFor(_episodes[0]));
    await first;

    expect(controller.canSelectPrevious, isFalse);
    await controller.previousEpisode();
    await controller.selectEpisode(-1);
    expect(api.resolves, hasLength(1));

    final last = controller.selectEpisode(2);
    await _waitUntil(() => api.resolves.length == 2);
    api.resolves.last.completer.complete(_sourceFor(_episodes[2]));
    await last;
    expect(controller.canSelectNext, isFalse);
    await controller.nextEpisode();
    await controller.selectEpisode(_episodes.length);
    expect(api.resolves, hasLength(2));
  });

  test('播放失败后重试只重新解析当前集一次', () async {
    final first = controller.selectEpisode(1);
    await _waitUntil(() => api.resolves.length == 1);
    api.resolves.single.completer.completeError(
      const ShortplayApiException('资源：fixture失败'),
    );
    await first;
    expect(native.sessions, isEmpty);

    final retry = controller.retrySelectedEpisode();
    await _waitUntil(() => api.resolves.length == 2);
    expect(api.resolves.map((item) => item.episode.videoId), [
      'video-2',
      'video-2',
    ]);
    api.resolves.last.completer.complete(_sourceFor(_episodes[1]));
    await retry;

    expect(native.sessions, hasLength(1));
    expect(controller.selectedEpisode.value?.videoId, 'video-2');
  });

  test('切集中关闭会取消全部待处理解析且迟到结果不能创建播放器', () async {
    final first = controller.selectEpisode(0);
    await _waitUntil(() => api.resolves.length == 1);
    final second = controller.selectEpisode(1);
    await _waitUntil(() => api.resolves.length == 2);

    await controller.close();
    for (final request in api.resolves) {
      expect(request.token.isCancelled, isTrue);
      request.completer.complete(_sourceFor(request.episode));
    }
    await Future.wait([first, second]);

    expect(native.sessions, isEmpty);
    expect(controller.playback.value!.hasSession, isFalse);
    expect(controller.isSwitchingEpisode.value, isFalse);
  });

  testWidgets('播放时选集面板仍可操作且首末集按钮状态明确', (tester) async {
    await tester.runAsync(() async {
      final starting = controller.selectEpisode(0);
      await _waitUntil(() => api.resolves.length == 1);
      api.resolves.single.completer.complete(_sourceFor(_episodes[0]));
      await starting;
    });
    Get.put(controller);

    await tester.pumpWidget(
      const GetMaterialApp(home: ShortplayValidationView()),
    );
    await tester.pump();

    expect(find.text('选集'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(
            find.byKey(const ValueKey('shortplay-previous-episode')),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<IconButton>(
            find.byKey(const ValueKey('shortplay-next-episode')),
          )
          .onPressed,
      isNotNull,
    );
    expect(
      tester
          .widgetList<ChoiceChip>(find.byType(ChoiceChip))
          .every((chip) => chip.onSelected != null),
      isTrue,
    );
    debugDefaultTargetPlatformOverride = null;
  });
}
