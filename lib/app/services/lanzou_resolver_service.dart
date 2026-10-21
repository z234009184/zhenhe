import 'package:dio/dio.dart';
import 'package:logger/logger.dart';

class LanzouResolverService {
  static const _apiBase = 'https://lanzou.opengl.top/index.php';
  final Dio _dio;
  final Logger _logger = Logger();

  LanzouResolverService(this._dio);

  Future<String?> resolve(String lanzouUrl) async {
    try {
      final response = await _dio.get(
        _apiBase,
        queryParameters: {'url': lanzouUrl},
        options: Options(
          receiveTimeout: const Duration(seconds: 30),
          sendTimeout: const Duration(seconds: 30),
        ),
      );

      final data = response.data;
      if (data is Map && data['downUrl'] is String) {
        return data['downUrl'] as String?;
      }
      return null;
    } catch (e) {
      _logger.e('蓝奏云解析失败: $e');
      return null;
    }
  }

  static bool isLanzouLink(String url) {
    return RegExp(r'lanzou', caseSensitive: false).hasMatch(url);
  }
}
