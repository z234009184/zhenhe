import 'package:zhenhe/app_session.dart';
import 'package:dio/dio.dart';

class DoubanBlockInterceptor extends Interceptor {
  static DateTime? _lastBlockLogAt;
  static const Duration _blockLogInterval = Duration(minutes: 5);

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    if (_isDoubanRequest(response.requestOptions.uri)) {
      // 检查是否是被拦截返回了HTML页面
      if (response.data is String) {
        final String data = response.data as String;
        if (data.contains('有异常请求从你的 IP 发出') ||
            (data.contains('douban.com') && data.contains('登录跳转'))) {
          _logBlockedRequest(response.requestOptions);
        }
      }
    }
    super.onResponse(response, handler);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (_isDoubanRequest(err.requestOptions.uri)) {
      if (err.response?.statusCode == 403) {
        _logBlockedRequest(
          err.requestOptions,
          statusCode: err.response?.statusCode,
        );
      }
    }
    super.onError(err, handler);
  }

  bool _isDoubanRequest(Uri uri) {
    return uri.host.contains('douban.com');
  }

  void _logBlockedRequest(RequestOptions requestOptions, {int? statusCode}) {
    final now = DateTime.now();
    final lastLogAt = _lastBlockLogAt;
    if (lastLogAt != null && now.difference(lastLogAt) < _blockLogInterval) {
      return;
    }

    _lastBlockLogAt = now;
    final statusText = statusCode == null ? '' : '，status=$statusCode';
    logger.w('豆瓣访问受限，已静默降级: ${requestOptions.uri}$statusText');
  }
}
