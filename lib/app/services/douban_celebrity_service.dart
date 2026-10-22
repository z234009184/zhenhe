import 'dart:async';

import 'package:zhenhe/app/data/douban_movie_detail_entity.dart';
import 'package:zhenhe/app/services/douban_content_cache.dart';
import 'package:zhenhe/app/services/douban_background_parser.dart';
import 'package:zhenhe/app/services/douban_load_models.dart';
import 'package:zhenhe/app/services/douban_page_client.dart';
import 'package:get_storage/get_storage.dart';
import 'package:logger/logger.dart';

class DoubanCelebrityService {
  static final DoubanCelebrityService _instance =
      DoubanCelebrityService._internal();
  factory DoubanCelebrityService() => _instance;
  DoubanCelebrityService._internal();

  final Logger _logger = Logger();
  final DoubanContentCache _cache = DoubanContentCache();
  final GetStorage _legacyStorage = GetStorage();

  static const String _cacheKeyPrefix = 'celebrity_detail_v3_';
  static const String _legacyCacheKeyPrefix = 'douban_celebrity_v2_';
  static const Duration _freshFor = Duration(days: 7);
  static const Duration _staleFor = Duration(days: 30);

  Future<DoubanLoadResult<DoubanCelebrityDetailEntity>> fetchCelebrityDetail(
    String celebrityId, {
    bool forceRefresh = false,
  }) async {
    if (celebrityId.isEmpty || celebrityId == '0') {
      return DoubanLoadResult.failure(
        const DoubanFailure(DoubanFailureType.parse, '影人ID无效'),
      );
    }

    final cached = _readCache(celebrityId);
    if (!forceRefresh && cached != null && !cached.isStale) {
      return DoubanLoadResult.success(
        cached.data,
        fromCache: true,
        updatedAt: cached.updatedAt,
      );
    }

    final url = 'https://www.douban.com/personage/$celebrityId/';
    final pageResult = await DoubanPageClient.instance.fetchParsed(
      key: 'celebrity:$celebrityId',
      url: url,
      urlMustContain: celebrityId,
      selectors: const [
        'h1.subject-name',
        'ul.subject-property',
        '.avatar-container',
        '#content h1',
      ],
      parser: (html) => DoubanBackgroundParser.celebrity(html, celebrityId),
      parseFailureMessage: '豆瓣影人页面结构发生变化',
      interactive: forceRefresh,
      timeout: const Duration(seconds: 26),
    );
    final detail = pageResult.data;
    if (detail != null) {
      await _cache.write('$_cacheKeyPrefix$celebrityId', detail.toJson());
      _logger.i('成功获取豆瓣影人信息: ${detail.name}');
      return DoubanLoadResult.success(detail, updatedAt: DateTime.now());
    }

    return _fallbackOrFailure(
      cached,
      pageResult.failure ??
          const DoubanFailure(DoubanFailureType.network, '豆瓣影人信息加载失败'),
    );
  }

  DoubanCacheHit<DoubanCelebrityDetailEntity>? _readCache(String celebrityId) {
    final key = '$_cacheKeyPrefix$celebrityId';
    final current = _cache.read<DoubanCelebrityDetailEntity>(
      key: key,
      freshFor: _freshFor,
      staleFor: _staleFor,
      decode: (data) => DoubanCelebrityDetailEntity.fromJson(
        Map<String, dynamic>.from(data as Map),
      ),
    );
    if (current != null) return current;

    final legacy = _cache.readLegacy<DoubanCelebrityDetailEntity>(
      storage: _legacyStorage,
      key: '$_legacyCacheKeyPrefix$celebrityId',
      freshFor: _freshFor,
      staleFor: _staleFor,
      decode: (data) => DoubanCelebrityDetailEntity.fromJson(
        Map<String, dynamic>.from(data as Map),
      ),
    );
    if (legacy != null) {
      unawaited(_cache.write(key, legacy.data.toJson()));
    }
    return legacy;
  }

  DoubanLoadResult<DoubanCelebrityDetailEntity> _fallbackOrFailure(
    DoubanCacheHit<DoubanCelebrityDetailEntity>? cached,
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

  Future<void> clearCache(String celebrityId) async {
    await Future.wait([
      _cache.remove('$_cacheKeyPrefix$celebrityId'),
      _legacyStorage.remove('$_legacyCacheKeyPrefix$celebrityId'),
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
    _logger.i('清除所有豆瓣影人缓存');
  }
}
