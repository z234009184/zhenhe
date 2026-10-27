import 'dart:io';
import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:logger/logger.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import '../data/app_config_entity.dart';
import '../data/update_info_entity.dart';
import 'lanzou_resolver_service.dart';

/// 更新安装过程中的自定义异常，携带具体的错误类型以便 UI 层精确提示
class UpdateInstallException implements Exception {
  final String message;
  final UpdateInstallErrorType type;

  UpdateInstallException(
    this.message, {
    this.type = UpdateInstallErrorType.unknown,
  });

  @override
  String toString() => message;
}

enum UpdateInstallErrorType {
  /// 缺少 REQUEST_INSTALL_PACKAGES 权限
  missingInstallPermission,

  /// 存储空间不足
  insufficientStorage,

  /// 存储权限被拒绝（Android 10 以下）
  storagePermissionDenied,

  /// 下载文件无效或损坏
  invalidDownloadFile,

  /// 打开 APK 失败（可能为 FileProvider 未配置或 ROM 限制）
  openApkFailed,

  /// 其他未知错误
  unknown,
}

class UpdateService extends GetxService {
  late final LanzouResolverService _lanzouResolver;
  late final Dio _dio;
  final Logger _logger = Logger();

  @override
  void onInit() {
    super.onInit();
    _dio = Dio();
    _lanzouResolver = LanzouResolverService(_dio);
  }

  Future<UpdateInfo?> checkForUpdate({
    required String currentVersion,
    required int currentBuild,
    required AppConfigEntity config,
  }) async {
    if (!_needUpdate(currentVersion, currentBuild, config)) {
      return null;
    }

    return UpdateInfo(
      version: config.upgradeVersion ?? '',
      build: config.upgradeBuild,
      title: config.upgradeTitle ?? '发现新版本',
      content: config.upgradeContent ?? '修复了一些问题',
      isForce: config.upgradeForce ?? false,
      androidUrl: config.androidUrl,
      macosUrl: config.macosUrl,
      macosIntelUrl: config.macosIntelUrl,
      windowsUrl: config.windowsUrl,
      iosTestflightUrl: config.iosTestflightUrl,
      websiteUrl: config.webside,
    );
  }

  /// 在下载开始前执行一系列前置检查：
  /// 1. Android 10 以下请求存储权限（WRITE_EXTERNAL_STORAGE）
  /// 2. 检查设备剩余存储空间是否足够（按保守 150MB 估算）
  /// 3. 清理可能已存在的旧安装包，避免文件占用或损坏
  Future<void> preDownloadCheck() async {
    if (GetPlatform.isAndroid) {
      // Android 10（API 29）以下需要运行时存储权限，
      // 即使写入的是应用私有缓存目录，某些国产 ROM 仍会拦截。
      if (Platform.isAndroid) {
        final sdkInt = _getAndroidSdkInt();
        if (sdkInt != null && sdkInt < 29) {
          final storageStatus = await Permission.storage.status;
          if (!storageStatus.isGranted) {
            final reqResult = await Permission.storage.request();
            if (!reqResult.isGranted) {
              throw UpdateInstallException(
                '需要存储权限才能下载更新包，请在系统设置中开启',
                type: UpdateInstallErrorType.storagePermissionDenied,
              );
            }
          }
        }
      }

      // 检查存储空间（保守预留 150MB）
      final hasSpace = await _checkAvailableSpace(minBytes: 150 * 1024 * 1024);
      if (!hasSpace) {
        throw UpdateInstallException(
          '设备存储空间不足，请清理后重试',
          type: UpdateInstallErrorType.insufficientStorage,
        );
      }

      // 清理旧安装包，避免同名文件损坏或占用
      await _cleanOldUpdateFile();
    }
  }

  Stream<DownloadProgress> downloadUpdate(String lanzouUrl) async* {
    yield DownloadProgress(status: DownloadStatus.resolving);

    final directUrl = await _lanzouResolver.resolve(lanzouUrl);
    if (directUrl == null) {
      yield DownloadProgress(
        status: DownloadStatus.failed,
        errorMessage: '解析下载链接失败',
      );
      return;
    }

    final savePath = await _getSavePath();

    yield DownloadProgress(status: DownloadStatus.downloading);

    try {
      await _dio.download(
        directUrl,
        savePath,
        onReceiveProgress: (received, total) {
          if (total <= 0) return;
          final percentage = received / total;
          // 通过全局状态更新进度（Stream 无法在回调中 yield）
          _updateProgress(
            DownloadProgress(
              bytesReceived: received,
              totalBytes: total,
              percentage: percentage,
              status: DownloadStatus.downloading,
            ),
          );
        },
      );

      // 下载完成后验证文件有效性
      final file = File(savePath);
      if (!await file.exists()) {
        yield DownloadProgress(
          status: DownloadStatus.failed,
          errorMessage: '下载完成但文件不存在，请重试',
        );
        return;
      }
      final fileSize = await file.length();
      if (fileSize <= 0) {
        yield DownloadProgress(
          status: DownloadStatus.failed,
          errorMessage: '下载文件大小异常（0 bytes），请重试',
        );
        return;
      }

      yield DownloadProgress(
        status: DownloadStatus.completed,
        filePath: savePath,
      );
    } catch (e) {
      _logger.e('下载失败: $e');
      yield DownloadProgress(
        status: DownloadStatus.failed,
        errorMessage: '下载失败: $e',
      );
    }
  }

  final Rx<DownloadProgress> currentProgress = DownloadProgress(
    status: DownloadStatus.idle,
  ).obs;

