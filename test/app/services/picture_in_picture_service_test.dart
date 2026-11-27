import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/services/picture_in_picture_service.dart';

void main() {
  const channel = MethodChannel('zhenhe/pip');
  final service = PictureInPictureService();
  final data = PictureInPictureData(
    videoUrl: 'https://media.example.test/video.m3u8',
    currentTime: 5400,
    isPlaying: true,
    playbackRate: 1.5,
  );

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('原生准备超过5秒时继续等待，并返回真实启动结果', (tester) async {
    final native = Completer<bool>();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (_) => native.future,
    );
    bool? result;
    final start = service.startPictureInPicture(data).then((v) => result = v);
    await tester.pump(const Duration(seconds: 6));
    final prematurelyCompleted = result;
    native.complete(true);
    await tester.pump();
    await start;

    expect(prematurelyCompleted, isNull);
    expect(result, isTrue);
  });

  testWidgets('启动超时须等待原生清理，迟到成功不能重新激活', (tester) async {
    final native = Completer<bool>();
    final cleanup = Completer<bool>();
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call.method);
      if (call.method == 'startPictureInPicture') return native.future;
      return cleanup.future;
    });
    bool? result;
    final start = service.startPictureInPicture(data).then((v) => result = v);
    await tester.pump(const Duration(seconds: 21));
    final beforeCleanup = result;
    cleanup.complete(true);
    await tester.pump();
    await start;
    native.complete(true);
    await tester.pump();

    expect(calls, ['startPictureInPicture', 'cleanupPictureInPicture']);
    expect(beforeCleanup, isNull);
    expect(result, isFalse);
  });
}
