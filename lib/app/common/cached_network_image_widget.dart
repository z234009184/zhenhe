import 'dart:io';
import 'package:avatar_plus/avatar_plus.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shimmer/shimmer.dart';

/// 封装的网络图片组件
///
/// 基于 cached_network_image 提供高性能的网络图片加载，包括：
/// - 智能缓存管理
/// - 加载状态处理
/// - 内存优化
/// - 错误处理
/// - 占位符支持
class CachedNetworkImageWidget extends StatelessWidget {
  static const String _defaultUserAgent =
      'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';

  final String url;
  final double? width;
  final double? height;
  final double borderRadius;
  final bool defaultPlaceholder;
  final BoxFit fit;
  final Widget? customPlaceholder;
  final Widget? customErrorWidget;

  const CachedNetworkImageWidget(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.borderRadius = 4,
    this.defaultPlaceholder = true,
    this.fit = BoxFit.cover,
    this.customPlaceholder,
    this.customErrorWidget,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: CachedNetworkImage(
        imageUrl: url,
        width: width,
        height: height,
        fit: fit,
        httpHeaders: headersForUrl(url),
        placeholder: (context, url) {
          return _buildPlaceholder();
        },
        errorWidget: (context, url, error) {
          return _buildErrorWidget();
        },
        // imageBuilder: (context, imageProvider) {
        //   print('✅ 图片加载成功: $url');
        //   return Image(
        //     image: imageProvider,
        //     width: width,
        //     height: height,
        //     fit: fit,
        //   );
        // },
      ),
    );
  }

  /// 根据 URL 获取合适的请求头
  static Map<String, String> headersForUrl(String url) {
    final headers = <String, String>{'User-Agent': _defaultUserAgent};
    if (!_isDoubanImageUrl(url)) {
      return headers;
    }

    final referer = _resolveDoubanReferer(url);
    headers.addAll({
      'Referer': referer,
      'Origin': referer.endsWith('/')
          ? referer.substring(0, referer.length - 1)
          : referer,
      'Accept':
          'image/avif,image/webp,image/apng,image/svg+xml,image/*,*/*;q=0.8',
      'Accept-Language': 'zh-CN,zh;q=0.9,en;q=0.8',
      'Cache-Control': 'no-cache',
      'Pragma': 'no-cache',
    });
    return headers;
  }

  static bool _isDoubanImageUrl(String url) {
    final lowerUrl = url.toLowerCase();
    return lowerUrl.contains('doubanio.com') || lowerUrl.contains('douban.com');
  }

  static String _resolveDoubanReferer(String url) {
    final lowerUrl = url.toLowerCase();
    final isCelebrityImage =
        lowerUrl.contains('/view/personage/') ||
        lowerUrl.contains('/view/celebrity/') ||
        lowerUrl.contains('/personage/') ||
        lowerUrl.contains('/celebrity/');
    return isCelebrityImage
        ? 'https://www.douban.com/'
        : 'https://movie.douban.com/';
  }

  /// 构建占位符
  Widget _buildPlaceholder() {
    if (customPlaceholder != null) {
      return customPlaceholder!;
    }

    if (defaultPlaceholder) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(borderRadius),
        ),
        child: Shimmer.fromColors(
          baseColor: AppColors.background,
          highlightColor: AppColors.cardBackground,
          child: Container(
            width: width,
            height: height,
            decoration: BoxDecoration(
              color: AppColors.cardBackground,
              borderRadius: BorderRadius.circular(borderRadius),
            ),
          ),
        ),
      );
    }

    return Container(
      width: width,
      height: height,
      color: Colors.grey[300],
      child: const Center(child: CircularProgressIndicator()),
    );
  }

  /// 构建错误组件
  Widget _buildErrorWidget() {
    if (customErrorWidget != null) {
      return customErrorWidget!;
    }

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: Center(
        child: Icon(
          Icons.broken_image_outlined,
          color: Colors.white.withValues(alpha: 0.45),
          size:
              (width != null && width! < 60) || (height != null && height! < 60)
              ? 18
              : 28,
        ),
      ),
    );
  }

  /// 预加载图片
  static Future<void> preloadImage(String url) async {
    try {
      await precacheImage(
        CachedNetworkImageProvider(url, headers: headersForUrl(url)),
        Get.context!,
      );
    } catch (e) {
      debugPrint('预加载图片失败: $url, 错误: $e');
    }
  }

  /// 批量预加载图片
  static Future<void> preloadImages(List<String> urls) async {
    final futures = urls.map((url) => preloadImage(url)).toList();
    await Future.wait(futures);
  }

  /// 清除磁盘缓存
  static Future<bool> clearDiskCache() async {
    return await CachedNetworkImage.evictFromCache('');
  }

  /// 清除内存缓存
  static void clearMemoryCache() {
    CachedNetworkImage.evictFromCache('');
  }

  /// 清除指定 URL 的磁盘缓存
  static Future<bool> clearDiskCacheForUrl(String url) async {
    return await CachedNetworkImage.evictFromCache(url);
  }

  /// 获取缓存图片文件
  static Future<File?> getCachedImageFile(String url) async {
    // cached_network_image 不直接提供获取缓存文件的方法
    // 这里返回 null，实际使用中可以通过其他方式获取
    return null;
  }
}

/// 圆形网络图片组件
class CachedNetworkImageCircle extends StatelessWidget {
  final String url;
  final double radius;
  final Widget? errorWidget;
  final String? fallbackText;
  final Color? backgroundColor;

  const CachedNetworkImageCircle(
    this.url, {
    super.key,
    this.radius = 20,
    this.errorWidget,
    this.fallbackText,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor ?? Colors.grey[300],
      child: ClipOval(
        child: CachedNetworkImageWidget(
          url,
          width: radius * 2,
          height: radius * 2,
          fit: BoxFit.cover,
          customErrorWidget:
              errorWidget ??
              (fallbackText != null
                  ? Center(
                      child: Text(
                        fallbackText!,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: radius,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    )
                  : null),
        ),
      ),
    );
  }
}

/// 头像网络图片组件
class CachedNetworkImageAvatar extends StatelessWidget {
  final String url;
  final double radius;
  final String? uuid;
  final Color? backgroundColor;

  const CachedNetworkImageAvatar(
    this.url, {
    super.key,
    this.radius = 35,
    this.uuid,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: backgroundColor ?? Colors.grey[300],
      ),
      clipBehavior: Clip.hardEdge,
      child: CachedNetworkImageWidget(
        url,
        width: radius * 2,
        height: radius * 2,
        fit: BoxFit.cover,
        customErrorWidget: AvatarPlus(
          uuid ?? '${DateTime.now().millisecondsSinceEpoch}',
        ),
      ),
    );
  }
}
