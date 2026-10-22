import 'dart:async';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'package:flutter_test/flutter_test.dart';

class FakePlayer implements ShortplayPlayback {
  final stream = StreamController<NativePlaybackEvent>.broadcast(sync: true);
  final calls = <String>[];
  Completer<NativePlaybackHandle>? pendingCreate;
  Completer<void>? pendingPause, pendingPlay, pendingSeek;
  bool failDispose = false, emitFirstFrame = true, closingAfterFailure = false;
  bool failCancel = false;
  bool frameOnSeek = false;
  Map<String, Object>? loadError;
  String? request;
  int generation = 0;
  int? seekPosition;
  void event(String type, [Object? value]) => stream.add(
    NativePlaybackEvent(
      requestId: request!,
      generation: generation,
      playerId: 1,
      type: type,
      value: value,
    ),
  );
  @override
  Stream<NativePlaybackEvent> get events => stream.stream;
  @override
  Future<NativePlaybackHandle> create({
    required String requestId,
    required int generation,
    required String url,
    required String keyHex,
  }) async {
    calls.add('create');
    request = requestId;
    this.generation = generation;
    event('created', 12);
    if (loadError != null) {
      event('error', loadError);
    } else if (emitFirstFrame) {
      event('firstFrame', true);
    }
    return pendingCreate?.future ??
        Future.value(const NativePlaybackHandle(1, 12));
  }

  @override
  Future<void> cancelCreate(String requestId) async {
    calls.add('cancel');
    if (failCancel) {
      closingAfterFailure = true;
      throw const ShortplayNativeException('清理失败');
    }
  }

  @override
  Future<void> play(int id) async {
    calls.add('play');
    event('playing', true);
    await pendingPlay?.future;
  }

  @override
  Future<void> pause(int id) async {
    if (closingAfterFailure) {
      throw const ShortplayNativeException('closing session');
    }
    calls.add('pause');
    await pendingPause?.future;
    event('playing', false);
  }

  @override
  Future<void> seek(int id, int ms) async {
    calls.add('seek');
    seekPosition = ms;
    await pendingSeek?.future;
    if (frameOnSeek) event('firstFrame', true);
  }

  @override
  Future<void> setSpeed(int id, double speed) async {}
  @override
  Future<void> dispose(int id) async {
    calls.add('dispose');
    if (failDispose) {
      closingAfterFailure = true;
      throw const ShortplayNativeException('清理失败');
    }
  }

  @override
  Future<Map<String, int>> resourceStats() async => {
    'activePlayers': 0,
    'pendingCreates': 0,
    'openStreams': 0,
    'activeRequests': 0,
    'activeTextures': 0,
  };
}

