import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('danbo/shortplay_playback');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));
  test('多个播放器实例共用一个事件订阅，取消其中一个不影响另一个', () async {
    const events = MethodChannel('danbo/shortplay_playback/events');
    final methods = <String>[];
    messenger.setMockMethodCallHandler(events, (call) async {
      methods.add(call.method);
      return null;
    });
    final a = MethodChannelShortplayPlayback(),
        b = MethodChannelShortplayPlayback();
    final received = <NativePlaybackEvent>[];
    final first = a.events.listen((_) {});
    final second = b.events.listen(received.add);
    await Future<void>.delayed(Duration.zero);
    expect(methods.where((m) => m == 'listen'), hasLength(1));
    await first.cancel();
    expect(methods, isNot(contains('cancel')));
    await messenger.handlePlatformMessage(
      events.name,
      const StandardMethodCodec().encodeSuccessEnvelope({
        'requestId': 'next',
        'generation': 2,
        'playerId': 2,
        'type': 'firstFrame',
        'value': true,
      }),
      (_) {},
    );
    await Future<void>.delayed(Duration.zero);
    expect(received.single.playerId, 2);
    await second.cancel();
    expect(methods.where((m) => m == 'cancel'), hasLength(1));
    messenger.setMockMethodCallHandler(events, null);
  });
  test('静音状态只写指定播放器，不携带媒体地址', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    await MethodChannelShortplayPlayback().setMuted(2, true);
    expect(calls.single.method, 'setMuted');
    expect(calls.single.arguments, {'playerId': 2, 'muted': true});
  });
  test('create 只在原生返回有效纹理后完成，错误不携带 source', () async {
    final completer = Completer<Map<String, int>>();
    messenger.setMockMethodCallHandler(channel, (c) => completer.future);
    var done = false;
    final future = MethodChannelShortplayPlayback()
        .create(
          requestId: 'a',
          generation: 1,
          url: 'https://private.invalid/sentinel',
          keyHex: 'sentinel-key',
        )
        .then((h) {
          done = true;
          return h;
        });
    await Future<void>.delayed(Duration.zero);
    expect(done, false);
    completer.complete({'playerId': 1, 'textureId': 12});
    expect((await future).textureId, 12);
  });
  test('pause 等原生确认；失败只暴露中文安全错误', () async {
    final pending = Completer<Object?>();
    messenger.setMockMethodCallHandler(channel, (c) => pending.future);
    var done = false;
    final p = MethodChannelShortplayPlayback()
        .pause(1)
        .then((_) => done = true);
    await Future<void>.delayed(Duration.zero);
    expect(done, false);
    pending.complete(null);
    await p;
    expect(done, true);
    messenger.setMockMethodCallHandler(
      channel,
      (_) async =>
          throw PlatformException(code: 'failure', message: 'sentinel-key'),
    );
    await expectLater(
      MethodChannelShortplayPlayback().dispose(1),
      throwsA(
        isA<ShortplayNativeException>().having(
          (e) => e.message,
          '安全错误',
          isNot(contains('sentinel')),
        ),
      ),
    );
  });
  test('倍速只发往指定播放器，非法值不调用原生', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    final native = MethodChannelShortplayPlayback();
    await native.setSpeed(7, 1.5);
    expect(calls.single.method, 'setSpeed');
    expect(calls.single.arguments, {'playerId': 7, 'speed': 1.5});
    expect(() => native.setSpeed(7, double.nan), throwsArgumentError);
    expect(calls.length, 1);
  });
  test('资源统计保留真实数值，缺少字段不能伪报归零', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => {
        'activePlayers': 1,
        'pendingCreates': 0,
        'openStreams': 2,
        'activeRequests': 3,
        'activeTextures': 1,
        'activeObservers': 5,
      },
    );
    final stats = await MethodChannelShortplayPlayback().resourceStats();
    expect(stats['openStreams'], 2);
    expect(stats['activeRequests'], 3);
    expect(stats['activeObservers'], 5);
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => {'activePlayers': 0},
    );
    await expectLater(
      MethodChannelShortplayPlayback().resourceStats(),
      throwsA(isA<ShortplayNativeException>()),
    );
  });
}
