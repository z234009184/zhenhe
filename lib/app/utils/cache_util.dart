import 'package:zhenhe/app/utils/app_constants.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/common/cached_network_image_widget.dart';
import '../../app_session.dart';
import 'downloader/download_manager.dart';

class CacheUtil {
  /// 清除所有缓存
  static Future<void> clearAllCache() async {
    try {
      // 清除网络缓存
      await _clearNetworkCache();

      // 清除本地存储缓存（保留用户设置）
      // await _clearStorageCache();

      // 清除下载缓存
      await _clearDownloadCache();

      // 清除图片缓存
      await _clearImageCache();
    } catch (e) {
      logger.e('清除缓存失败: $e');
      rethrow;
    }
  }

  /// 清除网络缓存
  static Future<void> _clearNetworkCache() async {
    await CachedNetworkImageWidget.clearDiskCache();
    logger.i('图片磁盘缓存清除成功');

    CachedNetworkImageWidget.clearMemoryCache();
    logger.i('图片内存缓存清除成功');

    await app.http.clearPersistentCache();
    logger.i('HTTP 持久缓存清除成功');
  }

  /// 清除下载缓存
  static Future<void> _clearDownloadCache() async {
    try {
      final downloadManager = Get.find<DownloadManager>();
      await downloadManager.deleteAllDownloads();
      logger.i('通过DownloadManager清除下载任务成功');
    } catch (e) {
      logger.w('通过DownloadManager清除失败，使用备用方案: $e');
      await _manualClearDownloadCache();
    }
  }

  /// 手动清除下载缓存
  static Future<void> _manualClearDownloadCache() async {
    final directory = await getApplicationDocumentsDirectory();
    final videoPath = '${directory.path}/DBVideo';
    final videoDir = Directory(videoPath);

    if (await videoDir.exists()) {
      await videoDir.delete(recursive: true);
      logger.i('移动端下载缓存清除成功: $videoPath');
    }

    final downloadDir = await getDownloadsDirectory();
    if (downloadDir != null) {
      final desktopVideoPath = '${downloadDir.path}/DBVideo';
      final desktopVideoDir = Directory(desktopVideoPath);
      if (await desktopVideoDir.exists()) {
        await desktopVideoDir.delete(recursive: true);
        logger.i('桌面端下载缓存清除成功: $desktopVideoPath');
      }
    }

    final tempDir = await getTemporaryDirectory();
    final tempVideoPath = '${tempDir.path}/DBVideo';
    final tempVideoDir = Directory(tempVideoPath);
    if (await tempVideoDir.exists()) {
      await tempVideoDir.delete(recursive: true);
      logger.i('临时目录下载缓存清除成功: $tempVideoPath');
    }

    await app.downloadBox.erase();
    logger.i('下载记录清除成功');

    await videoDir.create(recursive: true);
    logger.i('重新创建下载目录: $videoPath');
  }

  /// 清除图片缓存
  static Future<void> _clearImageCache() async {
    final directory = await getApplicationDocumentsDirectory();

    final imageCachePath = '${directory.path}/imageCache';
    final imageCacheDir = Directory(imageCachePath);
    if (await imageCacheDir.exists()) {
      await imageCacheDir.delete(recursive: true);
      logger.i('自定义图片缓存清除成功');
    }

    final cachedImagePath = '${directory.path}/libCachedImageData';
    final cachedImageDir = Directory(cachedImagePath);
    if (await cachedImageDir.exists()) {
      await cachedImageDir.delete(recursive: true);
      logger.i('CachedNetworkImage缓存清除成功');
    }

    final tempDir = await getTemporaryDirectory();
    final tempImageCachePath = '${tempDir.path}/cached_network_image';
    final tempImageCacheDir = Directory(tempImageCachePath);
    if (await tempImageCacheDir.exists()) {
      await tempImageCacheDir.delete(recursive: true);
      logger.i('临时目录图片缓存清除成功');
    }

    final flutterImageCachePath = '${tempDir.path}/flutter_image_cache';
    final flutterImageCacheDir = Directory(flutterImageCachePath);
    if (await flutterImageCacheDir.exists()) {
      await flutterImageCacheDir.delete(recursive: true);
      logger.i('Flutter图片缓存清除成功');
    }
  }

  /// 获取缓存大小
  static Future<String> getCacheSize() async {
    try {
      int totalSize = 0;

      // 计算网络缓存大小
      final directory = await getApplicationDocumentsDirectory();
      final cachePath = '${directory.path}/${AppConstants.cachePath}';
      final cacheDir = Directory(cachePath);
      if (await cacheDir.exists()) {
        totalSize += await _getDirectorySize(cacheDir);
      }

      // 计算下载缓存大小
      final videoPath = '${directory.path}/DBVideo';
      final videoDir = Directory(videoPath);
      if (await videoDir.exists()) {
        totalSize += await _getDirectorySize(videoDir);
      }

      // 计算桌面端下载目录大小（如果存在）
      final downloadDir = await getDownloadsDirectory();
      if (downloadDir != null) {
        final desktopVideoPath = '${downloadDir.path}/DBVideo';
        final desktopVideoDir = Directory(desktopVideoPath);
        if (await desktopVideoDir.exists()) {
          totalSize += await _getDirectorySize(desktopVideoDir);
        }
      }

      // 计算图片缓存大小
      final imageCachePath = '${directory.path}/imageCache';
      final imageCacheDir = Directory(imageCachePath);
      if (await imageCacheDir.exists()) {
        totalSize += await _getDirectorySize(imageCacheDir);
      }

      final cachedImagePath = '${directory.path}/libCachedImageData';
      final cachedImageDir = Directory(cachedImagePath);
      if (await cachedImageDir.exists()) {
        totalSize += await _getDirectorySize(cachedImageDir);
      }

      // 计算系统临时目录中的图片缓存
      final tempDir = await getTemporaryDirectory();
      final tempImageCachePath = '${tempDir.path}/cached_network_image';
      final tempImageCacheDir = Directory(tempImageCachePath);
      if (await tempImageCacheDir.exists()) {
        totalSize += await _getDirectorySize(tempImageCacheDir);
      }

      // 计算Flutter图片缓存
      final flutterImageCachePath = '${tempDir.path}/flutter_image_cache';
      final flutterImageCacheDir = Directory(flutterImageCachePath);
      if (await flutterImageCacheDir.exists()) {
        totalSize += await _getDirectorySize(flutterImageCacheDir);
      }

      return _formatFileSize(totalSize);
    } catch (e) {
      logger.e('获取缓存大小失败: $e');
      return '0 MB';
    }
  }

