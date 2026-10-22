import 'dart:async';
import 'dart:convert';

import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/data/short_drama_source_entity.dart';
import 'package:zhenhe/app_session.dart';
import 'package:dio/dio.dart';
import 'package:get/get.dart';

class ShortDramaRepository extends GetxService {
  static const _configCacheKey = 'short_drama_runtime_config_v2';
  static const _directExtensions = <String>{'.m3u8', '.mp4', '.webm', '.mov'};

  final List<ShortDramaSourceEntity> _sources = [];
  final Map<String, int> _failureCounts = {};
  final Map<String, DateTime> _cooldowns = {};
  final Map<String, MovieDetailEntity> _details = {};
  int _activeSourceIndex = 0;

  List<ShortDramaSourceEntity> get sources => List.unmodifiable(_sources);
  ShortDramaSourceEntity? get activeSource => _sources.isEmpty
      ? null
      : _sources[_activeSourceIndex.clamp(0, _sources.length - 1)];

  Future<List<ShortDramaSourceEntity>> refreshSourceConfigs({
    bool force = false,
  }) async {
    if (_sources.isNotEmpty && !force) return sources;
    if (force) {
      final now = DateTime.now();
      _cooldowns.removeWhere((_, until) => !until.isAfter(now));
      _failureCounts.removeWhere((code, _) => !_cooldowns.containsKey(code));
    }

    try {
      final result = await app.supabase.client
          .from('short_drama_sources')
          .select('*, parser:short_drama_parsers(*)')
          .eq('is_enabled', true)
          .order('priority', ascending: true);
      final parsed = (result as List)
          .whereType<Map>()
          .map(
            (row) =>
                ShortDramaSourceEntity.fromJson(Map<String, dynamic>.from(row)),
          )
          .where((source) => source.endpoint.isNotEmpty && source.isEnabled)
          .toList();
      if (parsed.isNotEmpty) {
        _replaceSources(parsed);
        app.storage.write(
          _configCacheKey,
          parsed.map((source) => source.toJson()).toList(),
        );
        return sources;
      }
    } catch (error) {
      logger.w('短剧配置读取失败，尝试兼容配置: ${error.runtimeType}');
      try {
        final legacyResult = await app.supabase.client
            .from('short_drama_sources')
            .select()
            .eq('is_enabled', true)
            .order('priority', ascending: true);
        final parsed = (legacyResult as List)
            .whereType<Map>()
            .map(
              (row) => ShortDramaSourceEntity.fromJson(
                Map<String, dynamic>.from(row),
              ),
            )
            .where((source) => source.endpoint.isNotEmpty)
            .toList();
        if (parsed.isNotEmpty) {
          _replaceSources(parsed);
          return sources;
        }
      } catch (legacyError) {
        logger.w('短剧旧配置读取失败: ${legacyError.runtimeType}');
      }
    }

    _restoreCachedSources();
    return sources;
  }

  Future<ShortDramaPage<ShortDramaSummary>> fetchFeedPage(
    int page, {
    CancelToken? cancelToken,
  }) async {
    return _withSourceFailover((source) async {
      final map = await _requestCms(source, {
        'pg': page,
      }, cancelToken: cancelToken);
      return _parseSummaryPage(map, source);
    });
  }

  Future<List<MovieDetailEntity>> fetchDetails(
    Iterable<int> ids, {
    String? sourceCode,
    CancelToken? cancelToken,
  }) async {
    final compactIds = ids.where((id) => id > 0).toSet().toList();
    if (compactIds.isEmpty) return [];
    final source = await _resolveSource(sourceCode);
    try {
      final map = await _requestCms(source, {
        'ac': 'detail',
        'ids': compactIds.join(','),
      }, cancelToken: cancelToken);
      final details = _parseDetailList(map, source);
      for (final item in details) {
        _details[_detailKey(source.code, item.vodId)] = item;
      }
      _markSuccess(source);
      return details;
    } catch (error) {
      if (error is DioException && CancelToken.isCancel(error)) rethrow;
      _markFailure(source);
      rethrow;
    }
  }

  Future<ShortDramaPage<MovieDetailEntity>> fetchTheaterPage(
    int page, {
    CancelToken? cancelToken,
  }) {
    return _fetchDetailPage({'ac': 'detail', 'pg': page}, cancelToken);
  }

  Future<ShortDramaPage<MovieDetailEntity>> fetchTodayUpdates(
    int page, {
    CancelToken? cancelToken,
  }) {
    return _fetchDetailPage({'ac': 'detail', 'h': 24, 'pg': page}, cancelToken);
  }

