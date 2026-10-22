import 'package:cached_network_image/cached_network_image.dart';
import 'package:zhenhe/app/common/cached_network_image_widget.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app_session.dart';

/// 图片预加载工具
///
/// 提供智能的图片预加载功能，优化首页滑动性能
class ImagePreloadUtil {
  static final Map<String, bool> _preloadedImages = {};
  static const int _maxPreloadCount = 50; // 最大预加载数量

  /// 预加载图片列表
  static Future<void> preloadImages(List<String> urls) async {
    final validUrls = urls
        .where((url) => url.isNotEmpty && !_preloadedImages.containsKey(url))
        .take(_maxPreloadCount)
        .toList();

    if (validUrls.isEmpty) return;

    logger.i('开始预加载 ${validUrls.length} 张图片');

    // 批量预加载
    final futures = validUrls.map((url) => _preloadSingleImage(url));
    await Future.wait(futures);

    logger.i('图片预加载完成');
  }

  /// 预加载单张图片
  static Future<void> _preloadSingleImage(String url) async {
    try {
      await precacheImage(
        CachedNetworkImageProvider(
          url,
          headers: CachedNetworkImageWidget.headersForUrl(url),
        ),
        Get.context!,
      );
      _preloadedImages[url] = true;
    } catch (e) {
      logger.w('预加载图片失败: $url, 错误: $e');
    }
  }

  /// 预加载首页推荐图片
  static Future<void> preloadHomeImages(
    List<dynamic> hotList,
    List<dynamic> discoverList,
  ) async {
    final List<String> imageUrls = [];

    // 收集热门列表图片
    for (final typeModel in hotList) {
      if (typeModel.movieList != null) {
        for (final movie in typeModel.movieList.take(3)) {
          if (movie.cover != null && movie.cover.isNotEmpty) {
            imageUrls.add(movie.cover);
          }
        }
      }
    }

    // 收集发现列表图片
    for (final typeModel in discoverList) {
      if (typeModel.movieList != null) {
        for (final movie in typeModel.movieList.take(10)) {
          if (movie.cover != null && movie.cover.isNotEmpty) {
            imageUrls.add(movie.cover);
          }
        }
      }
    }

    await preloadImages(imageUrls);
  }

  /// 清理预加载缓存
  static void clearPreloadCache() {
    _preloadedImages.clear();
    logger.i('图片预加载缓存已清理');
  }

  /// 获取预加载统计信息
  static Map<String, dynamic> getPreloadStats() {
    return {
      'preloadedCount': _preloadedImages.length,
      'preloadedUrls': _preloadedImages.keys.toList(),
    };
  }
}
