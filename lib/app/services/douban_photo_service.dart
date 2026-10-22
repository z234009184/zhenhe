import 'dart:async';

import 'package:zhenhe/app/data/douban_movie_detail_entity.dart';
import 'package:zhenhe/app/services/douban_content_cache.dart';
import 'package:zhenhe/app/services/douban_background_parser.dart';
import 'package:zhenhe/app/services/douban_load_models.dart';
import 'package:zhenhe/app/services/douban_page_client.dart';
import 'package:get_storage/get_storage.dart';
import 'package:logger/logger.dart';

class DoubanPhotoService {
  final Logger _logger = Logger();
  final DoubanContentCache _cache = DoubanContentCache();
  final GetStorage _legacyStorage = GetStorage(
    DoubanContentCache.legacyPhotoBoxName,
  );

  static const String _photoCachePrefix = 'movie_photos_v3_';
  static const String _castCachePrefix = 'movie_cast_v3_';
  static const String _legacyPhotoPrefix = 'photos_v2_';
  static const String _legacyCastPrefix = 'actors_v2_';
  static const Duration _freshFor = Duration(days: 7);
  static const Duration _staleFor = Duration(days: 30);

  Future<DoubanLoadResult<List<String>>> fetchPhotos(
    String doubanId, {
    bool forceRefresh = false,
  }) async {
    final cached = _readPhotoCache(doubanId);
    if (!forceRefresh && cached != null && !cached.isStale) {
      return DoubanLoadResult.success(
        cached.data,
        fromCache: true,
        updatedAt: cached.updatedAt,
      );
    }

    final url = 'https://movie.douban.com/subject/$doubanId/all_photos';
    final pageResult = await DoubanPageClient.instance.fetchParsed(
      key: 'photos:$doubanId',
      url: url,
      urlMustContain: '/subject/$doubanId/all_photos',
      selectors: const ['.pic-col5', '.poster-col3', '.related-pic-bd'],
      parser: DoubanBackgroundParser.photos,
      parseFailureMessage: '豆瓣剧照解析失败',
      interactive: forceRefresh,
    );
    final photos = pageResult.data;
    if (photos != null) {
      if (photos.isNotEmpty) {
        await _cache.write('$_photoCachePrefix$doubanId', photos);
      }
      _logger.i('成功解析 ${photos.length} 张豆瓣剧照');
      return DoubanLoadResult.success(photos, updatedAt: DateTime.now());
    }
    return _fallbackOrFailure(
      cached,
      pageResult.failure ??
          const DoubanFailure(DoubanFailureType.network, '豆瓣剧照加载失败'),
    );
  }

  Future<DoubanLoadResult<List<DoubanCelebritySimple>>> fetchCast(
    String doubanId, {
    bool forceRefresh = false,
  }) async {
    final cached = _readCastCache(doubanId);
    if (!forceRefresh && cached != null && !cached.isStale) {
      return DoubanLoadResult.success(
        cached.data,
        fromCache: true,
        updatedAt: cached.updatedAt,
      );
    }

    final url = 'https://movie.douban.com/subject/$doubanId/celebrities';
    final pageResult = await DoubanPageClient.instance.fetchParsed(
      key: 'cast:$doubanId',
      url: url,
      urlMustContain: '/subject/$doubanId/celebrities',
      selectors: const ['.list-wrapper', '#celebrities', '.celebrity'],
      parser: DoubanBackgroundParser.cast,
      parseFailureMessage: '豆瓣演职员解析失败',
      interactive: forceRefresh,
    );
    final cast = pageResult.data;
    if (cast != null) {
      if (cast.isNotEmpty) {
        await _cache.write(
          '$_castCachePrefix$doubanId',
          cast.map((person) => person.toJson()).toList(),
        );
      }
      _logger.i('成功解析 ${cast.length} 位豆瓣演员');
      return DoubanLoadResult.success(cast, updatedAt: DateTime.now());
    }
    return _fallbackOrFailure(
      cached,
      pageResult.failure ??
          const DoubanFailure(DoubanFailureType.network, '豆瓣演职员加载失败'),
    );
  }

  DoubanCacheHit<List<String>>? _readPhotoCache(String doubanId) {
    final key = '$_photoCachePrefix$doubanId';
    final current = _cache.read<List<String>>(
      key: key,
      freshFor: _freshFor,
      staleFor: _staleFor,
      decode: (data) => List<String>.from(data as List),
    );
    if (current != null) return current;

    final legacy = _cache.readLegacy<List<String>>(
      storage: _legacyStorage,
      key: '$_legacyPhotoPrefix$doubanId',
      freshFor: _freshFor,
      staleFor: _staleFor,
      decode: (data) => List<String>.from(data as List),
    );
    if (legacy != null) {
      unawaited(_cache.write(key, legacy.data));
    }
    return legacy;
  }

  DoubanCacheHit<List<DoubanCelebritySimple>>? _readCastCache(String doubanId) {
    final key = '$_castCachePrefix$doubanId';
    final current = _cache.read<List<DoubanCelebritySimple>>(
      key: key,
      freshFor: _freshFor,
      staleFor: _staleFor,
      decode: _decodeCast,
    );
    if (current != null) return current;

    final legacy = _cache.readLegacy<List<DoubanCelebritySimple>>(
      storage: _legacyStorage,
      key: '$_legacyCastPrefix$doubanId',
      freshFor: _freshFor,
      staleFor: _staleFor,
      decode: _decodeCast,
    );
    if (legacy != null) {
      unawaited(
        _cache.write(
          key,
          legacy.data.map((person) => person.toJson()).toList(),
        ),
      );
    }
    return legacy;
  }

  List<DoubanCelebritySimple> _decodeCast(dynamic data) {
    return (data as List)
        .whereType<Map>()
        .map(
          (item) =>
              DoubanCelebritySimple.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  DoubanLoadResult<List<T>> _fallbackOrFailure<T>(
    DoubanCacheHit<List<T>>? cached,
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
}
