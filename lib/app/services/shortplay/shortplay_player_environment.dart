import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:volume_controller/volume_controller.dart';
import '../../../app_session.dart';

abstract class ShortplayPlayerEnvironment {
  Future<double> readBrightness();
  Future<double> readVolume();
  Future<void> setBrightness(double value);
  Future<void> setVolume(double value);
  Future<void> setLandscape(bool value);
  Future<void> restore();
}

/// 只修改应用亮度，不申请系统亮度权限；不接管其他播放器的音量监听。
class PlatformShortplayPlayerEnvironment implements ShortplayPlayerEnvironment {
  PlatformShortplayPlayerEnvironment({bool Function()? largeScreen})
    : _largeScreen = largeScreen ?? (() => app.isLargeScreenDevice);
  final bool Function() _largeScreen;
  bool _brightnessTouched = false, _hadBrightnessOverride = false;
  bool _orientationTouched = false;
  double _originalBrightness = .5;
  bool? _originalVolumeUI;
  bool get _mobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);
  @override
  Future<double> readBrightness() async =>
      _mobile ? await ScreenBrightness.instance.application : .5;
  @override
  Future<double> readVolume() async =>
      _mobile ? await VolumeController.instance.getVolume() : .5;
  @override
  Future<void> setBrightness(double value) async {
    if (!_mobile) return;
    if (!_brightnessTouched) {
      _originalBrightness = await ScreenBrightness.instance.application;
      _hadBrightnessOverride =
          await ScreenBrightness.instance.hasApplicationScreenBrightnessChanged;
      _brightnessTouched = true;
    }
    await ScreenBrightness.instance.setApplicationScreenBrightness(
      value.clamp(0.0, 1.0),
    );
  }

  @override
  Future<void> setVolume(double value) async {
    if (!_mobile) return;
    final volume = VolumeController.instance;
    _originalVolumeUI ??= volume.showSystemUI;
    volume.showSystemUI = false;
    await volume.setVolume(value.clamp(0.0, 1.0));
  }

  Future<void> _portraitBaseline() async {
    await SystemChrome.setPreferredOrientations(
      _largeScreen()
          ? DeviceOrientation.values
          : [DeviceOrientation.portraitUp],
    );
    await SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
  }

  @override
  Future<void> setLandscape(bool value) async {
    if (!_mobile) return;
    _orientationTouched = true;
    if (value) {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      await _portraitBaseline();
    }
  }

  @override
  Future<void> restore() async {
    if (_brightnessTouched) {
      if (_hadBrightnessOverride) {
        await ScreenBrightness.instance.setApplicationScreenBrightness(
          _originalBrightness,
        );
      } else {
        await ScreenBrightness.instance.resetApplicationScreenBrightness();
      }
      _brightnessTouched = false;
    }
    if (_originalVolumeUI != null) {
      VolumeController.instance.showSystemUI = _originalVolumeUI!;
      _originalVolumeUI = null;
    }
    if (_orientationTouched) {
      await _portraitBaseline();
      _orientationTouched = false;
    }
  }
}
