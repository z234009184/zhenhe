import 'package:zhenhe/app_session.dart';

/// 豆瓣接口共享缓存服务
///
/// 使用 Supabase PostgreSQL 表作为所有用户的共享缓存。
/// 流程：查缓存 → 未命中则请求豆瓣 → 写入缓存。
/// 同一参数的请求每天只需请求一次豆瓣，之后所有用户都走缓存。
///
/// 仅缓存以下 JSON API 接口：
/// - /j/search_subjects（首页推荐、分类列表）
/// - /j/new_search_subjects（筛选页面）
/// - /j/subject_suggest（搜索建议）
class DoubanProxyService {
  /// 带共享缓存的豆瓣请求
  ///
  /// [path] 豆瓣 API 路径，如 `/j/search_subjects`
  /// [fullUrl] 豆瓣完整 URL，用于降级直连
  /// [params] 请求参数
  ///
  /// 流程：
  /// 1. 查 Supabase 共享缓存 → 命中则返回
  /// 2. 未命中 → 请求豆瓣
  /// 3. 请求成功 → 异步写入缓存
  /// 4. 请求失败 → 返回 null
  static Future<dynamic> request(
    String path,
    String fullUrl,
    Map<String, dynamic> params,
  ) async {
    // 将参数值转为字符串（缓存 key 需要统一类型）
    final stringParams = <String, String>{};
    params.forEach((key, value) {
      if (value != null) {
        stringParams[key] = value.toString();
      }
    });

    // 1. 查共享缓存
    try {
      final cacheResult = await app.supabase.client.rpc(
        'douban_cache_get',
        params: {'p_path': path, 'p_params': stringParams},
      );

      if (cacheResult != null &&
          cacheResult is Map &&
          cacheResult['success'] == true &&
          cacheResult['cached'] == true) {
        logger.d('🔄 豆瓣缓存命中: $path');
        return cacheResult['data'];
      }
    } catch (e) {
      logger.w('⚠️ 查询豆瓣缓存失败: $e');
    }

    // 2. 缓存未命中，请求豆瓣
    try {
      dynamic result;
      if (path == '/j/subject_suggest') {
        // subject_suggest 返回 List
        result = await app.http.get(fullUrl, params: params);
      } else {
        // search_subjects / new_search_subjects 返回 Map
        result = await app.http.get<Map>(fullUrl, params: params);
      }

      if (result != null) {
        logger.d('🌐 豆瓣直连成功: $path');

        // 3. 异步写入共享缓存（不阻塞返回）
        _writeCache(path, stringParams, result);

        return result;
      }
    } catch (e) {
      logger.w('⚠️ 豆瓣请求失败: $e');
    }

    return null;
  }

  /// 异步写入缓存（不阻塞主流程）
  static void _writeCache(
    String path,
    Map<String, String> params,
    dynamic data,
  ) {
    Future(() async {
      try {
        await app.supabase.client.rpc(
          'douban_cache_set',
          params: {'p_path': path, 'p_params': params, 'p_data': data},
        );
        logger.d('✅ 豆瓣缓存写入成功: $path');
      } catch (e) {
        logger.w('⚠️ 豆瓣缓存写入失败: $e');
      }
    });
  }
}
