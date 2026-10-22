import 'dart:async';

import 'package:zhenhe/app/data/douban_movie_detail_entity.dart';
import 'package:zhenhe/app/services/douban_content_cache.dart';
import 'package:zhenhe/app/services/douban_background_parser.dart';
import 'package:zhenhe/app/services/douban_load_models.dart';
import 'package:zhenhe/app/services/douban_page_client.dart';
import 'package:get_storage/get_storage.dart';
import 'package:logger/logger.dart';

class DoubanMovieService {
  static final DoubanMovieService _instance = DoubanMovieService._internal();
  factory DoubanMovieService() => _instance;
  DoubanMovieService._internal();

  final Logger _logger = Logger();
  final DoubanContentCache _cache = DoubanContentCache();
  final GetStorage _legacyStorage = GetStorage();

  static const String _cacheKeyPrefix = 'movie_detail_v3_';
  static const String _legacyCacheKeyPrefix = 'douban_movie_v2_';
  static const Duration _freshFor = Duration(days: 7);
  static const Duration _staleFor = Duration(days: 30);
  static const List<String> _readySelectors = [
    'h1 span[property="v:itemreviewed"]',
    '#info',
    'span[property="v:summary"]',
  ];

  Future<DoubanLoadResult<DoubanMovieDetailEntity>> fetchMovieDetail(
    String doubanId, {
    bool forceRefresh = false,
  }) async {
    if (doubanId.isEmpty || doubanId == '0') {
      return DoubanLoadResult.failure(
        const DoubanFailure(DoubanFailureType.parse, '豆瓣ID无效'),
      );
    }

    final cached = _readCache(doubanId);
    if (!forceRefresh && cached != null && !cached.isStale) {
      _logger.i('使用缓存的豆瓣影视数据: $doubanId');
      return DoubanLoadResult.success(
        cached.data,
        fromCache: true,
        updatedAt: cached.updatedAt,
      );
    }

    final url = 'https://movie.douban.com/subject/$doubanId/';
    final pageResult = await DoubanPageClient.instance.fetchParsed(
      key: 'movie:$doubanId',
      url: url,
      urlMustContain: '/subject/$doubanId',
      selectors: _readySelectors,
      parser: (html) => DoubanBackgroundParser.movie(html, doubanId),
      parseFailureMessage: '豆瓣影视详情解析失败',
      interactive: forceRefresh,
    );
    final detail = pageResult.data;
    if (detail != null) {
      await _cache.write('$_cacheKeyPrefix$doubanId', detail.toJson());
      _logger.i('成功提取豆瓣影视数据: ${detail.title}');
      return DoubanLoadResult.success(detail, updatedAt: DateTime.now());
    }

    return _fallbackOrFailure(
      cached,
      pageResult.failure ??
          const DoubanFailure(DoubanFailureType.network, '豆瓣影视详情加载失败'),
    );
  }

  void saveMovieDetail(String doubanId, DoubanMovieDetailEntity entity) {
    if (doubanId.isEmpty || doubanId == '0') return;
    unawaited(_cache.write('$_cacheKeyPrefix$doubanId', entity.toJson()));
  }

  DoubanCacheHit<DoubanMovieDetailEntity>? _readCache(String doubanId) {
    final key = '$_cacheKeyPrefix$doubanId';
    final current = _cache.read<DoubanMovieDetailEntity>(
      key: key,
      freshFor: _freshFor,
      staleFor: _staleFor,
      decode: (data) => DoubanMovieDetailEntity.fromJson(
        Map<String, dynamic>.from(data as Map),
      ),
    );
    if (current != null) return current;

    final legacy = _cache.readLegacy<DoubanMovieDetailEntity>(
      storage: _legacyStorage,
      key: '$_legacyCacheKeyPrefix$doubanId',
      freshFor: _freshFor,
      staleFor: _staleFor,
      decode: (data) => DoubanMovieDetailEntity.fromJson(
        Map<String, dynamic>.from(data as Map),
      ),
    );
    if (legacy != null) {
      unawaited(_cache.write(key, legacy.data.toJson()));
    }
    return legacy;
  }

  DoubanLoadResult<DoubanMovieDetailEntity> _fallbackOrFailure(
    DoubanCacheHit<DoubanMovieDetailEntity>? cached,
    DoubanFailure failure,
  ) {
    if (cached != null) {
      return DoubanLoadResult.success(
        cached.data,
        fromCache: true,
        isStale: true,
        updatedAt: cached.updatedAt,
        warning: failure,
      );
    }
    return DoubanLoadResult.failure(failure);
  }

  Future<void> clearCache(String doubanId) async {
    await Future.wait([
      _cache.remove('$_cacheKeyPrefix$doubanId'),
      _legacyStorage.remove('$_legacyCacheKeyPrefix$doubanId'),
    ]);
  }

  void clearAllCache() {
    for (final key in _cache.keys.toList()) {
      if (key.toString().startsWith(_cacheKeyPrefix)) {
        unawaited(_cache.remove(key.toString()));
      }
    }
    for (final key in _legacyStorage.getKeys().toList()) {
      if (key.toString().startsWith(_legacyCacheKeyPrefix)) {
        unawaited(_legacyStorage.remove(key.toString()));
      }
    }
    _logger.i('清除所有豆瓣影视详情缓存');
  }
}
