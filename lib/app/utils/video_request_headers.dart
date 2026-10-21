import 'dart:io';

/// 视频播放请求头。
///
/// 部分 m3u8 源会按 User-Agent 或 Referer 做防盗链判断。macOS AVPlayer
/// 默认请求头和 iOS 设备不同，可能触发 403/404；这里仅在 macOS 模拟
/// iPhone Safari，移动端保持平台播放器默认行为，避免额外 Referer 触发 403。
class VideoRequestHeaders {
  static const String _iphoneSafariUserAgent =
      'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) '
      'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 '
      'Mobile/15E148 Safari/604.1';

  static Map<String, String> forUrl(String url) {
    if (!Platform.isMacOS) return const <String, String>{};

    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) return const <String, String>{};
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      return const <String, String>{};
    }

    final headers = <String, String>{
      'User-Agent': _iphoneSafariUserAgent,
      'Accept':
          'application/vnd.apple.mpegurl,application/x-mpegURL,video/*,*/*;q=0.8',
      'Accept-Language': 'zh-CN,zh;q=0.9,en;q=0.8',
    };

    if (!_isLocalhost(uri)) {
      headers['Referer'] = _originWithTrailingSlash(uri);
    }

    return headers;
  }

  /// 电视通过本地代理访问媒体时使用的上游请求头。
  ///
  /// 与本机播放器不同，电视不会继承应用的 User-Agent 和 Referer，因此代理
  /// 需要显式模拟移动端浏览器；这些值只发往原媒体源，不会暴露给电视。
  static Map<String, String> forCasting(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !uri.hasScheme ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      return const <String, String>{};
    }
    final headers = <String, String>{
      'User-Agent': _iphoneSafariUserAgent,
      'Accept':
          'application/vnd.apple.mpegurl,application/x-mpegURL,video/*,*/*;q=0.8',
      'Accept-Language': 'zh-CN,zh;q=0.9,en;q=0.8',
    };
    if (!_isLocalhost(uri)) headers['Referer'] = _originWithTrailingSlash(uri);
    return headers;
  }

  static bool _isLocalhost(Uri uri) {
    return uri.host == 'localhost' ||
        uri.host == '127.0.0.1' ||
        uri.host == '::1' ||
        InternetAddress.tryParse(uri.host)?.isLoopback == true;
  }

  static String _originWithTrailingSlash(Uri uri) {
    final port = uri.hasPort ? ':${uri.port}' : '';
    return '${uri.scheme}://${uri.host}$port/';
  }
}
