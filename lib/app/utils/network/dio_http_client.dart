import 'package:http/http.dart' as http;
import 'package:dio/dio.dart';

import 'http_manager.dart';

/// 自定义一个 httpClient，内部使用 dio 发请求
class DioHttpClient extends http.BaseClient {
  final Dio _dio;

  DioHttpClient(this._dio);

  /// 创建专门用于 Supabase 的 HTTP 客户端（不记录日志）
  factory DioHttpClient.forSupabase() {
    final dio = Dio(
      BaseOptions(
        headers: {
          'User-Agent':
              'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36',
        },
      ),
    );

    // 不添加日志拦截器，避免记录二进制数据
    return DioHttpClient(dio);
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final reqBody = await request.finalize().toBytes();
    final headers = Map<String, String>.from(request.headers);

    try {
      final response = await _dio.request(
        request.url.toString(),
        data: reqBody.isNotEmpty ? reqBody : null,
        options: Options(
          method: request.method,
          headers: headers,
          responseType: ResponseType.bytes, // 因为 http 要求返回字节流
          followRedirects: false,
          validateStatus: (_) => true, // 避免 Dio 自动抛异常
        ),
      );

      final stream = http.ByteStream.fromBytes(response.data);
      return http.StreamedResponse(
        stream,
        response.statusCode ?? 200,
        contentLength: response.data.length,
        request: request,
        headers: response.headers.map.map((k, v) => MapEntry(k, v.join(','))),
        reasonPhrase: response.statusMessage,
      );
    } catch (e) {
      throw http.ClientException('Dio error: $e', request.url);
    }
  }
}