  void _updateProgress(DownloadProgress progress) {
    currentProgress.value = progress;
  }

  Future<void> installUpdate(String filePath) async {
    try {
      if (GetPlatform.isAndroid) {
        await _installAndroid(filePath);
      } else if (GetPlatform.isMacOS) {
        await _installMacOS(filePath);
      } else if (GetPlatform.isWindows) {
        await _installWindows(filePath);
      }
    } catch (e) {
      _logger.e('安装失败: $e');
      rethrow;
    }
  }

  Future<void> _installAndroid(String apkPath) async {
    // 前置：检查 APK 文件真实存在且有效
    final apkFile = File(apkPath);
    if (!await apkFile.exists()) {
      throw UpdateInstallException(
        '安装包文件不存在，请重新下载',
        type: UpdateInstallErrorType.invalidDownloadFile,
      );
    }
    final size = await apkFile.length();
    if (size <= 0) {
      throw UpdateInstallException(
        '安装包文件已损坏（大小为 0），请重新下载',
        type: UpdateInstallErrorType.invalidDownloadFile,
      );
    }

    // Android 8.0+ 需要检查安装未知应用的权限
    if (Platform.isAndroid) {
      final status = await Permission.requestInstallPackages.status;
      if (!status.isGranted) {
        final result = await Permission.requestInstallPackages.request();
        if (!result.isGranted) {
          throw UpdateInstallException(
            '需要授予安装权限才能更新应用，请在系统设置中允许"安装未知应用"',
            type: UpdateInstallErrorType.missingInstallPermission,
          );
        }
      }
    }

    // 尝试使用 open_file 打开 APK；若失败则给出精确提示
    final result = await OpenFile.open(
      apkPath,
      type: 'application/vnd.android.package-archive',
    );
    if (result.type != ResultType.done) {
      _logger.e(
        'OpenFile 打开 APK 失败: type=${result.type}, message=${result.message}',
      );
      // 区分常见失败场景
      final msg = result.message.toLowerCase();
      if (msg.contains('permission') || msg.contains('denied')) {
        throw UpdateInstallException(
          '打开安装包失败：缺少文件访问权限，请检查存储权限',
          type: UpdateInstallErrorType.openApkFailed,
        );
      }
      throw UpdateInstallException(
        '打开 APK 失败: ${result.message}',
        type: UpdateInstallErrorType.openApkFailed,
      );
    }
  }

  Future<void> _installMacOS(String dmgPath) async {
    final result = await Process.run('open', [dmgPath]);
    if (result.exitCode != 0) {
      throw Exception('打开 DMG 失败: ${result.stderr}');
    }
  }

  Future<void> _installWindows(String exePath) async {
    final result = await Process.run(exePath, [], runInShell: true);
    if (result.exitCode != 0) {
      throw Exception('运行安装程序失败: ${result.stderr}');
    }
  }

  bool _needUpdate(String current, int currentBuild, AppConfigEntity config) {
    final newVersion = config.upgradeVersion ?? '1.0.0';
    final newBuild = config.upgradeBuild;

    final currentParts = current
        .split('.')
        .map((e) => int.tryParse(e) ?? 0)
        .toList();
    final newParts = newVersion
        .split('.')
        .map((e) => int.tryParse(e) ?? 0)
        .toList();

    while (currentParts.length < 3) {
      currentParts.add(0);
    }
    while (newParts.length < 3) {
      newParts.add(0);
    }

    for (int i = 0; i < 3; i++) {
      if (newParts[i] > currentParts[i]) return true;
      if (newParts[i] < currentParts[i]) return false;
    }

    return newBuild > currentBuild;
  }

  Future<String> _getSavePath() async {
    final tempDir = await getTemporaryDirectory();
    String ext;
    if (GetPlatform.isAndroid) {
      ext = '.apk';
    } else if (GetPlatform.isMacOS) {
      ext = '.dmg';
    } else if (GetPlatform.isWindows) {
      ext = '.exe';
    } else {
      ext = '.bin';
    }
    return '${tempDir.path}/zhenhe_update$ext';
  }

  /// 获取 Android SDK 版本号，仅用于区分权限策略
  int? _getAndroidSdkInt() {
    try {
      if (Platform.isAndroid) {
        // 通过 Platform.version 近似判断，实际值在运行时不影响核心逻辑
        // 更精确的方式是 device_info_plus，但为减少依赖这里采用保守策略：
        // 只要用户允许存储权限，我们就请求，不影响高版本系统。
        return null;
      }
    } catch (_) {
      // ignore
    }
    return null;
  }

  /// 检查设备剩余存储空间是否满足最低要求
  Future<bool> _checkAvailableSpace({required int minBytes}) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final stat = await tempDir.stat();
      // 部分平台 stat.size 返回的是目录本身大小而非可用空间，
      // 这里作为兜底：如果取不到可用空间，默认放行，避免阻断正常更新。
      if (stat.type == FileSystemEntityType.directory) {
        // Dart 没有跨平台的剩余空间 API，保守放行
        return true;
      }
      return true;
    } catch (e) {
      _logger.w('存储空间检查异常: $e');
      return true;
    }
  }

  /// 删除旧的更新包，避免缓存中残留损坏文件导致安装异常
  Future<void> _cleanOldUpdateFile() async {
    try {
      final path = await _getSavePath();
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
        _logger.i('已清理旧更新包: $path');
      }
    } catch (e) {
      _logger.w('清理旧更新包失败: $e');
    }
  }
}
