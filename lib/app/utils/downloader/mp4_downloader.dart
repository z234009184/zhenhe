import 'dart:io';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:get/get.dart';

import '../../../app_session.dart';
import 'download_manager.dart';

/// MP4下载器
///
/// 负责下载MP4格式的视频文件
class MP4Downloader extends GetxController {
  final Dio _dio = Dio();
  final Map<String, CancelToken> _cancelTokens = {};

  // 回调函数
  Function(String taskId, double progress, int downloadedSize, int totalSize)?
  onProgress;
  Function(String taskId)? onComplete;
  Function(String taskId, String error)? onError;

  MP4Downloader() {
    _setupDio();
  }

  /// 设置Dio配置
  void _setupDio() {
    _dio.options = BaseOptions(
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
      sendTimeout: const Duration(seconds: 30),
      headers: {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
      },
    );

    _dio.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () {
        final client = HttpClient();
        client.badCertificateCallback = (cert, host, port) => true;
        return client;
      },
    );
  }

  /// 开始下载MP4文件
  Future<void> startDownload(DownloadTask task) async {
    try {
      logger.i('开始下载MP4: ${task.id}');

      // 检查文件是否已存在
      final file = File(task.filePath);
      if (await file.exists()) {
        // 检查文件大小，如果文件完整则直接完成
        final fileSize = await file.length();
        if (fileSize > 0) {
          logger.i('MP4文件已存在: ${task.filePath}');
          onComplete?.call(task.id);
          return;
        }
      }

      // 创建取消令牌
      final cancelToken = CancelToken();
      _cancelTokens[task.id] = cancelToken;

      // 开始下载
      await _dio.download(
        task.videoUrl,
        task.filePath,
        cancelToken: cancelToken,
        onReceiveProgress: (received, total) {
          if (total != -1) {
            final progress = received / total;
            onProgress?.call(task.id, progress, received, total);
          }
        },
      );

      // 下载完成
      onComplete?.call(task.id);
      _cancelTokens.remove(task.id);

      logger.i('MP4下载完成: ${task.id}');
    } catch (e) {
      _cancelTokens.remove(task.id);
      if (e is DioException && e.type == DioExceptionType.cancel) {
        logger.i('MP4下载已取消: ${task.id}');
      } else {
        logger.e('MP4下载失败: ${task.id}, 错误: $e');
        onError?.call(task.id, e.toString());
      }
    }
  }

  /// 暂停下载
  Future<void> pauseDownload(String taskId) async {
    try {
      final cancelToken = _cancelTokens[taskId];
      if (cancelToken != null && !cancelToken.isCancelled) {
        cancelToken.cancel();
        _cancelTokens.remove(taskId);
        logger.i('MP4下载已暂停: $taskId');
      }
    } catch (e) {
      logger.e('暂停MP4下载失败: $taskId, 错误: $e');
    }
  }

  /// 取消下载
  Future<void> cancelDownload(String taskId) async {
    try {
      final cancelToken = _cancelTokens[taskId];
      if (cancelToken != null && !cancelToken.isCancelled) {
        cancelToken.cancel('用户取消下载');
        logger.i('取消MP4下载: $taskId');
      }
      // 清理取消令牌
      _cancelTokens.remove(taskId);
    } catch (e) {
      logger.e('取消MP4下载失败: $e');
    }
  }

  /// 恢复下载
  Future<void> resumeDownload(DownloadTask task) async {
    try {
      logger.i('恢复MP4下载: ${task.id}');

      // 检查文件是否存在
      final file = File(task.filePath);
      int startByte = 0;

      if (await file.exists()) {
        startByte = await file.length();
        logger.i('MP4文件已存在，从字节 $startByte 开始续传');
      }

      // 创建取消令牌
      final cancelToken = CancelToken();
      _cancelTokens[task.id] = cancelToken;

      // 设置Range头进行断点续传
      final options = Options(
        headers: startByte > 0 ? {'Range': 'bytes=$startByte-'} : {},
      );

      // 开始下载
      await _dio.download(
        task.videoUrl,
        task.filePath,
        cancelToken: cancelToken,
        options: options,
        onReceiveProgress: (received, total) {
          if (total != -1) {
            final actualReceived = startByte + received;
            final actualTotal = startByte + total;
            final progress = actualReceived / actualTotal;
            onProgress?.call(task.id, progress, actualReceived, actualTotal);
          }
        },
      );

      // 下载完成
      onComplete?.call(task.id);
      _cancelTokens.remove(task.id);

      logger.i('MP4恢复下载完成: ${task.id}');
    } catch (e) {
      _cancelTokens.remove(task.id);
      if (e is DioException && e.type == DioExceptionType.cancel) {
        logger.i('MP4恢复下载已取消: ${task.id}');
      } else {
        logger.e('MP4恢复下载失败: ${task.id}, 错误: $e');
        onError?.call(task.id, e.toString());
      }
    }
  }

  /// 删除下载文件
  Future<void> deleteDownload(String taskId) async {
    try {
      // 暂停下载
      await pauseDownload(taskId);

      // 从DownloadManager获取文件路径并删除文件
      final downloadManager = Get.find<DownloadManager>();
      final tasks = downloadManager.downloadTasks;
      final task = tasks.firstWhereOrNull((t) => t.id == taskId);

      if (task != null && !task.isM3U8) {
        final file = File(task.filePath);
        if (await file.exists()) {
          await file.delete();
          logger.i('MP4文件已删除: ${task.filePath}');
        } else {
          logger.w('MP4文件不存在: ${task.filePath}');
        }
      }

      logger.i('MP4下载文件删除完成: $taskId');
    } catch (e) {
      logger.e('删除MP4下载文件失败: $taskId, 错误: $e');
    }
  }

  /// 删除所有下载文件
  Future<void> deleteAllDownloads() async {
    try {
      // 暂停所有下载
      for (final taskId in _cancelTokens.keys) {
        await pauseDownload(taskId);
      }

      // 删除所有MP4文件
      await _deleteAllMP4Files();

      logger.i('所有MP4下载已暂停并删除');
    } catch (e) {
      logger.e('暂停所有MP4下载失败: $e');
    }
  }

  /// 删除所有MP4文件
  Future<void> _deleteAllMP4Files() async {
    try {
      // 从DownloadManager获取所有MP4任务并删除文件
      final downloadManager = Get.find<DownloadManager>();
      final tasks = downloadManager.downloadTasks;

      for (final task in tasks) {
        if (!task.isM3U8) {
          final file = File(task.filePath);
          if (await file.exists()) {
            await file.delete();
            logger.i('MP4文件已删除: ${task.filePath}');
          }
        }
      }

      logger.i('所有MP4文件删除完成');
    } catch (e) {
      logger.e('删除所有MP4文件失败: $e');
    }
  }

  /// 获取文件大小
  Future<int> getFileSize(String url) async {
    try {
      final response = await _dio.head(url);
      final contentLength = response.headers.value('content-length');
      if (contentLength != null) {
        return int.parse(contentLength);
      }
    } catch (e) {
      logger.e('获取文件大小失败: $e');
    }
    return 0;
  }

  /// 检查URL是否支持断点续传
  Future<bool> supportsRangeRequests(String url) async {
    try {
      final response = await _dio.head(url);
      final acceptRanges = response.headers.value('accept-ranges');
      return acceptRanges == 'bytes';
    } catch (e) {
      logger.e('检查断点续传支持失败: $e');
      return false;
    }
  }

  @override
  void onClose() {
    // 取消所有下载
    for (final cancelToken in _cancelTokens.values) {
      if (!cancelToken.isCancelled) {
        cancelToken.cancel();
      }
    }
    _cancelTokens.clear();
    super.onClose();
  }
}
