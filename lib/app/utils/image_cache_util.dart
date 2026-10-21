import 'dart:io';
import 'dart:typed_data';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:logger/logger.dart';
import 'package:get/get.dart';
import '../common/cached_network_image_widget.dart';

/// 图片缓存优化工具类
///
/// 提供智能图片缓存管理，包括：
/// - 内存缓存优化
/// - 磁盘缓存管理
/// - 图片预加载
/// - 缓存清理策略
/// - 网络图片优化
class ImageCacheUtil {
  static final Logger _logger = Logger();

  // 缓存配置
  static const int _maxMemoryCacheSize = 100; // 最大内存缓存数量
  static const Duration _cacheExpiry = Duration(days: 7); // 缓存过期时间

  // 内存缓存
  static final Map<String, Uint8List> _memoryCache = {};
  static final Map<String, DateTime> _memoryCacheTimestamps = {};

  // 磁盘缓存路径
  static String? _cacheDir;

  /// 初始化缓存目录
  static Future<void> initialize() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      _cacheDir = '${directory.path}/image_cache';

      // 创建缓存目录
      final cacheDirectory = Directory(_cacheDir!);
      if (!await cacheDirectory.exists()) {
        await cacheDirectory.create(recursive: true);
      }

      _logger.d('图片缓存目录初始化完成: $_cacheDir');
    } catch (e) {
      _logger.e('初始化图片缓存目录失败: $e');
    }
  }

  /// 获取缓存图片
  ///
  /// [url] 图片URL
  /// [width] 图片宽度
  /// [height] 图片高度
  static Future<Uint8List?> getCachedImage(
    String url, {
    int? width,
    int? height,
  }) async {
    final cacheKey = _generateCacheKey(url, width, height);

    // 先检查内存缓存
    final memoryCached = _memoryCache[cacheKey];
    if (memoryCached != null) {
      _logger.d('命中内存缓存: $cacheKey');
      return memoryCached;
    }

    // 检查磁盘缓存
    if (_cacheDir != null) {
      final file = File('$_cacheDir/$cacheKey');
      if (await file.exists()) {
        try {
          final bytes = await file.readAsBytes();

          // 存入内存缓存
          _setMemoryCache(cacheKey, bytes);

          _logger.d('命中磁盘缓存: $cacheKey');
          return bytes;
        } catch (e) {
          _logger.e('读取磁盘缓存失败: $e');
        }
      }
    }

    return null;
  }

  /// 缓存图片
  ///
  /// [url] 图片URL
  /// [bytes] 图片字节数据
  /// [width] 图片宽度
  /// [height] 图片高度
  static Future<void> cacheImage(
    String url,
    Uint8List bytes, {
    int? width,
    int? height,
  }) async {
    final cacheKey = _generateCacheKey(url, width, height);

    // 存入内存缓存
    _setMemoryCache(cacheKey, bytes);

    // 存入磁盘缓存
    if (_cacheDir != null) {
      try {
        final file = File('$_cacheDir/$cacheKey');
        await file.writeAsBytes(bytes);
        _logger.d('图片已缓存到磁盘: $cacheKey');
      } catch (e) {
        _logger.e('缓存图片到磁盘失败: $e');
      }
    }
  }

  /// 设置内存缓存
  static void _setMemoryCache(String key, Uint8List bytes) {
    // 检查缓存大小限制
    if (_memoryCache.length >= _maxMemoryCacheSize) {
      _cleanupMemoryCache();
    }

    _memoryCache[key] = bytes;
    _memoryCacheTimestamps[key] = DateTime.now();
  }

  /// 清理内存缓存
  static void _cleanupMemoryCache() {
    if (_memoryCache.isEmpty) return;

    // 按时间排序，删除最旧的缓存
    final sortedEntries = _memoryCacheTimestamps.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));

    // 删除最旧的20%缓存
    final deleteCount = (_memoryCache.length * 0.2).ceil();
    for (int i = 0; i < deleteCount && i < sortedEntries.length; i++) {
      final key = sortedEntries[i].key;
      _memoryCache.remove(key);
      _memoryCacheTimestamps.remove(key);
    }

    _logger.d('清理内存缓存: 删除了 $deleteCount 项');
  }

  /// 生成缓存键
  static String _generateCacheKey(String url, int? width, int? height) {
    final uri = Uri.parse(url);
    final baseKey = '${uri.host}${uri.path}';
    final sizeKey = width != null && height != null ? '_${width}x$height' : '';
    return '${baseKey.hashCode}$sizeKey';
  }

  /// 预加载图片
  ///
  /// [urls] 图片URL列表
  /// [width] 图片宽度
  /// [height] 图片高度
  static Future<void> preloadImages(
    List<String> urls, {
    int? width,
    int? height,
  }) async {
    if (urls.isEmpty) return;

    _logger.d('开始预加载图片: ${urls.length} 张');

    // 并行预加载
    final futures = urls.map((url) => _preloadSingleImage(url, width, height));
    await Future.wait(futures);

    _logger.d('图片预加载完成');
  }

  /// 预加载单张图片
  static Future<void> _preloadSingleImage(
    String url,
    int? width,
    int? height,
  ) async {
    try {
      // 检查是否已缓存
      final cached = await getCachedImage(url, width: width, height: height);
      if (cached != null) return;

      // 使用CachedNetworkImage预加载
      await precacheImage(
        CachedNetworkImageProvider(
          url,
          headers: CachedNetworkImageWidget.headersForUrl(url),
        ),
        Get.context!,
      );

      _logger.d('预加载图片成功: $url');
    } catch (e) {
      _logger.e('预加载图片失败: $url, 错误: $e');
    }
  }

  /// 清理过期缓存
  static Future<void> cleanupExpiredCache() async {
    final now = DateTime.now();

    // 清理内存缓存
    _memoryCacheTimestamps.removeWhere((key, timestamp) {
      if (now.difference(timestamp) > _cacheExpiry) {
        _memoryCache.remove(key);
        return true;
      }
      return false;
    });

    // 清理磁盘缓存
    if (_cacheDir != null) {
      try {
        final directory = Directory(_cacheDir!);
        if (await directory.exists()) {
          final files = await directory.list().toList();
          int deletedCount = 0;

          for (final file in files) {
            if (file is File) {
              final stat = await file.stat();
              if (now.difference(stat.modified) > _cacheExpiry) {
                await file.delete();
                deletedCount++;
              }
            }
          }

          _logger.d('清理过期磁盘缓存: 删除了 $deletedCount 个文件');
        }
      } catch (e) {
        _logger.e('清理磁盘缓存失败: $e');
      }
    }
  }

  /// 清理所有缓存
  static Future<void> clearAllCache() async {
    // 清理内存缓存
    _memoryCache.clear();
    _memoryCacheTimestamps.clear();

    // 清理 extended_image 缓存
    try {
      await CachedNetworkImageWidget.clearDiskCache();
      CachedNetworkImageWidget.clearMemoryCache();
      _logger.d('Extended Image 缓存已清理');
    } catch (e) {
      _logger.e('清理 Extended Image 缓存失败: $e');
    }

    // 清理磁盘缓存
    if (_cacheDir != null) {
      try {
        final directory = Directory(_cacheDir!);
        if (await directory.exists()) {
          await directory.delete(recursive: true);
          await directory.create(recursive: true);
        }
      } catch (e) {
        _logger.e('清理磁盘缓存失败: $e');
      }
    }

    _logger.d('所有图片缓存已清理');
  }

  /// 获取缓存统计信息
  static Map<String, dynamic> getCacheStats() {
    return {
      'memoryCacheSize': _memoryCache.length,
      'maxMemoryCacheSize': _maxMemoryCacheSize,
      'cacheDir': _cacheDir,
    };
  }

  /// 优化网络图片加载
  ///
  /// [url] 图片URL
  /// [width] 目标宽度
  /// [height] 目标高度
  /// [fit] 图片适应方式
  static Widget buildOptimizedImage(
    String url, {
    int? width,
    int? height,
    BoxFit fit = BoxFit.cover,
    Widget? placeholder,
    Widget? errorWidget,
  }) {
    return CachedNetworkImageWidget(
      url,
      width: width?.toDouble(),
      height: height?.toDouble(),
      fit: fit,
      customPlaceholder: placeholder,
      customErrorWidget: errorWidget,
    );
  }
}
