import 'dart:async';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zhenhe/app/data/update_info_entity.dart';
import 'package:zhenhe/app/services/update_service.dart';
import 'package:zhenhe/app/utils/toast_util.dart';

class UpdateController extends GetxController {
  final UpdateService _updateService;

  UpdateController(this._updateService);

  final downloadProgress = DownloadProgress(
    status: DownloadStatus.idle,
  ).obs;

  UpdateInfo? updateInfo;
  String? downloadedFilePath;

  void setUpdateInfo(UpdateInfo info) {
    updateInfo = info;
    downloadProgress.value = DownloadProgress(status: DownloadStatus.idle);
    downloadedFilePath = null;
  }

  Future<void> startDownload() async {
    final url = updateInfo?.platformDownloadUrl;
    if (url == null) {
      ToastUtil.show('暂无下载链接');
      return;
    }

    if (updateInfo!.requiresExternalLaunch) {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      return;
    }

    // 下载前置检查：权限 + 存储空间 + 清理旧包
    try {
      await _updateService.preDownloadCheck();
    } on UpdateInstallException catch (e) {
      _handleInstallError(e);
      return;
    } catch (e) {
      ToastUtil.show('准备下载失败: $e');
      return;
    }

    downloadProgress.value = DownloadProgress(status: DownloadStatus.resolving);

    // 在下载开始前监听进度更新
    StreamSubscription? progressSub;
    progressSub = _updateService.currentProgress.listen((progress) {
      if (progress.status == DownloadStatus.downloading) {
        downloadProgress.value = progress;
      }
    });

    try {
      await for (final progress in _updateService.downloadUpdate(url)) {
        downloadProgress.value = progress;

        if (progress.status == DownloadStatus.completed) {
          downloadedFilePath = progress.filePath;
        }
      }
    } finally {
      await progressSub.cancel();
    }
  }

  Future<void> installUpdate() async {
    if (downloadedFilePath != null) {
      try {
        await _updateService.installUpdate(downloadedFilePath!);
      } on UpdateInstallException catch (e) {
        _handleInstallError(e);
      } catch (e) {
        ToastUtil.show('安装失败: $e');
      }
    }
  }

  /// 根据异常类型将错误信息反映到 UI 进度状态或 Toast
  void _handleInstallError(UpdateInstallException e) {
    switch (e.type) {
      case UpdateInstallErrorType.missingInstallPermission:
        downloadProgress.value = DownloadProgress(
          status: DownloadStatus.failed,
          errorMessage: '需要安装权限，请前往系统设置开启',
          filePath: downloadedFilePath,
        );
        break;
      case UpdateInstallErrorType.storagePermissionDenied:
        downloadProgress.value = DownloadProgress(
          status: DownloadStatus.failed,
          errorMessage: '需要存储权限才能下载更新包，请前往系统设置开启',
          filePath: downloadedFilePath,
        );
        break;
      case UpdateInstallErrorType.insufficientStorage:
        downloadProgress.value = DownloadProgress(
          status: DownloadStatus.failed,
          errorMessage: '设备存储空间不足，请清理后重试',
          filePath: downloadedFilePath,
        );
        break;
      case UpdateInstallErrorType.invalidDownloadFile:
        downloadProgress.value = DownloadProgress(
          status: DownloadStatus.failed,
          errorMessage: e.message,
          filePath: downloadedFilePath,
        );
        break;
      case UpdateInstallErrorType.openApkFailed:
        downloadProgress.value = DownloadProgress(
          status: DownloadStatus.failed,
          errorMessage: e.message,
          filePath: downloadedFilePath,
        );
        break;
      case UpdateInstallErrorType.unknown:
        ToastUtil.show(e.message);
        break;
    }
  }

  Future<void> openInstallPermissionSettings() async {
    await openAppSettings();
  }

  void reset() {
    downloadProgress.value = DownloadProgress(status: DownloadStatus.idle);
    downloadedFilePath = null;
  }
}