  /// 获取网络缓存大小
  static Future<String> getNetworkCacheSize() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final cachePath = '${directory.path}/${AppConstants.cachePath}';
      final cacheDir = Directory(cachePath);
      if (await cacheDir.exists()) {
        int size = await _getDirectorySize(cacheDir);
        return _formatFileSize(size);
      }
      return '0 MB';
    } catch (e) {
      logger.e('获取网络缓存大小失败: $e');
      return '0 MB';
    }
  }

  /// 获取下载缓存大小
  static Future<String> getDownloadCacheSize() async {
    try {
      int totalSize = 0;

      // 计算移动端下载目录大小
      final directory = await getApplicationDocumentsDirectory();
      final videoPath = '${directory.path}/DBVideo';
      final videoDir = Directory(videoPath);
      if (await videoDir.exists()) {
        int mobileSize = await _getDirectorySize(videoDir);
        totalSize += mobileSize;
        logger.i('移动端下载缓存大小: ${_formatFileSize(mobileSize)}');
      }

      // 计算桌面端下载目录大小（如果存在）
      final downloadDir = await getDownloadsDirectory();
      if (downloadDir != null) {
        final desktopVideoPath = '${downloadDir.path}/DBVideo';
        final desktopVideoDir = Directory(desktopVideoPath);
        if (await desktopVideoDir.exists()) {
          int desktopSize = await _getDirectorySize(desktopVideoDir);
          totalSize += desktopSize;
          logger.i('桌面端下载缓存大小: ${_formatFileSize(desktopSize)}');
        }
      }

      logger.i('总下载缓存大小: ${_formatFileSize(totalSize)}');
      return _formatFileSize(totalSize);
    } catch (e) {
      logger.e('获取下载缓存大小失败: $e');
      return '0 MB';
    }
  }

  /// 获取图片缓存大小
  static Future<String> getImageCacheSize() async {
    try {
      int totalSize = 0;

      // 计算应用文档目录中的图片缓存
      final directory = await getApplicationDocumentsDirectory();

      // 计算自定义图片缓存大小
      final imageCachePath = '${directory.path}/imageCache';
      final imageCacheDir = Directory(imageCachePath);
      if (await imageCacheDir.exists()) {
        int customSize = await _getDirectorySize(imageCacheDir);
        totalSize += customSize;
        logger.i('自定义图片缓存大小: ${_formatFileSize(customSize)}');
      }

      // 计算 cached_network_image 缓存大小
      final cachedImagePath = '${directory.path}/libCachedImageData';
      final cachedImageDir = Directory(cachedImagePath);
      if (await cachedImageDir.exists()) {
        int cachedSize = await _getDirectorySize(cachedImageDir);
        totalSize += cachedSize;
        logger.i('CachedNetworkImage缓存大小: ${_formatFileSize(cachedSize)}');
      }

      // 计算系统临时目录中的图片缓存
      final tempDir = await getTemporaryDirectory();
      final tempImageCachePath = '${tempDir.path}/cached_network_image';
      final tempImageCacheDir = Directory(tempImageCachePath);
      if (await tempImageCacheDir.exists()) {
        int tempSize = await _getDirectorySize(tempImageCacheDir);
        totalSize += tempSize;
        logger.i('临时目录图片缓存大小: ${_formatFileSize(tempSize)}');
      }

      // 计算Flutter图片缓存
      final flutterImageCachePath = '${tempDir.path}/flutter_image_cache';
      final flutterImageCacheDir = Directory(flutterImageCachePath);
      if (await flutterImageCacheDir.exists()) {
        int flutterSize = await _getDirectorySize(flutterImageCacheDir);
        totalSize += flutterSize;
        logger.i('Flutter图片缓存大小: ${_formatFileSize(flutterSize)}');
      }

      logger.i('总图片缓存大小: ${_formatFileSize(totalSize)}');
      return _formatFileSize(totalSize);
    } catch (e) {
      logger.e('获取图片缓存大小失败: $e');
      return '0 MB';
    }
  }

  /// 获取目录大小
  static Future<int> _getDirectorySize(Directory dir) async {
    int size = 0;
    try {
      await for (FileSystemEntity entity in dir.list(recursive: true)) {
        if (entity is File) {
          size += await entity.length();
        }
      }
    } catch (e) {
      logger.e('计算目录大小失败: $e');
    }
    return size;
  }

  /// 格式化文件大小
  static String _formatFileSize(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    } else if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    } else if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    } else {
      return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
    }
  }
}
