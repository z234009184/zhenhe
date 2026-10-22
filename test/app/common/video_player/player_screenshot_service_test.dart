import 'dart:io';
import 'dart:typed_data';

import 'package:zhenhe/app/common/video_player/player_screenshot_service.dart';
import 'package:zhenhe/app/utils/app_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PlayerScreenshotService', () {
    late VideoPlayerController controller;

    setUp(() {
      controller = VideoPlayerController.networkUrl(
        Uri.parse('https://example.com/video.m3u8'),
      );
      controller.value = const VideoPlayerValue(
        duration: Duration(minutes: 1),
        size: Size(3840, 2160),
        isInitialized: true,
        isPlaying: true,
      );
    });

    test('FVP 截图按最长边 1920 等比缩放并保存', () async {
      final snapshotter = _FakeSnapshotter();
      final saver = _FakeSaver();
      final service = PlayerScreenshotService(
        snapshotter: snapshotter,
        encoder: const _FakeEncoder(),
        saver: saver,
        now: () => DateTime(2026, 7, 18, 22, 30, 15, 12),
      );

      final result = await service.captureAndSave(
        playerType: AppConstants.playerTypeFVP,
        controller: controller,
      );

      expect(result.status, PlayerScreenshotStatus.savedToGallery);
      expect(snapshotter.requestedWidth, 1920);
      expect(snapshotter.requestedHeight, 1080);
      expect(saver.fileName, 'Zhenhe_Screenshot_20260718_223015_012');
      expect(saver.savedBytes, Uint8List.fromList([1, 2, 3]));
    });

    test('未超过上限时保持原视频尺寸', () {
      final size = PlayerScreenshotService.constrainedSize(
        const Size(1280, 720),
      );

      expect(size.width, 1280);
      expect(size.height, 720);
    });

    test('非 FVP 后端返回不支持且不调用取帧', () async {
      final snapshotter = _FakeSnapshotter();
      final service = PlayerScreenshotService(
        snapshotter: snapshotter,
        encoder: const _FakeEncoder(),
        saver: _FakeSaver(),
      );

      final result = await service.captureAndSave(
        playerType: AppConstants.playerTypeMediaKit,
        controller: controller,
      );

      expect(result.status, PlayerScreenshotStatus.unsupportedBackend);
      expect(snapshotter.callCount, 0);
    });

    test('未初始化播放器返回不可用', () async {
      controller.value = const VideoPlayerValue(duration: Duration.zero);
      final snapshotter = _FakeSnapshotter();
      final service = PlayerScreenshotService(
        snapshotter: snapshotter,
        encoder: const _FakeEncoder(),
        saver: _FakeSaver(),
      );

      final result = await service.captureAndSave(
        playerType: AppConstants.playerTypeFVP,
        controller: controller,
      );

      expect(result.status, PlayerScreenshotStatus.unavailable);
      expect(snapshotter.callCount, 0);
    });

    test('空帧和错误长度帧均返回取帧失败', () async {
      final emptyService = PlayerScreenshotService(
        snapshotter: _FakeSnapshotter(returnNull: true),
        encoder: const _FakeEncoder(),
        saver: _FakeSaver(),
      );
      final invalidService = PlayerScreenshotService(
        snapshotter: _InvalidLengthSnapshotter(),
        encoder: const _FakeEncoder(),
        saver: _FakeSaver(),
      );

      final emptyResult = await emptyService.captureAndSave(
        playerType: AppConstants.playerTypeFVP,
        controller: controller,
      );
      final invalidResult = await invalidService.captureAndSave(
        playerType: AppConstants.playerTypeFVP,
        controller: controller,
      );

      expect(emptyResult.status, PlayerScreenshotStatus.captureFailed);
      expect(invalidResult.status, PlayerScreenshotStatus.captureFailed);
    });

    test('权限拒绝返回独立结果', () async {
      final service = PlayerScreenshotService(
        snapshotter: _FakeSnapshotter(),
        encoder: const _FakeEncoder(),
        saver: _FakeSaver(permissionDenied: true),
      );

      final result = await service.captureAndSave(
        playerType: AppConstants.playerTypeFVP,
        controller: controller,
      );

      expect(result.status, PlayerScreenshotStatus.permissionDenied);
    });

    test('保存异常返回保存失败', () async {
      final service = PlayerScreenshotService(
        snapshotter: _FakeSnapshotter(),
        encoder: const _FakeEncoder(),
        saver: _FakeSaver(throwOnSave: true),
      );

      final result = await service.captureAndSave(
        playerType: AppConstants.playerTypeFVP,
        controller: controller,
      );

      expect(result.status, PlayerScreenshotStatus.saveFailed);
    });

    testWidgets('真实编码器把 RGBA8888 转为 PNG', (tester) async {
      final frame = CapturedVideoFrame(
        rgbaBytes: Uint8List.fromList([255, 0, 0, 255, 0, 255, 0, 255]),
        width: 2,
        height: 1,
      );

      final png = await tester.runAsync(
        () => const FlutterPlayerScreenshotEncoder().encodePng(frame),
      );

      expect(png?.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
    });
  });

  group('PlatformPlayerScreenshotSaver', () {
    late Directory downloadsDirectory;

    setUp(() async {
      downloadsDirectory = await Directory.systemTemp.createTemp(
        'zhenhe_screenshot_test_',
      );
    });

    tearDown(() async {
      if (await downloadsDirectory.exists()) {
        await downloadsDirectory.delete(recursive: true);
      }
    });

    for (final platform in [
      PlayerScreenshotPlatform.macos,
      PlayerScreenshotPlatform.windows,
      PlayerScreenshotPlatform.linux,
    ]) {
      test('$platform 保存到下载目录且不访问相册', () async {
        final gallery = _FakeGallery();
        final saver = PlatformPlayerScreenshotSaver(
          platform: platform,
          downloadsDirectoryProvider: () async => downloadsDirectory,
          gallery: gallery,
        );

        final result = await saver.savePng(
          Uint8List.fromList([1, 2, 3]),
          fileNameWithoutExtension: 'Zhenhe_Screenshot_20260718_223015_012',
        );

        final savedFile = File(result.savedPath!);
        expect(result.savedToGallery, isFalse);
        expect(
          savedFile.path,
          '${downloadsDirectory.path}${Platform.pathSeparator}Zhenhe'
          '${Platform.pathSeparator}Screenshots${Platform.pathSeparator}'
          'Zhenhe_Screenshot_20260718_223015_012.png',
        );
        expect(await savedFile.readAsBytes(), [1, 2, 3]);
        expect(gallery.callCount, 0);
      });
    }

    test('iOS 权限拒绝时不写下载目录', () async {
      final gallery = _FakeGallery(
        hasAccessResult: false,
        requestAccessResult: false,
      );
      final saver = PlatformPlayerScreenshotSaver(
        platform: PlayerScreenshotPlatform.ios,
        downloadsDirectoryProvider: () async => downloadsDirectory,
        gallery: gallery,
      );

      await expectLater(
        saver.savePng(
          Uint8List.fromList([1, 2, 3]),
          fileNameWithoutExtension: 'Zhenhe_Screenshot_test',
        ),
        throwsA(isA<PlayerScreenshotPermissionDeniedException>()),
      );
      expect(gallery.hasAccessCallCount, 1);
      expect(gallery.requestAccessCallCount, 1);
      expect(gallery.putImageBytesCallCount, 0);
    });
  });
}

