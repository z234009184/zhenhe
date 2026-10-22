import 'package:zhenhe/app/services/shortplay/shortplay_player_environment.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:volume_controller/volume_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const brightnessChannel = MethodChannel(
    'github.com/aaassseee/screen_brightness',
  );
  const volumeChannel = MethodChannel(
    'com.kurenai7968.volume_controller.method',
  );
  double brightness = .6, volume = .4;
  bool hadOverride = false;
  List<Object?> orientations = ['DeviceOrientation.portraitUp'];
  final methods = <String>[];
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    brightness = .6;
    volume = .4;
    hadOverride = false;
    methods.clear();
    orientations = ['DeviceOrientation.portraitUp'];
    VolumeController.instance.showSystemUI = true;
    messenger.setMockMethodCallHandler(brightnessChannel, (call) async {
      methods.add(call.method);
      switch (call.method) {
        case 'getApplicationScreenBrightness':
          return brightness;
        case 'hasApplicationScreenBrightnessChanged':
          return hadOverride;
        case 'setApplicationScreenBrightness':
          brightness = (call.arguments['brightness'] as num).toDouble();
        case 'resetApplicationScreenBrightness':
          brightness = .6;
      }
      return null;
    });
    messenger.setMockMethodCallHandler(volumeChannel, (call) async {
      if (call.method == 'getVolume') return volume;
      if (call.method == 'setVolume') {
        volume = (call.arguments['volume'] as num).toDouble();
        expect(call.arguments['showSystemUI'], false);
      }
      return null;
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemChrome.setPreferredOrientations') {
        orientations = List<Object?>.of(call.arguments);
      }
      return null;
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(brightnessChannel, null);
    messenger.setMockMethodCallHandler(volumeChannel, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    VolumeController.instance.showSystemUI = true;
    debugDefaultTargetPlatformOverride = null;
  });
  for (final overridden in [false, true]) {
    test('退出恢复${overridden ? '原应用覆盖' : '系统跟随'}亮度、方向和音量浮层，保留新音量', () async {
      hadOverride = overridden;
      final env = PlatformShortplayPlayerEnvironment(largeScreen: () => false);
      await env.setBrightness(.9);
      await env.setVolume(.8);
      await env.setLandscape(true);
      expect(brightness, .9);
      expect(orientations, [
        'DeviceOrientation.landscapeLeft',
        'DeviceOrientation.landscapeRight',
      ]);
      await env.restore();
      expect(brightness, .6);
      expect(orientations, ['DeviceOrientation.portraitUp']);
      expect(VolumeController.instance.showSystemUI, true);
      expect(volume, .8);
      expect(methods.contains('setSystemScreenBrightness'), false);
      expect(methods.contains('resetApplicationScreenBrightness'), !overridden);
    });
  }
  test('桌面不调用移动平台插件，不改方向', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final env = PlatformShortplayPlayerEnvironment(largeScreen: () => false);
    await env.setBrightness(.9);
    await env.setVolume(.8);
    await env.setLandscape(true);
    await env.restore();
    expect(methods, isEmpty);
    expect(volume, .4);
    expect(orientations, ['DeviceOrientation.portraitUp']);
  });
}
