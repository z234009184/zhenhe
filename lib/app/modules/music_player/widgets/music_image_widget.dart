import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import '../../../design/colors/color_font.dart';

/// 统一的音乐封面图片组件
/// 处理不同平台的防盗链 headers 和加载失败逻辑
class MusicImageWidget extends StatelessWidget {
  final String? url;
  final String? source;
  final double width;
  final double height;
  final double borderRadius;
  final BoxFit fit;
  final Color? placeholderColor;
  final Color? placeholderIconColor;

  const MusicImageWidget({
    super.key,
    this.url,
    this.source,
    this.width = 48,
    this.height = 48,
    this.borderRadius = 8,
    this.fit = BoxFit.cover,
    this.placeholderColor,
    this.placeholderIconColor,
  });

  @override
  Widget build(BuildContext context) {
    if (url == null || url!.isEmpty) {
      return _buildPlaceholder();
    }

    // 处理 URL，确保使用 https
    final processedUrl = _processUrl(url!);
    final headers = _getHeaders(source);

    // 计算缓存大小（物理像素），避免加载过大图片导致内存溢出
    final int? memCacheWidth;
    final int? memCacheHeight;

    // 获取设备像素比，用于计算更清晰的缓存尺寸
    final pixelRatio = MediaQuery.of(context).devicePixelRatio;

    if (width != double.infinity) {
      memCacheWidth = (width * pixelRatio).toInt();
    } else {
      memCacheWidth = null;
    }

    if (height != double.infinity) {
      memCacheHeight = (height * pixelRatio).toInt();
    } else {
      memCacheHeight = null;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: CachedNetworkImage(
        imageUrl: processedUrl,
        httpHeaders: headers,
        width: width,
        height: height,
        fit: fit,
        // 添加内存缓存大小限制，优化滚动性能
        memCacheWidth: memCacheWidth,
        memCacheHeight: memCacheHeight,
        placeholder: (context, url) => _buildPlaceholder(loading: true),
        errorWidget: (context, url, error) => _buildPlaceholder(),
      ),
    );
  }

  /// 处理 URL (强制 https)
  String _processUrl(String url) {
    if (url.startsWith('http://')) {
      return url.replaceFirst('http://', 'https://');
    }
    return url;
  }

  /// 根据来源获取 Headers
  Map<String, String>? _getHeaders(String? source) {
    // 使用 PC 端 User-Agent，兼容性更好
    final Map<String, String> headers = {
      'User-Agent':
          'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
    };

    switch (source?.toLowerCase()) {
      case 'netease':
        headers['Referer'] = 'https://music.163.com/';
        break;
      case 'migu':
        // 咪咕图片通常不需要 Referer，或者特定 Referer 会导致 403
        // 尝试移除 Referer，仅保留 UA
        break;
      case 'joox':
        break;
      case 'qq':
        headers['Referer'] = 'https://y.qq.com/';
        break;
      case 'kuwo':
        headers['Referer'] = 'http://www.kuwo.cn/';
        break;
      default:
        // 如果没有 source，尝试根据域名判断
        if (url?.contains('music.126.net') == true ||
            url?.contains('163.com') == true) {
          headers['Referer'] = 'https://music.163.com/';
        }
      // 咪咕域名不设置 Referer
    }
    return headers;
  }

  /// 构建占位图/错误图
  Widget _buildPlaceholder({bool loading = false}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: placeholderColor ?? AppColors.cardBackground,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: Center(
        child: loading
            ? const CupertinoActivityIndicator(radius: 10)
            : Icon(
                CupertinoIcons.music_note,
                size: width > 20 ? width * 0.4 : 12,
                color: placeholderIconColor ?? AppColors.textTertiary,
              ),
      ),
    );
  }
}
