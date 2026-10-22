import 'dart:async';

import 'package:zhenhe/app/common/video_player/player_controller.dart';
import 'package:zhenhe/app/common/video_player/player_screenshot_service.dart';
import 'package:zhenhe/app/services/picture_in_picture_service.dart';
import 'package:zhenhe/app/utils/app_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('截图进行中忽略重复点击并在完成后恢复按钮状态', () async {
    final service = _BlockingScreenshotService();
    final messages = <String>[];
    final controller = PlayerController(
      screenshotService: service,
      playerTypeProvider: () => AppConstants.playerTypeFVP,
      screenshotToast: (message) async => messages.add(message),
    );
    controller.vodController = _initializedVideoController();

    final firstRequest = controller.captureScreenshot();
    expect(controller.isTakingScreenshot, isTrue);
    expect(service.callCount, 1);

    await controller.captureScreenshot();
    expect(service.callCount, 1);

    service.complete(
      const PlayerScreenshotResult(PlayerScreenshotStatus.savedToGallery),
    );
    await firstRequest;

    expect(controller.isTakingScreenshot, isFalse);
    expect(messages, ['截图已保存到相册']);
  });

  test('画中画活跃时拒绝截图且不调用截图服务', () async {
    final service = _BlockingScreenshotService();
    final messages = <String>[];
    final controller = PlayerController(
      screenshotService: service,
      playerTypeProvider: () => AppConstants.playerTypeFVP,
      screenshotToast: (message) async => messages.add(message),
    );
    controller.vodController = _initializedVideoController();
    controller.pictureInPictureState.value = PictureInPictureState.active;

    await controller.captureScreenshot();

    expect(service.callCount, 0);
    expect(messages, ['请退出画中画后再截图']);
    expect(controller.isTakingScreenshot, isFalse);
  });

  test('移动端相册权限拒绝时提示用户授权', () async {
    final messages = <String>[];
    final controller = PlayerController(
      screenshotService: _ImmediateScreenshotService(
        const PlayerScreenshotResult(PlayerScreenshotStatus.permissionDenied),
      ),
      playerTypeProvider: () => AppConstants.playerTypeFVP,
      screenshotToast: (message) async => messages.add(message),
    );
    controller.vodController = _initializedVideoController();

    await controller.captureScreenshot();

    expect(messages, ['需要相册权限才能保存截图']);
  });
}

VideoPlayerController _initializedVideoController() {
  final controller = VideoPlayerController.networkUrl(
    Uri.parse('https://example.com/video.m3u8'),
  );
  controller.value = const VideoPlayerValue(
    duration: Duration(minutes: 1),
    size: Size(1920, 1080),
    isInitialized: true,
    isPlaying: true,
  );
  return controller;
}

class _BlockingScreenshotService extends PlayerScreenshotService {
  final Completer<PlayerScreenshotResult> _completer = Completer();
  int callCount = 0;

  @override
  Future<PlayerScreenshotResult> captureAndSave({
    required int playerType,
    required VideoPlayerController? controller,
  }) {
    callCount++;
    return _completer.future;
  }

  void complete(PlayerScreenshotResult result) {
    _completer.complete(result);
  }
}

class _ImmediateScreenshotService extends PlayerScreenshotService {
  _ImmediateScreenshotService(this.result);

  final PlayerScreenshotResult result;

  @override
  Future<PlayerScreenshotResult> captureAndSave({
    required int playerType,
    required VideoPlayerController? controller,
  }) async {
    return result;
  }
}
