import 'dart:async';
import 'dart:convert';

import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/data/favorite_record.dart';
import 'package:zhenhe/app/data/video_source_entity.dart';
import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:zhenhe/app_session.dart';
import 'package:dio/dio.dart';
import 'package:dio_cache_interceptor/dio_cache_interceptor.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FavoriteService extends GetxController {
  static const Duration _favoriteSearchTimeout = Duration(seconds: 8);

  static String buildFavoriteKey(MovieDetailEntity entity) {
    final doubanId = buildFavoriteDoubanId(entity);
    if (doubanId != null) {
      return 'douban_$doubanId';
    }

    final cleanName = _cleanMovieName(entity.vodName ?? entity.vodSub ?? '');
    if (cleanName.isEmpty) {
      final vodId = entity.vodId;
      if (vodId != null) {
        return 'vod_$vodId';
      }
      return 'fallback_${_stableHash(_buildFallbackFingerprint(entity))}';
    }

    final year = (entity.vodYear ?? '').trim();
    if (year.isNotEmpty) {
      return 'name_${cleanName}_$year';
    }

    return 'name_$cleanName';
  }

  static int buildFavoriteStorageVodId(MovieDetailEntity entity) {
    final vodId = entity.vodId;
    if (vodId != null) {
      return vodId;
    }

    return 1000000000 +
        (_stableHash(_buildFallbackFingerprint(entity)) % 1000000000);
  }

  static int? buildFavoriteDoubanId(MovieDetailEntity entity) {
    final doubanId = entity.vodDoubanId;
    if (doubanId == null || doubanId <= 0) {
      return null;
    }
    return doubanId;
  }

  static List<VideoSourceEntity> filterSearchableSources({
    required List<VideoSourceEntity> allSources,
    required Map<String, bool> sourceEnabledMap,
    required bool sensitiveOn,
    required bool isVipUser,
  }) {
    return allSources.where((source) {
      if (source.flag < 0) return false;
      if (!(sourceEnabledMap[source.url] ?? true)) return false;
      return true;
    }).toList();
  }

  static Map<String, dynamic> normalizeFavoriteRecord(
    Map<String, dynamic> record,
  ) {
    final normalized = Map<String, dynamic>.from(record);

    if (normalized['vod_douban_id'] == null &&
        normalized['douban_id'] != null) {
      normalized['vod_douban_id'] = normalized['douban_id'];
    }

    final currentSourceName = normalized['sourceName']?.toString() ?? '';
    if (currentSourceName.isEmpty &&
        normalized['preferred_source_name'] != null) {
      normalized['sourceName'] = normalized['preferred_source_name'];
    }
    if ((normalized['sourceName']?.toString() ?? '').isEmpty &&
        normalized['source_name'] != null) {
      normalized['sourceName'] = normalized['source_name'];
    }
    if ((normalized['sourceUrl']?.toString() ?? '').isEmpty &&
        normalized['source_url'] != null) {
      normalized['sourceUrl'] = normalized['source_url'];
    }
    if ((normalized['jxUrl']?.toString() ?? '').isEmpty &&
        normalized['jx_url'] != null) {
      normalized['jxUrl'] = normalized['jx_url'];
    }
    if ((normalized['danmakuApiUrl']?.toString() ?? '').isEmpty &&
        normalized['danmaku_api_url'] != null) {
      normalized['danmakuApiUrl'] = normalized['danmaku_api_url'];
    }

    final sources = normalized['sources'];
    if (sources is List && sources.isNotEmpty && sources.first is Map) {
      final sourceMaps = sources
          .whereType<Map>()
          .map((source) => Map<String, dynamic>.from(source))
          .toList();
      final preferredSourceName =
          normalized['sourceName']?.toString() ??
          normalized['preferred_source_name']?.toString() ??
          '';
      final preferredSourceUrl = normalized['sourceUrl']?.toString() ?? '';
      final preferredVodId = normalized['vod_id']?.toString() ?? '';
      final preferredSource = sourceMaps.firstWhereOrNull((source) {
        final sourceName =
            source['sourceName']?.toString() ??
            source['source_name']?.toString() ??
            '';
        final sourceUrl =
            source['sourceUrl']?.toString() ??
            source['source_url']?.toString() ??
            '';
        final vodId =
            source['vodId']?.toString() ?? source['vod_id']?.toString() ?? '';
        if (preferredSourceUrl.isNotEmpty && preferredVodId.isNotEmpty) {
          return sourceUrl == preferredSourceUrl && vodId == preferredVodId;
        }
        if (preferredSourceUrl.isNotEmpty) {
          return sourceUrl == preferredSourceUrl;
        }
        return preferredSourceName.isNotEmpty &&
            sourceName == preferredSourceName;
      });
      final firstSource = preferredSource ?? sourceMaps.first;
      if ((normalized['sourceName']?.toString() ?? '').isEmpty) {
        normalized['sourceName'] =
            firstSource['sourceName'] ?? firstSource['source_name'];
      }
      if ((normalized['sourceUrl']?.toString() ?? '').isEmpty) {
        normalized['sourceUrl'] =
            firstSource['sourceUrl'] ?? firstSource['source_url'];
      }
      if ((normalized['jxUrl']?.toString() ?? '').isEmpty) {
        normalized['jxUrl'] = firstSource['jxUrl'] ?? firstSource['jx_url'];
      }
      if ((normalized['danmakuApiUrl']?.toString() ?? '').isEmpty) {
        normalized['danmakuApiUrl'] =
            firstSource['danmakuApiUrl'] ?? firstSource['danmaku_api_url'];
      }
      if ((normalized['vod_reurl']?.toString() ?? '').isEmpty) {
        normalized['vod_reurl'] =
            firstSource['vodReurl'] ?? firstSource['vod_reurl'];
      }
      if ((normalized['vod_play_from']?.toString() ?? '').isEmpty) {
        normalized['vod_play_from'] =
            firstSource['vodPlayFrom'] ?? firstSource['vod_play_from'];
      }
      if ((normalized['vod_play_note']?.toString() ?? '').isEmpty) {
        normalized['vod_play_note'] =
            firstSource['vodPlayNote'] ?? firstSource['vod_play_note'];
      }
      if ((normalized['vod_play_url']?.toString() ?? '').isEmpty) {
        normalized['vod_play_url'] =
            firstSource['vodPlayUrl'] ?? firstSource['vod_play_url'];
      }
    }

    return normalized;
  }

  Future<List<FavoriteRecord>> getFavoriteList() async {
    try {
      String uid = app.supabase.client.auth.currentUser!.id;
      List<Map<String, dynamic>> mapList = await app.supabase.client
          .from('favorite')
          .select()
          .eq('uuid', uid);
      final favoriteList = mapList
          .map((e) => FavoriteRecord.fromMap(normalizeFavoriteRecord(e)))
          .toList();
      return favoriteList;
    } on PostgrestException catch (e) {
      logger.e(e.message);
      return [];
    } catch (e) {
      logger.e(e.toString());
      return [];
    }
  }

  /// 收藏影片(支持多源)
  ///
  /// 收藏时会自动搜索该影片的所有可用源,并保存到数据库
  Future<void> saveFavorite(MovieDetailEntity entity) async {
    final user = app.supabase.client.auth.currentUser;
    if (user == null) {
      ToastUtil.show('请先登录');
      return;
    }
    final uid = user.id;

    logger.i('🌟 开始收藏: ${entity.vodName}, 当前源: ${entity.sourceName}');
    final initialSources = _mergeSourcePayloads([_buildSourcePayload(entity)]);
    final vod = _buildFavoritePayload(
      uid: uid,
      entity: entity,
      sources: initialSources,
    );

    try {
      await _saveOrUpdateFavorite(uid: uid, entity: entity, payload: vod);
      ToastUtil.show('已收藏');
      logger.i('✅ 收藏成功: 先保存当前源，待后台补全多源');
    } on PostgrestException catch (e) {
      logger.e('❌ 收藏失败: ${e.message}');
      ToastUtil.show('收藏失败');
      return;
    } catch (e) {
      logger.e('❌ 收藏异常: $e');
      ToastUtil.show('收藏失败');
      return;
    }

    unawaited(
      _refreshFavoriteSources(
        uid: uid,
        entity: entity,
        initialSources: initialSources,
      ),
    );
  }

  Future<void> clearFavorites() async {
    final user = app.supabase.client.auth.currentUser;
    if (user == null) {
      throw StateError('请先登录');
    }

    await app.supabase.client.from('favorite').delete().eq('uuid', user.id);
  }

  /// 搜索影片的所有可用源
  Future<List<Map<String, dynamic>>> _searchAllSources(
    MovieDetailEntity entity,
  ) async {
    try {
      final enabledSources = _getSearchableSources();

      logger.i('🔍 在 ${enabledSources.length} 个源中搜索...');

      final searchTasks = enabledSources.map((source) async {
        try {
          final params = {'ac': 'detail', 'wd': entity.vodName};
          final res = await app.http
              .get<dynamic>(
                source.url,
                params: params,
                options: _buildNoCacheOptions(),
              )
              .timeout(_favoriteSearchTimeout);
          final resMap = _parseResponse(res);
          final dynamic nestedData = resMap['data'];
          final List<dynamic> resList = resMap['list'] is List
              ? resMap['list'] as List<dynamic>
              : nestedData is Map && nestedData['list'] is List
              ? nestedData['list'] as List<dynamic>
              : <dynamic>[];

          for (var item in resList) {
            if (item is! Map) continue;

            final movie =
                MovieDetailEntity.fromJson(Map<String, dynamic>.from(item))
                  ..sourceName = source.name
                  ..sourceUrl = source.url
                  ..flag = source.flag
                  ..jxUrl = source.jx_url
                  ..danmakuApiUrl = source.danmakuApiUrl
                  ..vodReurl = source.json_parse ?? '';

            if (buildFavoriteKey(movie) == buildFavoriteKey(entity)) {
              return _buildSourcePayload(movie);
            }
          }
        } catch (e) {
          logger.w('源 [${source.name}] 搜索失败: $e');
        }

        return null;
      });

      final matchedSources = await Future.wait(searchTasks);
      return _mergeSourcePayloads(
        matchedSources.whereType<Map<String, dynamic>>().toList(),
      );
    } catch (e) {
      logger.e('搜索所有源失败: $e');
    }

    return [];
  }

  /// 取消收藏 (支持多源)
  Future<void> deleteFavorite(MovieDetailEntity entity) async {
    final user = app.supabase.client.auth.currentUser;
    if (user == null) {
      ToastUtil.show('请先登录');
      return;
    }
    final uid = user.id;
    try {
      final existingRecords = await _findExistingFavoriteRecords(
        uid: uid,
        entity: entity,
      );
      if (existingRecords.isEmpty) {
        logger.w('未找到要删除的收藏记录: ${entity.vodName}');
        return;
      }

      for (final existing in existingRecords) {
        await _deleteFavoriteRecord(uid: uid, existingRecord: existing);
      }
      ToastUtil.show('已取消收藏');
      logger.i('✅ 删除收藏成功');
    } on PostgrestException catch (e) {
      logger.e('❌ 删除失败: ${e.message}');
    } catch (e) {
      logger.e('❌ 删除异常: $e');
    }
  }

  /// 检查是否已收藏 (支持多源)
  Future<bool> isFavorited(MovieDetailEntity entity) async {
    final user = app.supabase.client.auth.currentUser;
    if (user == null) {
      return false;
    }
    final uid = user.id;
    try {
      final existing = await _findExistingFavoriteRecord(
        uid: uid,
        entity: entity,
      );
      return existing != null;
    } on PostgrestException catch (e) {
      logger.e('检查收藏失败: ${e.message}');
      return false;
    } catch (e) {
      logger.e('检查收藏异常: $e');
      return false;
    }
  }

  Future<void> _refreshFavoriteSources({
    required String uid,
    required MovieDetailEntity entity,
    required List<Map<String, dynamic>> initialSources,
  }) async {
    try {
      final allSources = await _searchAllSources(entity);
      final mergedSources = _mergeSourcePayloads([
        ...initialSources,
        ...allSources,
      ]);
      logger.i('📊 后台补全完成: ${entity.vodName}, ${mergedSources.length} 个源');

      final payload = _buildFavoritePayload(
        uid: uid,
        entity: entity,
        sources: mergedSources,
      );
      await _saveOrUpdateFavorite(uid: uid, entity: entity, payload: payload);
    } catch (e) {
      logger.w('收藏后台补全失败: $e');
    }
  }

  Future<void> _saveOrUpdateFavorite({
    required String uid,
    required MovieDetailEntity entity,
    required Map<String, dynamic> payload,
  }) async {
    final existing = await _findExistingFavoriteRecord(
      uid: uid,
      entity: entity,
    );
    if (existing != null) {
      await _updateFavoriteRecord(
        uid: uid,
        existingRecord: existing,
        payload: payload,
      );
      return;
    }

    try {
      await app.supabase.client.from('favorite').insert({
        ...payload,
        'favorited_at': DateTime.now().toUtc().toIso8601String(),
      });
    } on PostgrestException catch (e) {
      final doubanId = buildFavoriteDoubanId(entity);
      if (_isDuplicateFavoriteError(e) && doubanId != null) {
        await app.supabase.client
            .from('favorite')
            .update(payload)
            .eq('uuid', uid)
            .eq('douban_id', doubanId);
        return;
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>?> _findExistingFavoriteRecord({
    required String uid,
    required MovieDetailEntity entity,
  }) async {
    final records = await _findExistingFavoriteRecords(
      uid: uid,
      entity: entity,
    );
    return records.isEmpty ? null : records.first;
  }

  Future<List<Map<String, dynamic>>> _findExistingFavoriteRecords({
    required String uid,
    required MovieDetailEntity entity,
  }) async {
    final targetKey = buildFavoriteKey(entity);
    final doubanId = buildFavoriteDoubanId(entity);

    if (doubanId != null) {
      final byDouban = await app.supabase.client
          .from('favorite')
          .select()
          .eq('uuid', uid)
          .eq('douban_id', doubanId);

      if (byDouban.isNotEmpty) {
        return byDouban
            .map((record) => Map<String, dynamic>.from(record as Map))
            .toList();
      }
    }

    final allFavorites = await app.supabase.client
        .from('favorite')
        .select()
        .eq('uuid', uid);

    final matching = <Map<String, dynamic>>[];
    for (final raw in allFavorites) {
      final record = normalizeFavoriteRecord(
        Map<String, dynamic>.from(raw as Map),
      );
      final favorite = MovieDetailEntity.fromJson(record);
      if (buildFavoriteKey(favorite) == targetKey) {
        matching.add(Map<String, dynamic>.from(raw));
      }
    }

    return matching;
  }

  Future<void> _updateFavoriteRecord({
    required String uid,
    required Map<String, dynamic> existingRecord,
    required Map<String, dynamic> payload,
  }) async {
    final normalized = normalizeFavoriteRecord(existingRecord);
    final doubanId = _normalizeDoubanIdValue(normalized['vod_douban_id']);
    final vodId = normalized['vod_id'];

    if (doubanId != null) {
      await app.supabase.client
          .from('favorite')
          .update(payload)
          .eq('uuid', uid)
          .eq('douban_id', doubanId);
      return;
    }

    if (vodId == null) {
      await _updateFavoriteRecordByFallbackIdentity(
        uid: uid,
        normalizedRecord: normalized,
        payload: payload,
      );
      return;
    }

    await app.supabase.client
        .from('favorite')
        .update(payload)
        .eq('uuid', uid)
        .eq('vod_id', vodId);
  }

  Future<void> _deleteFavoriteRecord({
    required String uid,
    required Map<String, dynamic> existingRecord,
  }) async {
    final normalized = normalizeFavoriteRecord(existingRecord);
    final doubanId = _normalizeDoubanIdValue(normalized['vod_douban_id']);
    final vodId = normalized['vod_id'];

    if (doubanId != null) {
      await app.supabase.client
          .from('favorite')
          .delete()
          .eq('uuid', uid)
          .eq('douban_id', doubanId);
      return;
    }

    if (vodId == null) {
      await _deleteFavoriteRecordByFallbackIdentity(
        uid: uid,
        normalizedRecord: normalized,
      );
      return;
    }

    await app.supabase.client
        .from('favorite')
        .delete()
        .eq('uuid', uid)
        .eq('vod_id', vodId);
  }

  Map<String, dynamic> _buildFavoritePayload({
    required String uid,
    required MovieDetailEntity entity,
    required List<Map<String, dynamic>> sources,
  }) {
    return {
      'uuid': uid,
      'vod_id': buildFavoriteStorageVodId(entity),
      'vod_pic': entity.vodPic,
      'vod_name': entity.vodName,
      'vod_sub': entity.vodSub,
      'vod_area': entity.vodArea,
      'vod_lang': entity.vodLang,
      'vod_year': entity.vodYear,
      'vod_pubdate': entity.vodPubdate,
      'sourceName': entity.sourceName,
      'sourceUrl': entity.sourceUrl,
      'jxUrl': entity.jxUrl,
      'flag': entity.flag,
      'vod_reurl': entity.vodReurl,
      'douban_id': buildFavoriteDoubanId(entity),
      'sources': sources,
      'preferred_source_name': entity.sourceName,
      'content_type': FavoriteRecord.classify(entity).storageValue,
      'updated_at': DateTime.now().toIso8601String(),
    };
  }

  Map<String, dynamic> _buildSourcePayload(MovieDetailEntity entity) {
    return {
      'sourceName': entity.sourceName,
      'sourceUrl': entity.sourceUrl,
      'vodId': buildFavoriteStorageVodId(entity),
      'flag': entity.flag,
      'jxUrl': entity.jxUrl,
      'danmakuApiUrl': entity.danmakuApiUrl,
      'vodReurl': entity.vodReurl,
      'vodPlayFrom': entity.vodPlayFrom,
      'vodPlayNote': entity.vodPlayNote,
      'vodPlayUrl': entity.vodPlayUrl,
      'episodeCount': entity.getEpisodeList().length,
    };
  }

  List<Map<String, dynamic>> _mergeSourcePayloads(
    List<Map<String, dynamic>> sources,
  ) {
    final uniqueSources = <String, Map<String, dynamic>>{};

    for (final source in sources) {
      final sourceName = source['sourceName']?.toString() ?? '';
      final sourceUrl = source['sourceUrl']?.toString() ?? '';
      final vodId = source['vodId'];
      final key = '$sourceName|$sourceUrl|$vodId';

      final current = uniqueSources[key];
      if (current == null) {
        uniqueSources[key] = Map<String, dynamic>.from(source);
        continue;
      }

      final currentEpisodeCount = (current['episodeCount'] as int?) ?? 0;
      final nextEpisodeCount = (source['episodeCount'] as int?) ?? 0;
      if (nextEpisodeCount > currentEpisodeCount) {
        uniqueSources[key] = Map<String, dynamic>.from(source);
      }
    }

    final merged = uniqueSources.values.toList();
    merged.sort((a, b) {
      final aFlag = (a['flag'] as int?) ?? 0;
      final bFlag = (b['flag'] as int?) ?? 0;
      if (aFlag >= 100 && bFlag < 100) return -1;
      if (aFlag < 100 && bFlag >= 100) return 1;

      final aEpisodeCount = (a['episodeCount'] as int?) ?? 0;
      final bEpisodeCount = (b['episodeCount'] as int?) ?? 0;
      return bEpisodeCount.compareTo(aEpisodeCount);
    });
    return merged;
  }

  List<VideoSourceEntity> _getSearchableSources() {
    final allSources = app.sources.isNotEmpty
        ? app.sources
        : [...app.defaultSources, ...app.customSources];
    final storage = GetStorage('SourceFilter');
    final sourceEnabledMap = <String, bool>{};
    for (final source in allSources) {
      final key = 'source_${source.url}_${source.flag}';
      sourceEnabledMap[source.url] = storage.read(key) ?? true;
    }

    return filterSearchableSources(
      allSources: allSources,
      sourceEnabledMap: sourceEnabledMap,
      sensitiveOn: app.sensitiveIsOn.value,
      isVipUser: app.isVipUser.value,
    );
  }

  Options _buildNoCacheOptions() {
    return app.http.cacheOptions
        .copyWith(policy: CachePolicy.noCache)
        .toOptions();
  }

  Map<String, dynamic> _parseResponse(dynamic res) {
    if (res is String) {
      final decoded = jsonDecode(res);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    }

    if (res is Map) {
      return Map<String, dynamic>.from(res);
    }

    return <String, dynamic>{};
  }

  bool _isDuplicateFavoriteError(PostgrestException error) {
    final message = error.message.toLowerCase();
    final details = error.details?.toString().toLowerCase() ?? '';
    final code = error.code?.toLowerCase() ?? '';
    return message.contains('duplicate key') ||
        details.contains('duplicate key') ||
        code == '23505';
  }

  Future<void> _updateFavoriteRecordByFallbackIdentity({
    required String uid,
    required Map<String, dynamic> normalizedRecord,
    required Map<String, dynamic> payload,
  }) async {
    final vodName = normalizedRecord['vod_name']?.toString() ?? '';
    if (vodName.isEmpty) {
      throw StateError('收藏记录缺少可更新标识');
    }

    final sourceName = normalizedRecord['sourceName']?.toString() ?? '';
    final sourceUrl = normalizedRecord['sourceUrl']?.toString() ?? '';
    var query = app.supabase.client
        .from('favorite')
        .update(payload)
        .eq('uuid', uid)
        .eq('vod_name', vodName);

    if (sourceUrl.isNotEmpty) {
      query = query.eq('sourceUrl', sourceUrl);
    } else if (sourceName.isNotEmpty) {
      query = query.eq('sourceName', sourceName);
    }

    await query;
  }

  Future<void> _deleteFavoriteRecordByFallbackIdentity({
    required String uid,
    required Map<String, dynamic> normalizedRecord,
  }) async {
    final vodName = normalizedRecord['vod_name']?.toString() ?? '';
    if (vodName.isEmpty) {
      throw StateError('收藏记录缺少可删除标识');
    }

    final sourceName = normalizedRecord['sourceName']?.toString() ?? '';
    final sourceUrl = normalizedRecord['sourceUrl']?.toString() ?? '';
    var query = app.supabase.client
        .from('favorite')
        .delete()
        .eq('uuid', uid)
        .eq('vod_name', vodName);

    if (sourceUrl.isNotEmpty) {
      query = query.eq('sourceUrl', sourceUrl);
    } else if (sourceName.isNotEmpty) {
      query = query.eq('sourceName', sourceName);
    }

    await query;
  }

  static String _cleanMovieName(String name) {
    return name
        .toLowerCase()
        .replaceAll(RegExp(r'\s*\(.*?\)'), '')
        .replaceAll(RegExp(r'\s*\[.*?\]'), '')
        .replaceAll(RegExp(r'\s*【.*?】'), '')
        .replaceAll(RegExp(r'\s*第.*?季'), '')
        .replaceAll(RegExp(r'\s*第.*?部'), '')
        .replaceAll(RegExp(r'\s*[0-9]+'), '')
        .replaceAll(RegExp(r'\s*[：:].*'), '')
        .replaceAll(RegExp(r'\s+'), '')
        .trim();
  }

  static String _buildFallbackFingerprint(MovieDetailEntity entity) {
    return [
      entity.vodName ?? '',
      entity.vodSub ?? '',
      entity.vodYear ?? '',
      entity.sourceName,
      entity.sourceUrl,
      entity.vodPlayUrl ?? '',
      entity.vodPic ?? '',
    ].where((item) => item.trim().isNotEmpty).join('|');
  }

  static int? _normalizeDoubanIdValue(dynamic value) {
    if (value is int) {
      return value > 0 ? value : null;
    }

    final parsed = int.tryParse(value?.toString() ?? '');
    if (parsed == null || parsed <= 0) {
      return null;
    }
    return parsed;
  }

  static int _stableHash(String value) {
    var hash = 0x811c9dc5;
    for (final codeUnit in value.codeUnits) {
      hash ^= codeUnit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }
}
