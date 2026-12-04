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
  /// 豆瓣列表默认排序；该排序对部分 tag 会软降级为空结果
  static const String _recommendSort = 'recommend';

  /// 空结果回落使用的排序
  static const String _rankSort = 'rank';

  /// 带共享缓存的豆瓣请求
  ///
  /// [path] 豆瓣 API 路径，如 `/j/search_subjects`
  /// [fullUrl] 豆瓣完整 URL，用于降级直连
  /// [params] 请求参数
  ///
  /// 流程：
  /// 1. 查 Supabase 共享缓存 → 命中非空结果则返回（命中空结果视为未命中，便于自愈）
  /// 2. 未命中 → 请求豆瓣
  /// 3. 请求成功且非空 → 异步写入缓存（sort=recommend 空结果会先按 rank 回落一次）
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
        final cachedData = cacheResult['data'];
        if (_isEmptySubjects(cachedData)) {
          // 历史残留的空缓存视为未命中：继续请求豆瓣并回落，拿到数据后用原始参数覆盖
          logger.w('🩹 豆瓣缓存命中空结果，按未命中处理: $path');
        } else {
          logger.d('🔄 豆瓣缓存命中: $path');
          return cachedData;
        }
      }
    } catch (e) {
      logger.w('⚠️ 查询豆瓣缓存失败: $e');
    }

    // 2. 缓存未命中，请求豆瓣
    try {
      dynamic result = await _fetchDouban(path, fullUrl, params);

      // 豆瓣 sort=recommend 对部分 tag 会软降级：HTTP 200 但 subjects 为空。
      // 只回落一次：其它参数不变，仅把 sort 换成 rank 再请求，绝不循环。
      // 仅首屏回落：分页偏移 > 0 时的空结果是「列表已到底」，回落会把榜单前几名
      // 混进后续页造成重复，因此直接按空结果返回。
      // 没有 sort 参数的请求（筛选页等）不做回落，也不凭空补参数。
      if (_isEmptySubjects(result) &&
          stringParams['sort'] == _recommendSort &&
          _isFirstPage(params)) {
        try {
          logger.d('↩️ 豆瓣空结果，按 sort=rank 回落一次: $path');
          final fallback = await _fetchDouban(path, fullUrl, {
            ...params,
            'sort': _rankSort,
          });
          if (fallback != null) {
            result = fallback;
          }
        } catch (e) {
          logger.w('⚠️ 豆瓣 sort=rank 回落失败: $e');
        }
      }

      if (result != null) {
        logger.d('🌐 豆瓣直连成功: $path');

        // 3. 异步写入共享缓存（不阻塞返回）；空结果不写，避免全天空缓存污染
        if (!_isEmptySubjects(result)) {
          // 沿用原始参数的缓存 key：其他客户端用同一参数请求时可直接命中回落后的数据
          _writeCache(path, stringParams, result);
        }

        return result;
      }
    } catch (e) {
      logger.w('⚠️ 豆瓣请求失败: $e');
    }

    return null;
  }

  /// 按接口类型发起豆瓣请求（失败时抛异常，由调用方统一处理）
  static Future<dynamic> _fetchDouban(
    String path,
    String fullUrl,
    Map<String, dynamic> params,
  ) async {
    if (path == '/j/subject_suggest') {
      // subject_suggest 返回 List
      return app.http.get(fullUrl, params: params);
    }
    // search_subjects / new_search_subjects 返回 Map
    return app.http.get<Map>(fullUrl, params: params);
  }

  /// 是否首屏请求：分页偏移参数（`page_start`、`start`）缺省或为 0 时视为首屏。
  ///
  /// 当前调用点：home_controller / home_category / home_more 用 `page_start`，
  /// home_sift 用 `start`；没有其它等价的偏移参数。
  static bool _isFirstPage(Map<String, dynamic> params) {
    for (final key in const ['page_start', 'start']) {
      final value = params[key];
      if (value == null) continue;
      final offset = value is num ? value : int.tryParse(value.toString());
      if (offset != null && offset > 0) return false;
    }
    return true;
  }

  /// 列表类响应是否为空结果（只有 Map 形式的列表接口才可能落入软降级）
  static bool _isEmptySubjects(dynamic result) {
    if (result is! Map) return false;
    final subjects = result['subjects'];
    if (subjects is List && subjects.isEmpty) return true;
    final data = result['data'];
    return data is List && data.isEmpty;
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
