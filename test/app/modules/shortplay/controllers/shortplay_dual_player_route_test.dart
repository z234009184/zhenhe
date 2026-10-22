import 'dart:async';
import 'package:get/get.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' hide Route;
import 'package:flutter_test/flutter_test.dart';
import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'shortplay_prewarm_route_test.dart' show Route, settle;
import 'shortplay_cache_first_test.dart' show CacheApi, series, episodes;
import '../../../services/shortplay/shortplay_prewarm_service_test.dart'
    show Bridge;

class MultiPlayer implements ShortplayPlayback, ShortplayMutedPlayback {
  final stream = StreamController<NativePlaybackEvent>.broadcast(sync: true);
  final sessions = <int, ({String request, int generation})>{};
  final audible = <int>{};
  final muted = <int>{};
  int sequence = 0, maxCount = 0;
  bool failMuted = false;
  Completer<void>? unmuteGate;
  Completer<void>? disposeGate;
  final created = <int>[];
  void event(int id, String type, [Object? value]) {
    final s = sessions[id];
    if (s != null) {
      stream.add(
        NativePlaybackEvent(
          requestId: s.request,
          generation: s.generation,
          playerId: id,
          type: type,
          value: value,
        ),
      );
    }
  }

  @override
  Stream<NativePlaybackEvent> get events => stream.stream;
  @override
  Future<NativePlaybackHandle> create({
    required String requestId,
    required int generation,
    required String url,
    required String keyHex,
  }) async {
    final id = ++sequence;
    sessions[id] = (request: requestId, generation: generation);
    created.add(id);
    maxCount = maxCount > sessions.length ? maxCount : sessions.length;
    event(id, 'created', id);
    event(id, 'firstFrame', true);
    return NativePlaybackHandle(id, id);
  }

  @override
  Future<void> setMuted(int id, bool value) async {
    if (!value && unmuteGate != null) await unmuteGate!.future;
    if (failMuted && value) throw Exception('fixture');
    if (value) {
      muted.add(id);
      audible.remove(id);
    } else {
      muted.remove(id);
    }
  }

  @override
  Future<void> play(int id) async {
    if (!muted.contains(id)) audible.add(id);
    expect(audible.length, lessThanOrEqualTo(1));
    event(id, 'playing', true);
  }

  @override
  Future<void> pause(int id) async {
    audible.remove(id);
    event(id, 'playing', false);
  }

  @override
  Future<void> seek(int id, int ms) async {
    event(id, 'progress', {'positionMs': ms});
  }

  @override
  Future<void> setSpeed(int id, double speed) async {}
  @override
  Future<void> dispose(int id) async {
    await disposeGate?.future;
    sessions.remove(id);
    muted.remove(id);
    audible.remove(id);
  }

  @override
  Future<void> cancelCreate(String id) async {
    for (final key in sessions.keys.toList()) {
      if (sessions[key]!.request == id) await dispose(key);
    }
  }

  @override
  Future<Map<String, int>> resourceStats() async => {
    'activePlayers': sessions.length,
    'activeTextures': sessions.length,
    'pendingCreates': 0,
    'openStreams': sessions.length,
    'activeRequests': 0,
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Route route;
  late Bridge bridge;
  late CacheApi api;
  late MultiPlayer native;
  int owners = 0;
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    bridge = Bridge();
    api = CacheApi();
    native = MultiPlayer();
    owners = 0;
    route = Route(api: api, prewarmNative: bridge);
    route.onInit();
    route.playback.value = ShortplayPlaybackController(
      native: native,
      acquire: () async {
        owners++;
        expect(owners, 1);
        return true;
      },
      release: () async {
        owners--;
      },
      awake: (_) async {},
    );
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
  test('下一集静音预备，切集不再创建，任何时刻最多两个且仅一个声音', () async {
    await route.selectEpisode(0);
    await settle();
    expect(native.sessions.length, 2);
    expect(native.audible.length, 1);
    expect(owners, 1);
    final ready = route.prepared.preview.value;
    expect(ready, isNotNull);
    final texture = ready!.textureId.value;
    await route.selectEpisode(1);
    await settle();
    expect(identical(route.playback.value, ready), true);
    expect(route.playback.value!.textureId.value, texture);
    expect(native.created, hasLength(2));
    expect(native.maxCount, 2);
    expect(native.audible.length, 1);
    expect(owners, 1);
    await route.close();
    expect(native.sessions, isEmpty);
    expect(owners, 0);
  });
  test('预备失败后下一集仍走普通播放', () async {
    native.failMuted = true;
    await route.selectEpisode(0);
    await settle();
    expect(route.prepared.preview.value, isNull);
    await route.selectEpisode(1);
    await settle();
    expect(route.playback.value!.playing.value, true);
    expect(native.maxCount, lessThanOrEqualTo(2));
  });
  test('预备交接失败时保留用户最新暂停意图', () async {
    await route.selectEpisode(0);
    await settle();
    final ready = route.prepared.preview.value!;
    final gate = native.unmuteGate = Completer<void>();
    final switching = route.selectEpisode(1);
    await settle();
    expect(identical(route.playback.value, ready), true);
    await ready.pause();
    gate.completeError(StateError('handoff fixture'));
    await switching;
    expect(route.playback.value!.firstFrame.value, true);
    expect(route.playback.value!.wantsToPlay, false);
    expect(native.audible, isEmpty);
  });
  test('后台释放预备且前台当前集仍能继续，内存告警不新增', () async {
    await route.selectEpisode(0);
    await settle();
    expect(native.sessions.length, 2);
    route.didChangeAppLifecycleState(AppLifecycleState.paused);
    await settle();
    expect(native.sessions.length, 1);
    expect(native.audible, isEmpty);
    route.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await settle();
    expect(native.audible.length, 1);
    route.didHaveMemoryPressure();
    await settle();
    expect(native.sessions.length, 1);
    expect(route.prepared.preview.value, isNull);
  });
}
