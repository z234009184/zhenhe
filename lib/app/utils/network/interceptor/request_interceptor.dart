
import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:dio/dio.dart';

import '../../../../app_session.dart';

/// 请求拦截器
class RequestInterceptor extends Interceptor {
  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    // 为所有豆瓣接口添加 referer 头部
    if (options.uri.host.contains('douban.com')) {
      options.headers['referer'] = 'https://movie.douban.com/';
      logger.i('为豆瓣请求添加 referer: ${options.uri}');
    }
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    if (response.realUri.host == 'cujfgm0g91hkparuaegg.baseapi.memfiredb.com' &&
        response.statusCode == 401) {
      ToastUtil.show('登录过期，请重新登录');
      app.signOut();
    }
    super.onResponse(response, handler);
  }
}
