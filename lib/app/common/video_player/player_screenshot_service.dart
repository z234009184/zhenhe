import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:fvp/fvp.dart';
import 'package:gal/gal.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import '../../utils/app_constants.dart';

enum PlayerScreenshotStatus {
  savedToGallery,
  savedToFile,
  unsupportedBackend,
  unavailable,
  permissionDenied,
  captureFailed,
  encodingFailed,
  saveFailed,
}

class PlayerScreenshotResult {
  const PlayerScreenshotResult(this.status, {this.savedPath});

  final PlayerScreenshotStatus status;
  final String? savedPath;
}

class PlayerScreenshotSize {
  const PlayerScreenshotSize({required this.width, required this.height});

  final int width;
  final int height;
}

class CapturedVideoFrame {
  const CapturedVideoFrame({
    required this.rgbaBytes,
    required this.width,
    required this.height,
  });

  final Uint8List rgbaBytes;
  final int width;
  final int height;
}

abstract interface class VideoFrameSnapshotter {
  Future<CapturedVideoFrame?> capture(
    VideoPlayerController controller, {
    required int width,
    required int height,
  });
}

class FvpVideoFrameSnapshotter implements VideoFrameSnapshotter {
  const FvpVideoFrameSnapshotter();

  @override
  Future<CapturedVideoFrame?> capture(
    VideoPlayerController controller, {
    required int width,
    required int height,
  }) async {
    final bytes = await controller.snapshot(width: width, height: height);
    if (bytes == null) return null;
    return CapturedVideoFrame(rgbaBytes: bytes, width: width, height: height);
  }
}

abstract interface class PlayerScreenshotEncoder {
  Future<Uint8List> encodePng(CapturedVideoFrame frame);
}

class FlutterPlayerScreenshotEncoder implements PlayerScreenshotEncoder {
  const FlutterPlayerScreenshotEncoder();

  @override
  Future<Uint8List> encodePng(CapturedVideoFrame frame) async {
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    ui.Image? image;

    try {
      buffer = await ui.ImmutableBuffer.fromUint8List(frame.rgbaBytes);
      descriptor = ui.ImageDescriptor.raw(
        buffer,
        width: frame.width,
        height: frame.height,
        rowBytes: frame.width * 4,
        pixelFormat: ui.PixelFormat.rgba8888,
      );
      codec = await descriptor.instantiateCodec();
      final frameInfo = await codec.getNextFrame();
      image = frameInfo.image;
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('无法将视频帧编码为 PNG');
      }
      return byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );
    } finally {
      image?.dispose();
      codec?.dispose();
      descriptor?.dispose();
      buffer?.dispose();
    }
  }
}

class PlayerScreenshotPermissionDeniedException implements Exception {
  const PlayerScreenshotPermissionDeniedException();
}

class PlayerScreenshotSaveResult {
  const PlayerScreenshotSaveResult.gallery() : savedPath = null;

  const PlayerScreenshotSaveResult.file(this.savedPath);

  final String? savedPath;

  bool get savedToGallery => savedPath == null;
}

abstract interface class PlayerScreenshotSaver {
  Future<PlayerScreenshotSaveResult> savePng(
    Uint8List pngBytes, {
    required String fileNameWithoutExtension,
  });
}

enum PlayerScreenshotPlatform {
  android,
  ios,
  macos,
  windows,
  linux,
  unsupported,
}

abstract interface class PlayerScreenshotGallery {
  Future<bool> hasAccess();

  Future<bool> requestAccess();

  Future<void> putImageBytes(Uint8List bytes, {required String name});
}

class GalPlayerScreenshotGallery implements PlayerScreenshotGallery {
  const GalPlayerScreenshotGallery();

  @override
  Future<bool> hasAccess() => Gal.hasAccess();

  @override
  Future<bool> requestAccess() => Gal.requestAccess();

  @override
  Future<void> putImageBytes(Uint8List bytes, {required String name}) {
    return Gal.putImageBytes(bytes, name: name);
  }
}

class PlatformPlayerScreenshotSaver implements PlayerScreenshotSaver {
  PlatformPlayerScreenshotSaver({
    PlayerScreenshotPlatform? platform,
    Future<Directory?> Function()? downloadsDirectoryProvider,
    PlayerScreenshotGallery? gallery,
  }) : _platform = platform ?? _detectPlatform(),
       _downloadsDirectoryProvider =
           downloadsDirectoryProvider ?? getDownloadsDirectory,
       _gallery = gallery ?? const GalPlayerScreenshotGallery();

  final PlayerScreenshotPlatform _platform;
  final Future<Directory?> Function() _downloadsDirectoryProvider;
  final PlayerScreenshotGallery _gallery;

  @override
  Future<PlayerScreenshotSaveResult> savePng(
    Uint8List pngBytes, {
    required String fileNameWithoutExtension,
  }) async {
    switch (_platform) {
      case PlayerScreenshotPlatform.macos:
      case PlayerScreenshotPlatform.windows:
      case PlayerScreenshotPlatform.linux:
        return _saveToDownloads(
          pngBytes,
          fileNameWithoutExtension: fileNameWithoutExtension,
        );
      case PlayerScreenshotPlatform.android:
      case PlayerScreenshotPlatform.ios:
        return _saveToGallery(
          pngBytes,
          fileNameWithoutExtension: fileNameWithoutExtension,
        );
      case PlayerScreenshotPlatform.unsupported:
        throw UnsupportedError('当前平台不支持保存截图');
    }
  }