  Future<ShortDramaPage<MovieDetailEntity>> search(
    String keyword, {
    int page = 1,
    String? sourceCode,
    CancelToken? cancelToken,
  }) async {
    if (sourceCode == null || sourceCode.isEmpty) {
      return _withSourceFailover((source) async {
        final map = await _requestCms(source, {
          'ac': 'detail',
          'wd': keyword.trim(),
          'pg': page,
        }, cancelToken: cancelToken);
        return _parseDetailPage(map, source);
      });
    }
    final source = await _resolveSource(sourceCode);
    final map = await _requestCms(source, {
      'ac': 'detail',
      'wd': keyword.trim(),
      'pg': page,
    }, cancelToken: cancelToken);
    final result = _parseDetailPage(map, source);
    _markSuccess(source);
    return result;
  }

  MovieDetailEntity? cachedDetail(String sourceCode, int vodId) =>
      _details[_detailKey(sourceCode, vodId)];

  Future<String> resolveEpisode(
    MovieDetailEntity drama,
    int episodeIndex, {
    CancelToken? cancelToken,
  }) async {
    final episodes = drama.getEpisodeList();
    if (episodeIndex < 0 || episodeIndex >= episodes.length) return '';
    final source = await _resolveSource(drama.shortDramaSourceCode);
    final token = episodes[episodeIndex].url;

    try {
      return await _resolveWithRetry(source, token, cancelToken: cancelToken);
    } catch (error) {
      logger.w('短剧解析失败 source=${source.code} type=${error.runtimeType}');
    }

    final expectedName = normalizeShortDramaText(drama.vodName ?? '');
    for (final fallback in _availableSources(excluding: source.code)) {
      try {
        final page = await search(
          drama.vodName ?? '',
          sourceCode: fallback.code,
          cancelToken: cancelToken,
        );
        final match = page.items.where((item) {
          return normalizeShortDramaText(item.vodName ?? '') == expectedName &&
              item.getEpisodeList().length > episodeIndex;
        }).firstOrNull;
        if (match == null) continue;

        final fallbackUrl = await _resolveWithRetry(
          fallback,
          match.getEpisodeList()[episodeIndex].url,
          cancelToken: cancelToken,
        );
        _copyPlaybackSource(match, drama);
        return fallbackUrl;
      } catch (error) {
        logger.w('短剧备用解析失败 source=${fallback.code} type=${error.runtimeType}');
      }
    }
    throw const FormatException('没有可用的短剧播放地址');
  }

  List<String> genresFor(MovieDetailEntity drama) {
    final raw = <String>{
      ...?drama.vodClass?.split(RegExp(r'[,，/ ]+')),
      ...?drama.vodTag?.split(RegExp(r'[,，/ ]+')),
    }.where((item) => item.trim().isNotEmpty).toList();
    final source = _sourceByCode(drama.shortDramaSourceCode) ?? activeSource;
    if (source == null || source.genreAliases.isEmpty) return raw;
    final joined = raw.join('|').toLowerCase();
    return source.genreAliases
        .where(
          (alias) => alias.keywords.any(
            (keyword) => joined.contains(keyword.toLowerCase()),
          ),
        )
        .map((alias) => alias.label)
        .toSet()
        .toList();
  }

  Future<ShortDramaPage<MovieDetailEntity>> _fetchDetailPage(
    Map<String, dynamic> params,
    CancelToken? cancelToken,
  ) {
    return _withSourceFailover((source) async {
      final map = await _requestCms(source, params, cancelToken: cancelToken);
      return _parseDetailPage(map, source);
    });
  }

  Future<T> _withSourceFailover<T>(
    Future<T> Function(ShortDramaSourceEntity source) operation,
  ) async {
    await refreshSourceConfigs();
    if (_sources.isEmpty) throw StateError('没有可用的短剧源');
    Object? lastError;
    for (final source in _availableSources()) {
      try {
        final value = await operation(source);
        _activeSourceIndex = _sources.indexOf(source);
        _markSuccess(source);
        return value;
      } catch (error) {
        if (error is DioException && CancelToken.isCancel(error)) rethrow;
        lastError = error;
        _markFailure(source);
        logger.w('短剧请求失败 source=${source.code} type=${error.runtimeType}');
      }
    }
    throw StateError('所有短剧源均不可用: ${lastError.runtimeType}');
  }

  Future<ShortDramaSourceEntity> _resolveSource(String? code) async {
    await refreshSourceConfigs();
    final requested = _sourceByCode(code ?? '');
    return requested ?? activeSource ?? (throw StateError('没有可用的短剧源'));
  }