class _FakeSnapshotter implements VideoFrameSnapshotter {
  _FakeSnapshotter({this.returnNull = false});

  final bool returnNull;
  int callCount = 0;
  int? requestedWidth;
  int? requestedHeight;

  @override
  Future<CapturedVideoFrame?> capture(
    VideoPlayerController controller, {
    required int width,
    required int height,
  }) async {
    callCount++;
    requestedWidth = width;
    requestedHeight = height;
    if (returnNull) return null;
    return CapturedVideoFrame(
      rgbaBytes: Uint8List(width * height * 4),
      width: width,
      height: height,
    );
  }
}

class _InvalidLengthSnapshotter implements VideoFrameSnapshotter {
  @override
  Future<CapturedVideoFrame?> capture(
    VideoPlayerController controller, {
    required int width,
    required int height,
  }) async {
    return CapturedVideoFrame(
      rgbaBytes: Uint8List(3),
      width: width,
      height: height,
    );
  }
}

class _FakeEncoder implements PlayerScreenshotEncoder {
  const _FakeEncoder();

  @override
  Future<Uint8List> encodePng(CapturedVideoFrame frame) async {
    return Uint8List.fromList([1, 2, 3]);
  }
}

class _FakeSaver implements PlayerScreenshotSaver {
  _FakeSaver({this.permissionDenied = false, this.throwOnSave = false});

  final bool permissionDenied;
  final bool throwOnSave;
  Uint8List? savedBytes;
  String? fileName;

  @override
  Future<PlayerScreenshotSaveResult> savePng(
    Uint8List pngBytes, {
    required String fileNameWithoutExtension,
  }) async {
    if (permissionDenied) {
      throw const PlayerScreenshotPermissionDeniedException();
    }
    if (throwOnSave) {
      throw StateError('save failed');
    }
    savedBytes = pngBytes;
    fileName = fileNameWithoutExtension;
    return const PlayerScreenshotSaveResult.gallery();
  }
}

class _FakeGallery implements PlayerScreenshotGallery {
  _FakeGallery({this.hasAccessResult = true, this.requestAccessResult = true});

  final bool hasAccessResult;
  final bool requestAccessResult;
  int hasAccessCallCount = 0;
  int requestAccessCallCount = 0;
  int putImageBytesCallCount = 0;

  int get callCount =>
      hasAccessCallCount + requestAccessCallCount + putImageBytesCallCount;

  @override
  Future<bool> hasAccess() async {
    hasAccessCallCount++;
    return hasAccessResult;
  }

  @override
  Future<bool> requestAccess() async {
    requestAccessCallCount++;
    return requestAccessResult;
  }

  @override
  Future<void> putImageBytes(Uint8List bytes, {required String name}) async {
    putImageBytesCallCount++;
  }
}
