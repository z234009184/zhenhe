import 'dart:async';

import 'package:zhenhe/app/services/reading/reading_tts_engine.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flutter_tts');

  test('stop releases a pending speak completion', () async {
    final spoken = Completer<Object?>();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) {
      if (call.method == 'speak') return spoken.future;
      return Future<Object?>.value(1);
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final engine = FlutterReadingTtsEngine();
    await engine.configure(.5, const {});
    final speaking = engine.speak('测试段落');
    await Future<void>.delayed(Duration.zero);
    await engine.stop();
    await speaking.timeout(const Duration(seconds: 1));
  });

  test('系统文字进度只转发当前朗读，停止后回调失效', () async {
    final spoken = Completer<Object?>();
    final binding = TestDefaultBinaryMessengerBinding.instance;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) {
      if (call.method == 'speak') return spoken.future;
      return Future<Object?>.value(1);
    });
    addTearDown(
      () => binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    final engine = FlutterReadingTtsEngine();
    final offsets = <int>[];
    await engine.configure(.5, const {});
    final speaking = engine.speakWithProgress('测试当前片段', offsets.add);
    await Future<void>.delayed(Duration.zero);
    Future<void> progress(String text, int offset) async {
      final delivered = Completer<void>();
      binding.channelBuffers.push(
        channel.name,
        const StandardMethodCodec().encodeMethodCall(
          MethodCall('speak.onProgress', {
            'text': text,
            'start': offset,
            'end': offset + 1,
            'word': '字',
          }),
        ),
        (_) => delivered.complete(),
      );
      await delivered.future;
    }

    await progress('其他旧片段', 2);
    expect(offsets, isEmpty);
    await progress('测试当前片段', 2);
    expect(offsets, [2]);
    await engine.stop();
    await speaking;
    await progress('测试当前片段', 4);
    expect(offsets, [2]);
    spoken.complete(1);
  });

  test('missing Chinese voice reports a clear error', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'isLanguageAvailable') return false;
      return 1;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await expectLater(
      FlutterReadingTtsEngine().configure(.5, const {}),
      throwsA(
        isA<StateError>().having((e) => e.message, 'message', contains('中文语音')),
      ),
    );
  });

  test(
    'voice list and playback preparation share one native initialization',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var languageCalls = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'setLanguage') languageCalls++;
        if (call.method == 'isLanguageAvailable') return true;
        if (call.method == 'getVoices') return <Object>[];
        return 1;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final engine = FlutterReadingTtsEngine();
      await Future.wait([
        engine.configure(.5, const {}),
        engine.voices().then((_) {}),
      ]);
      expect(languageCalls, 1);
    },
  );
}
