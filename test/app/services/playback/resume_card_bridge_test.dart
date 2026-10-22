import 'dart:async';
import 'package:zhenhe/app/services/playback/resume_card_bridge.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('zhenhe/shortplay_resume_card');
  const codec = StandardMethodCodec();
  late MethodChannelShortplayResumeCard bridge;
  setUp(() {
    bridge = MethodChannelShortplayResumeCard();
  });
  tearDown(() async {
    await bridge.close();
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });
  test('同一原生桥查询三态外放路由且异常保守回到未知', () async {
    bool? output = false;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      expect(call.method, 'externalPlaybackActive');
      return output;
    });
    expect(await bridge.queryExternalPlayback(), false);
    output = true;
    expect(await bridge.queryExternalPlayback(), true);
    output = null;
    expect(await bridge.queryExternalPlayback(), null);
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (_) async => throw PlatformException(code: 'route_unavailable'),
    );
    expect(await bridge.queryExternalPlayback(), null);
  });
  test('外放路由事件与原有续播点击共用handler且互不覆盖', () async {
    Future<void> emit(String method, Object? arguments) async {
      final done = Completer<void>();
      binding.channelBuffers.push(
        channel.name,
        codec.encodeMethodCall(MethodCall(method, arguments)),
        (_) => done.complete(),
      );
      await done.future;
    }

    var clicks = 0;
    final subscription = bridge.clicks.listen((_) => clicks++);
    await emit('onExternalPlaybackChanged', true);
    expect(bridge.externalPlayback.value, true);
    await emit('onClick', null);
    await Future<void>.delayed(Duration.zero);
    expect(clicks, 1);
    await emit('onExternalPlaybackChanged', null);
    expect(bridge.externalPlayback.value, null);
    await subscription.cancel();
  });
}