  Future<Map<String, dynamic>> _requestCms(
    ShortDramaSourceEntity source,
    Map<String, dynamic> operationParams, {
    CancelToken? cancelToken,
  }) async {
    if (source.adapter != 'maccms_v10_json') {
      throw UnsupportedError('不支持的短剧源协议: ${source.adapter}');
    }
    final params = <String, dynamic>{
      ...source.staticQuery,
      ...operationParams,
      if (source.tid != null && !operationParams.containsKey('ids'))
        't': source.tid,
    };
    final result = await app.http
        .get<dynamic>(
          source.endpoint,
          params: params,
          options: Options(
            headers: source.requestHeaders,
            extra: const {'sensitive': true},
          ),
          cancelToken: cancelToken,
        )
        .timeout(Duration(milliseconds: source.requestTimeoutMs));
    final map = _asJsonMap(result);
    final code = (map['code'] as num?)?.toInt();
    if (code != null && code != 1 && code != 200) {
      throw FormatException('CMS 返回失败码: $code');
    }
    if (map['list'] is! List) throw const FormatException('CMS 缺少 list');
    return map;
  }

  Future<String> _resolveWithRetry(
    ShortDramaSourceEntity source,
    String token, {
    CancelToken? cancelToken,
  }) async {
    Object? lastError;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        return await _resolveToken(source, token, cancelToken: cancelToken);
      } catch (error) {
        if (error is DioException && CancelToken.isCancel(error)) rethrow;
        lastError = error;
      }
    }
    throw StateError('解析失败: ${lastError.runtimeType}');
  }

  Future<String> _resolveToken(
    ShortDramaSourceEntity source,
    String token, {
    CancelToken? cancelToken,
  }) async {
    final uri = Uri.tryParse(token);
    final isDirect =
        uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        _directExtensions.any(
          (extension) => uri.path.toLowerCase().endsWith(extension),
        );
    if (source.resolveMode == ShortDramaResolveMode.never ||
        (source.resolveMode == ShortDramaResolveMode.ifNeeded && isDirect)) {
      return token;
    }

    final parser = source.parser;
    if (parser == null || !parser.isEnabled || parser.endpoint.isEmpty) {
      throw const FormatException('短剧源缺少解析器');
    }
    dynamic result;
    final options = Options(
      headers: parser.requestHeaders,
      extra: const {'sensitive': true},
      contentType: Headers.jsonContentType,
    );
    if (parser.httpMethod == 'POST') {
      if (parser.inputLocation == 'body') {
        result = await app.http
            .post<dynamic>(
              parser.endpoint,
              queryParams: parser.staticQuery,
              data: {parser.inputField: token},
              options: options,
              cancelToken: cancelToken,
            )
            .timeout(Duration(milliseconds: parser.timeoutMs));
      } else {
        result = await app.http
            .post<dynamic>(
              parser.endpoint,
              queryParams: {...parser.staticQuery, parser.inputField: token},
              options: options,
              cancelToken: cancelToken,
            )
            .timeout(Duration(milliseconds: parser.timeoutMs));
      }
    } else {
      result = await app.http
          .get<dynamic>(
            parser.endpoint,
            params: {...parser.staticQuery, parser.inputField: token},
            options: options,
            cancelToken: cancelToken,
          )
          .timeout(Duration(milliseconds: parser.timeoutMs));
    }
    final map = _asJsonMap(result);
    final success = _readJsonPath(map, parser.successCodePath);
    final allowed = parser.successValues.any(
      (value) => value?.toString() == success?.toString(),
    );
    if (!allowed) throw const FormatException('解析器返回失败');
    final parsed = _readJsonPath(map, parser.resultUrlPath)?.toString() ?? '';
    final parsedUri = Uri.tryParse(parsed);
    if (parsedUri == null ||
        (parsedUri.scheme != 'http' && parsedUri.scheme != 'https')) {
      throw const FormatException('解析器未返回有效 URL');
    }
    return parsed;
  }

  ShortDramaPage<ShortDramaSummary> _parseSummaryPage(
    Map<String, dynamic> map,
    ShortDramaSourceEntity source,
  ) {
    final list = (map['list'] as List)
        .whereType<Map>()
        .map(
          (item) => ShortDramaSummary.fromJson(
            Map<String, dynamic>.from(item),
            source,
          ),
        )
        .where((item) => item.vodId > 0 && item.name.isNotEmpty)
        .toList();
    return ShortDramaPage(
      items: list,
      page: (map['page'] as num?)?.toInt() ?? 1,
      pageCount: (map['pagecount'] as num?)?.toInt() ?? 1,
      total: (map['total'] as num?)?.toInt() ?? list.length,
      sourceCode: source.code,
    );
  }

  ShortDramaPage<MovieDetailEntity> _parseDetailPage(
    Map<String, dynamic> map,
    ShortDramaSourceEntity source,
  ) {
    final list = _parseDetailList(map, source);
    return ShortDramaPage(
      items: list,
      page: (map['page'] as num?)?.toInt() ?? 1,
      pageCount: (map['pagecount'] as num?)?.toInt() ?? 1,
      total: (map['total'] as num?)?.toInt() ?? list.length,
      sourceCode: source.code,
    );
  }

  List<MovieDetailEntity> _parseDetailList(
    Map<String, dynamic> map,
    ShortDramaSourceEntity source,
  ) {
    return (map['list'] as List)
        .whereType<Map>()
        .map((item) {
          final normalized = _normalizeJson(Map<String, dynamic>.from(item));
          final movie = MovieDetailEntity.fromJson(normalized)
            ..sourceName = source.name
            ..sourceUrl = source.endpoint
            ..shortDramaSourceCode = source.code
            ..isShortDrama = true
            ..jxUrl = '';
          return movie;
        })
        .where((item) => item.vodId != null && item.getEpisodeList().isNotEmpty)
        .toList();
  }

  Map<String, dynamic> _normalizeJson(Map<String, dynamic> input) {
    return input.map((key, value) {
      if (value is String) return MapEntry(key, _decodeHtml(value));
      return MapEntry(key, value);
    });
  }

  Map<String, dynamic> _asJsonMap(Object? value) {
    if (value is Map) return Map<String, dynamic>.from(value);
    if (value is String) {
      final decoded = jsonDecode(value);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    }
    throw const FormatException('接口返回不是 JSON 对象');
  }

  Object? _readJsonPath(Map<String, dynamic> map, String path) {
    Object? current = map;
    for (final segment in path.split('.').where((part) => part.isNotEmpty)) {
      if (current is! Map) return null;
      current = current[segment];
    }
    return current;
  }

  List<ShortDramaSourceEntity> _availableSources({String? excluding}) {
    final available = _sources.where((source) {
      if (source.code == excluding) return false;
      final cooldownUntil = _cooldowns[source.code];
      return cooldownUntil == null;
    }).toList();
    if (available.isNotEmpty) return available;
    return _sources.where((source) => source.code != excluding).toList();
  }

  void _markFailure(ShortDramaSourceEntity source) {
    final failures = (_failureCounts[source.code] ?? 0) + 1;
    _failureCounts[source.code] = failures;
    if (failures >= source.failureThreshold) {
      _cooldowns[source.code] = DateTime.now().add(
        Duration(seconds: source.cooldownSeconds),
      );
    }
  }

  void _markSuccess(ShortDramaSourceEntity source) {
    _failureCounts.remove(source.code);
    _cooldowns.remove(source.code);
  }

  void _replaceSources(List<ShortDramaSourceEntity> values) {
    final previousCode = activeSource?.code;
    _sources
      ..clear()
      ..addAll(values..sort((a, b) => a.priority.compareTo(b.priority)));
    final previousIndex = _sources.indexWhere(
      (source) => source.code == previousCode,
    );
    _activeSourceIndex = previousIndex < 0 ? 0 : previousIndex;
  }

  void _restoreCachedSources() {
    final raw = app.storage.read(_configCacheKey);
    if (raw is! List) return;
    final parsed = raw
        .whereType<Map>()
        .map(
          (row) =>
              ShortDramaSourceEntity.fromJson(Map<String, dynamic>.from(row)),
        )
        .where((source) => source.endpoint.isNotEmpty)
        .toList();
    if (parsed.isNotEmpty) _replaceSources(parsed);
  }

  ShortDramaSourceEntity? _sourceByCode(String code) =>
      _sources.where((source) => source.code == code).firstOrNull;

  String _detailKey(String sourceCode, int? vodId) =>
      '$sourceCode:${vodId ?? 0}';

  void _copyPlaybackSource(MovieDetailEntity source, MovieDetailEntity target) {
    target
      ..vodId = source.vodId
      ..vodPlayFrom = source.vodPlayFrom
      ..vodPlayNote = source.vodPlayNote
      ..vodPlayUrl = source.vodPlayUrl
      ..episodeList = []
      ..sourceName = source.sourceName
      ..sourceUrl = source.sourceUrl
      ..shortDramaSourceCode = source.shortDramaSourceCode
      ..isShortDrama = true
      ..jxUrl = '';
  }

  String _decodeHtml(String value) => value
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>');
}