  Future<PlayerScreenshotSaveResult> _saveToDownloads(
    Uint8List pngBytes, {
    required String fileNameWithoutExtension,
  }) async {
    final downloadsDirectory = await _downloadsDirectoryProvider();
    if (downloadsDirectory == null) {
      throw StateError('无法访问下载目录');
    }
    final screenshotsDirectory = Directory(
      '${downloadsDirectory.path}${Platform.pathSeparator}Zhenhe'
      '${Platform.pathSeparator}Screenshots',
    );
    await screenshotsDirectory.create(recursive: true);
    final file = File(
      '${screenshotsDirectory.path}${Platform.pathSeparator}'
      '$fileNameWithoutExtension.png',
    );
    await file.writeAsBytes(pngBytes, flush: true);
    return PlayerScreenshotSaveResult.file(file.path);
  }

  Future<PlayerScreenshotSaveResult> _saveToGallery(
    Uint8List pngBytes, {
    required String fileNameWithoutExtension,
  }) async {
    var hasAccess = await _gallery.hasAccess();
    if (!hasAccess) {
      hasAccess = await _gallery.requestAccess();
    }
    if (!hasAccess) {
      throw const PlayerScreenshotPermissionDeniedException();
    }

    await _gallery.putImageBytes(pngBytes, name: fileNameWithoutExtension);
    return const PlayerScreenshotSaveResult.gallery();
  }

  static PlayerScreenshotPlatform _detectPlatform() {
    if (Platform.isAndroid) return PlayerScreenshotPlatform.android;
    if (Platform.isIOS) return PlayerScreenshotPlatform.ios;
    if (Platform.isMacOS) return PlayerScreenshotPlatform.macos;
    if (Platform.isWindows) return PlayerScreenshotPlatform.windows;
    if (Platform.isLinux) return PlayerScreenshotPlatform.linux;
    return PlayerScreenshotPlatform.unsupported;
  }
}

class PlayerScreenshotService {
  PlayerScreenshotService({
    VideoFrameSnapshotter? snapshotter,
    PlayerScreenshotEncoder? encoder,
    PlayerScreenshotSaver? saver,
    DateTime Function()? now,
  }) : _snapshotter = snapshotter ?? const FvpVideoFrameSnapshotter(),
       _encoder = encoder ?? const FlutterPlayerScreenshotEncoder(),
       _saver = saver ?? PlatformPlayerScreenshotSaver(),
       _now = now ?? DateTime.now;

  static const int maxCaptureDimension = 1920;

  final VideoFrameSnapshotter _snapshotter;
  final PlayerScreenshotEncoder _encoder;
  final PlayerScreenshotSaver _saver;
  final DateTime Function() _now;

  static PlayerScreenshotSize constrainedSize(Size videoSize) {
    if (videoSize.width <= 0 || videoSize.height <= 0) {
      return const PlayerScreenshotSize(width: 0, height: 0);
    }

    final longestSide = videoSize.longestSide;
    final scale = longestSide > maxCaptureDimension
        ? maxCaptureDimension / longestSide
        : 1.0;
    return PlayerScreenshotSize(
      width: (videoSize.width * scale).round().clamp(1, maxCaptureDimension),
      height: (videoSize.height * scale).round().clamp(1, maxCaptureDimension),
    );
  }

  Future<PlayerScreenshotResult> captureAndSave({
    required int playerType,
    required VideoPlayerController? controller,
  }) async {
    if (playerType != AppConstants.playerTypeFVP) {
      return const PlayerScreenshotResult(
        PlayerScreenshotStatus.unsupportedBackend,
      );
    }
    if (controller == null || !controller.value.isInitialized) {
      return const PlayerScreenshotResult(PlayerScreenshotStatus.unavailable);
    }

    final captureSize = constrainedSize(controller.value.size);
    if (captureSize.width == 0 || captureSize.height == 0) {
      return const PlayerScreenshotResult(PlayerScreenshotStatus.unavailable);
    }

    CapturedVideoFrame? frame;
    try {
      frame = await _snapshotter.capture(
        controller,
        width: captureSize.width,
        height: captureSize.height,
      );
    } catch (_) {
      return const PlayerScreenshotResult(PlayerScreenshotStatus.captureFailed);
    }
    if (frame == null ||
        frame.rgbaBytes.lengthInBytes != frame.width * frame.height * 4) {
      return const PlayerScreenshotResult(PlayerScreenshotStatus.captureFailed);
    }

    Uint8List pngBytes;
    try {
      pngBytes = await _encoder.encodePng(frame);
    } catch (_) {
      return const PlayerScreenshotResult(
        PlayerScreenshotStatus.encodingFailed,
      );
    }

    try {
      final timestamp = DateFormat('yyyyMMdd_HHmmss_SSS').format(_now());
      final saveResult = await _saver.savePng(
        pngBytes,
        fileNameWithoutExtension: 'Zhenhe_Screenshot_$timestamp',
      );
      if (saveResult.savedToGallery) {
        return const PlayerScreenshotResult(
          PlayerScreenshotStatus.savedToGallery,
        );
      }
      return PlayerScreenshotResult(
        PlayerScreenshotStatus.savedToFile,
        savedPath: saveResult.savedPath,
      );
    } on PlayerScreenshotPermissionDeniedException {
      return const PlayerScreenshotResult(
        PlayerScreenshotStatus.permissionDenied,
      );
    } catch (_) {
      return const PlayerScreenshotResult(PlayerScreenshotStatus.saveFailed);
    }
  }
}
