// ignore_for_file: overridden_fields, avoid_renaming_method_parameters

import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../../app_session.dart';
import '../http_exceptions.dart';

/// 错误处理拦截器
class ErrorInterceptor extends Interceptor {
  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler errCb) async {
    // error统一处理
    FTException appException = FTException.create(err);
    String reqPath = err.requestOptions.path;
    String fullUrl = err.requestOptions.baseUrl + err.requestOptions.path;

    // 判断是否为搜索请求
    bool isSearchRequest = _isSearchRequest(
      fullUrl,
      err.requestOptions.queryParameters,
    );
    final bool isLiveMediaRequest = _isLiveMediaRequest(fullUrl);

    final message = '$fullUrl: ${appException.toString()}';
    if (isLiveMediaRequest) {
      logger.w(message);
    } else {
      logger.e(message);
    }

    // 跳过搜索请求和特定路径的toast提示
    if (!reqPath.contains('update') &&
        !reqPath.contains('config') &&
        !isSearchRequest &&
        !isLiveMediaRequest) {
      if (kDebugMode) {
        ToastUtil.show(appException.toString());
      }
    }
    return super.onError(err, errCb);
  }

  /// 判断是否为搜索请求
  bool _isSearchRequest(String fullUrl, Map<String, dynamic>? queryParams) {
    // 检查URL是否包含搜索相关的关键词
    if (fullUrl.contains('api.php/provide/vod') ||
        fullUrl.contains('search') ||
        fullUrl.contains('suggest')) {
      return true;
    }

    // 检查查询参数是否包含搜索关键词
    if (queryParams != null) {
      String queryString = queryParams.toString().toLowerCase();
      if (queryString.contains('wd') ||
          queryString.contains('keyword') ||
          queryString.contains('search') ||
          queryString.contains('q=')) {
        return true;
      }
    }

    return false;
  }

  /// 判断是否为直播订阅或媒体流请求。
  ///
  /// 这些地址多来自第三方 m3u/m3u8 源，失败通常只影响当前频道，
  /// 不应该作为全局网络错误弹 toast。
  bool _isLiveMediaRequest(String fullUrl) {
    final url = fullUrl.toLowerCase();
    return url.contains('.m3u') ||
        url.contains('.m3u8') ||
        url.contains('iptv') ||
        url.contains('miguvideo') ||
        url.contains('migu_video') ||
        url.contains('kankanlive');
  }
}
