import 'dart:async';
import 'package:zhenhe/app/services/shortplay/shortplay_desktop_backend.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_playback_backend.dart';
import 'package:flutter_test/flutter_test.dart';

class Engine implements ShortplayDesktopEngine {
  final stream = StreamController<ShortplayEngineEvent>.broadcast();
  final opened = Completer<void>();
  Completer<void>? gate;
  final commands = <String>[];
  bool failDispose = false;
  @override
  ShortplayRenderSurface get surface => const ShortplayRenderSurface();
  @override
  Stream<ShortplayEngineEvent> get events => stream.stream;
  @override
  Future<void> open(String url, String key) async {
    commands.add('open');
    opened.complete();
    await gate?.future;
  }

  @override
  Future<void> play() async => commands.add('play');
  @override
  Future<void> pause() async => commands.add('pause');
  @override
  Future<void> seek(int ms) async => commands.add('seek:$ms');
  @override
  Future<void> setSpeed(double speed) async => commands.add('speed:$speed');
  @override
  Future<void> setVolume(double volume) async => commands.add('volume:$volume');
  @override
  Future<void> dispose() async {
    commands.add('dispose');
    if (failDispose) throw StateError('释放失败');
  }
}

void main() {
  test('释放失败保留资源门禁并允许重试，旧事件仍失效', () async {
    final engine = Engine()..failDispose = true;
    final backend = DesktopShortplayPlayback(engineFactory: () => engine);
    final handle = await backend.create(
      requestId: 'a',
      generation: 1,
      url: 'https://example.test/video',
      keyHex: '0' * 32,
    );
    await expectLater(backend.dispose(handle.playerId), throwsStateError);
    expect((await backend.resourceStats())['activePlayers'], 1);
    await expectLater(
      backend.create(
        requestId: 'b',
        generation: 2,
        url: 'https://example.test/video',
        keyHex: '0' * 32,
      ),
      throwsA(isA<Exception>()),
    );
    final events = <String>[];
    final subscription = backend.events.listen((e) => events.add(e.type));
    engine.stream.add(const ShortplayEngineEvent('playing', true));
    await Future<void>.delayed(Duration.zero);
    expect(events, isEmpty);
    engine.failDispose = false;
    await backend.dispose(handle.playerId);
    expect((await backend.resourceStats())['activePlayers'], 0);
    await subscription.cancel();
    await engine.stream.close();
  });
  test('取消初始化会释放会话，迟到事件不能复活，后续可以创建', () async {
    final engines = <Engine>[];
    final backend = DesktopShortplayPlayback(
      engineFactory: () {
        final e = Engine()..gate = Completer<void>();
        engines.add(e);
        return e;
      },
    );
    final events = <String>[];
    final sub = backend.events.listen((e) => events.add(e.type));
    final create = backend.create(
      requestId: 'a',
      generation: 1,
      url: 'https://example.test/video',
      keyHex: '0' * 32,
    );
    final failure = expectLater(create, throwsA(isA<Exception>()));
    await engines.single.opened.future;
    await backend.cancelCreate('a');
    engines.single.stream.add(const ShortplayEngineEvent('firstFrame'));
    engines.single.gate!.complete();
    await failure;
    await Future<void>.delayed(Duration.zero);
    expect(events, isEmpty);
    expect(engines.single.commands, containsAllInOrder(['pause', 'dispose']));
    expect((await backend.resourceStats())['activePlayers'], 0);
    await sub.cancel();
    await engines.single.stream.close();
  });
  test('只允许一个会话并保持事件身份、音量及幂等释放', () async {
    final engine = Engine();
    final backend = DesktopShortplayPlayback(engineFactory: () => engine);
    final handle = await backend.create(
      requestId: 'a',
      generation: 7,
      url: 'https://example.test/video',
      keyHex: '0' * 32,
    );
    final event = backend.events.first;
    engine.stream.add(
      const ShortplayEngineEvent('progress', {'positionMs': 5000}),
    );
    final received = await event;
    expect(received.generation, 7);
    expect(received.playerId, handle.playerId);
    expect(received.requestId, 'a');
    await expectLater(
      backend.create(
        requestId: 'b',
        generation: 8,
        url: 'https://example.test/video',
        keyHex: '0' * 32,
      ),
      throwsA(isA<Exception>()),
    );
    await backend.setVolume(handle.playerId, .25);
    await backend.dispose(handle.playerId);
    await backend.dispose(handle.playerId);
    expect(engine.commands.where((s) => s == 'dispose').length, 1);
    expect(engine.commands, contains('volume:0.25'));
    expect((await backend.resourceStats())['activePlayers'], 0);
    await engine.stream.close();
  });
}
