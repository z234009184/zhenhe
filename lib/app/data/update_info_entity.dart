import 'dart:io';
import 'package:get/get.dart';

class UpdateInfo {
  final String version;
  final int build;
  final String title;
  final String content;
  final bool isForce;
  final String? androidUrl;
  final String? macosUrl;
  final String? macosIntelUrl;
  final String? windowsUrl;
  final String? iosTestflightUrl;
  final String? websiteUrl;

  UpdateInfo({
    required this.version,
    required this.build,
    required this.title,
    required this.content,
    required this.isForce,
    this.androidUrl,
    this.macosUrl,
    this.macosIntelUrl,
    this.windowsUrl,
    this.iosTestflightUrl,
    this.websiteUrl,
  });

  String? get platformDownloadUrl {
    if (GetPlatform.isAndroid) return androidUrl;
    if (GetPlatform.isMacOS) {
      // 根据芯片架构选择对应的下载链接
      if (Platform.isMacOS) {
        final arch = Platform.resolvedExecutable.contains('arm64') ||
                _isAppleSilicon()
            ? 'arm64'
            : 'x64';
        return arch == 'arm64' ? macosUrl : macosIntelUrl;
      }
      return macosUrl;
    }
    if (GetPlatform.isWindows) return windowsUrl;
    if (GetPlatform.isIOS) return iosTestflightUrl;
    return null;
  }

  bool _isAppleSilicon() {
    try {
      // 通过 uname 检测架构
      final result = Process.runSync('uname', ['-m']);
      return result.stdout.toString().trim() == 'arm64';
    } catch (e) {
      return false;
    }
  }

  bool get requiresExternalLaunch => GetPlatform.isIOS;
}

class DownloadProgress {
  final int bytesReceived;
  final int totalBytes;
  final double percentage;
  final DownloadStatus status;
  final String? errorMessage;
  final String? filePath;

  DownloadProgress({
    this.bytesReceived = 0,
    this.totalBytes = 0,
    this.percentage = 0.0,
    required this.status,
    this.errorMessage,
    this.filePath,
  });
}

enum DownloadStatus {
  idle,
  resolving,
  downloading,
  completed,
  failed,
}
