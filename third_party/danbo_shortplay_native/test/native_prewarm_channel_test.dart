import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('danbo/shortplay_prewarm');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));
  test('原生预热参数模式和取消所有权不改变，统计与播放器独立', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'warm'
          ? true
          : call.method == 'stats'
          ? {'activeTasks': 0, 'activeRequests': 0}
          : null;
    });
    final bridge = MethodChannelShortplayPrewarm();
    expect(
      await bridge.warm(
        requestId: 'one',
        url: 'https://fixture.invalid/1#danbo-prewarm-test',
        keyHex: '0' * 32,
        mode: 'header',
      ),
      true,
    );
    await bridge.cancel('one');
    expect(calls.first.arguments['mode'], 'header');
    expect(calls[1].arguments, {'requestId': 'one'});
    expect(await bridge.resourceStats(), {
      'activeTasks': 0,
      'activeRequests': 0,
    });
  });
}