Future<ShortplayMediaSource> source(_) async => ShortplayMediaSource(
  url: Uri.parse('https://private.invalid/sentinel'),
  keyHex: '0123456789abcdef0123456789abcdef',
  codec: 'h264',
);
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakePlayer native;
  late ShortplayPlaybackController c;
  late List<bool> awake;
  setUp(() {
    native = FakePlayer();
    awake = [];
    c = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (v) async {
        awake.add(v);
      },
    );
  });
  test('清理确认前画面仍归原剧集，下一次创建后才归新剧集', () async {
    await c.start(source, episodeId: 'first');
    native.pendingPause = Completer<void>();
    final stopping = c.stop();
    await Future<void>.delayed(Duration.zero);
    expect(c.renderEpisodeId.value, 'first');
    expect(c.textureId.value, 12);
    native.pendingPause!.complete();
    await stopping;
    expect(c.renderEpisodeId.value, isNull);
    await c.start(source, episodeId: 'second');
    expect(c.renderEpisodeId.value, 'second');
  });
  tearDown(() => native.stream.close());
  test('create返回前事件不丢，首帧解除遮罩并保持单播放器', () async {
    await c.start(source);
    expect(c.textureId.value, 12);
    expect(c.firstFrame.value, true);
    expect(c.playing.value, true);
    await c.start(source);
    expect(native.calls.where((x) => x == 'create').length, 1);
    await c.stop();
    expect(c.textureId.value, isNull);
  });
  test('时长事件迟到时恢复进度不能归零，已知时长后才裁剪上限', () async {
    await c.start(source);
    await c.seek(const Duration(seconds: 42));
    expect(native.seekPosition, 42000);
    native.event('progress', {'durationMs': 30000});
    await c.seek(const Duration(seconds: 42));
    expect(native.seekPosition, 30000);
    await c.seek(const Duration(seconds: -1));
    expect(native.seekPosition, 0);
    await c.stop();
  });
  test('播完重播定位等待中退后台或暂停，迟到定位不能重新出声', () async {
    for (final background in [true, false]) {
      await c.start(source, episodeId: 'first');
      native.event('completed', true);
      native.pendingSeek = Completer<void>();
      final replay = c.play();
      if (background) {
        await c.onBackground();
      } else {
        await c.pause();
      }
      final plays = native.calls.where((call) => call == 'play').length;
      native.pendingSeek!.complete();
      await replay;
      expect(native.calls.where((call) => call == 'play').length, plays);
      await c.stop();
      native.pendingSeek = null;
      if (background) await c.onForeground();
    }
  });
  test('原生加载错误只保留数值代码，便于定位且不泄露原始参数', () async {
    native.loadError = {
      'code': -11800,
      'causeCode': -12880,
      'url': 'sentinel-private-url',
      'key': 'sentinel-secret-key',
    };
    await c.start(source);
    expect(c.message.value, contains('-11800'));
    expect(c.message.value, contains('-12880'));
    expect(c.message.value, isNot(contains('sentinel')));
    expect(c.hasSession, isFalse);
  });
  test('创建中切走，迟到handle被释放，旧事件不复活', () async {
    native.pendingCreate = Completer<NativePlaybackHandle>();
    final creating = c.start(source);
    await Future<void>.delayed(Duration.zero);
    final stopping = c.stop();
    native.pendingCreate!.complete(const NativePlaybackHandle(1, 12));
    await Future.wait([creating, stopping]);
    native.event('playing', true);
    expect(c.textureId.value, isNull);
    expect(c.playing.value, false);
    expect(native.calls, contains('dispose'));
  });
  test('解析取消不等待迟到响应，退出完成后能重新播放', () async {
    final resolving = Completer<ShortplayMediaSource>();
    final starting = c.start((_) => resolving.future);
    var stopped = false;
    final stopping = c.stop().then((_) => stopped = true);
    await Future<void>.delayed(Duration.zero);
    final stoppedBeforeResponse = stopped;
    // 收尾旧请求，使旧实现也能结束；断言观察的是响应到达前的退出结果。
    resolving.complete(await source(null));
    await Future.wait([starting, stopping]);
    expect(stoppedBeforeResponse, isTrue);
    expect(c.hasSession, isFalse);
    expect(c.textureId.value, isNull);
    await c.start(source);
    expect(c.firstFrame.value, isTrue);
    await c.stop();
  });
  test('恢复位置尚未确认时退出不等待seek，迟到结果不能复活', () async {
    native.emitFirstFrame = false;
    native.pendingSeek = Completer<void>();
    final starting = c.start(source, autoplay: false, initialPositionMs: 42000);
    await Future<void>.delayed(Duration.zero);
    expect(native.seekPosition, 42000);
    var stopped = false;
    final stopping = c.stop().then((_) => stopped = true);
    await Future<void>.delayed(Duration.zero);
    final stoppedBeforeSeek = stopped;
    native.pendingSeek!.complete();
    await Future.wait([starting, stopping]);
    expect(stoppedBeforeSeek, isTrue);
    expect(c.hasSession, isFalse);
    expect(c.playing.value, isFalse);
    expect(native.calls, isNot(contains('play')));
  });
  test('恢复位置等待中收到加载错误立即清理，迟到seek错误被接收', () async {
    native.emitFirstFrame = false;
    native.pendingSeek = Completer<void>();
    var finished = false;
    final starting = c
        .start(source, autoplay: false, initialPositionMs: 42000)
        .then((_) => finished = true);
    await Future<void>.delayed(Duration.zero);
    expect(native.seekPosition, 42000);
    native.event('error', {'code': -11800, 'causeCode': -12880});
    await Future<void>.delayed(Duration.zero);
    final finishedBeforeSeek = finished;
    native.pendingSeek!.completeError(const ShortplayNativeException('定位已取消'));
    await starting;
    expect(finishedBeforeSeek, isTrue);
    expect(c.message.value, contains('-11800'));
    expect(c.hasSession, isFalse);
  });
  test('退出等待pause确认，重复退出共用清理任务，失败可重试', () async {
    await c.start(source);
    native.pendingPause = Completer<void>();
    native.failDispose = true;
    final a = c.stop(), b = c.stop();
    await Future<void>.delayed(Duration.zero);
    expect(c.textureId.value, 12);
    native.pendingPause!.complete();
    await expectLater(a, throwsA(isA<ShortplayNativeException>()));
    await expectLater(b, throwsA(isA<ShortplayNativeException>()));
    expect(c.textureId.value, 12);
    native.failDispose = false;
    await c.stop();
    expect(c.textureId.value, isNull);
    expect(awake.last, false);
  });
  test('首帧超时进入失败并安全释放，默认预算30秒', () async {
    expect(c.firstFrameTimeout, const Duration(seconds: 30));
    final player = FakePlayer()..emitFirstFrame = false;
    final controller = ShortplayPlaybackController(
      native: player,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
      firstFrameTimeout: Duration.zero,
    );
    await controller.start(source);
    expect(controller.message.value, contains('超时'));
    expect(controller.textureId.value, isNull);
    expect(player.calls, contains('dispose'));
    await player.stream.close();
  });
  test('解析和创建中后台往返保留播放意图，手动暂停后不自动恢复', () async {
    final resolving = Completer<ShortplayMediaSource>();
    final task = c.start((_) => resolving.future);
    await c.onBackground();
    await c.onForeground();
    resolving.complete(await source(null));
    await task;
    expect(c.playing.value, true);
    await c.pause();
    await c.onBackground();
    await c.onForeground();
    expect(c.playing.value, false);
    await c.stop();
    native.pendingCreate = Completer<NativePlaybackHandle>();
    final again = c.start(source);
    await Future<void>.delayed(Duration.zero);
    await c.onBackground();
    await c.onForeground();
    native.pendingCreate!.complete(const NativePlaybackHandle(1, 12));
    await again;
    expect(c.playing.value, true);
    await c.stop();
  });
  test('迟到play确认不能在退出完成后重新申请常亮', () async {
    await c.start(source);
    native.pendingPlay = Completer<void>();
    final playing = c.play();
    await c.stop();
    final count = awake.length;
    native.pendingPlay!.complete();
    await playing;
    expect(awake.length, count);
    expect(awake.last, false);
  });
  test('初始化cancel清理失败保留重试入口，不再向closing会话pause', () async {
    native.emitFirstFrame = false;
    native.failCancel = true;
    final player = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
      firstFrameTimeout: Duration.zero,
    );
    await player.start(source);
    expect(player.cleanupPending.value, true);
    expect(player.hasSession, true);
    native.failCancel = false;
    await player.stop();
    expect(player.hasSession, false);
    expect(native.calls.where((c) => c == 'pause'), isEmpty);
  });
  test('新会话续播不能按上一集时长裁剪，未收到进度前缓存时间轴归零', () async {
    await c.start(source, episodeId: 'old');
    native.event('progress', {
      'positionMs': 55000,
      'durationMs': 68000,
      'bufferedMs': 60000,
    });
    await c.stop();
    await c.start(source, episodeId: 'new', initialPositionMs: 90000);
    expect(native.seekPosition, 90000);
    expect(c.positionMs.value, 90000);
    expect(c.durationMs.value, 0);
    expect(c.bufferedMs.value, 0);
    await c.stop();
  });
}
