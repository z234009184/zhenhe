import 'package:zhenhe/app/data/movie_detail_entity.dart';

enum ShortDramaResolveMode { always, ifNeeded, never }

class ShortDramaParserEntity {
  const ShortDramaParserEntity({
    required this.id,
    required this.code,
    required this.name,
    required this.endpoint,
    this.adapter = 'json_url',
    this.httpMethod = 'GET',
    this.staticQuery = const {},
    this.requestHeaders = const {},
    this.inputLocation = 'query',
    this.inputField = 'url',
    this.successCodePath = 'code',
    this.successValues = const [200],
    this.resultUrlPath = 'url',
    this.timeoutMs = 15000,
    this.isEnabled = true,
  });

  final int id;
  final String code;
  final String name;
  final String adapter;
  final String endpoint;
  final String httpMethod;
  final Map<String, dynamic> staticQuery;
  final Map<String, String> requestHeaders;
  final String inputLocation;
  final String inputField;
  final String successCodePath;
  final List<Object?> successValues;
  final String resultUrlPath;
  final int timeoutMs;
  final bool isEnabled;

  factory ShortDramaParserEntity.fromJson(Map<String, dynamic> json) {
    return ShortDramaParserEntity(
      id: (json['id'] as num?)?.toInt() ?? 0,
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      adapter: json['adapter']?.toString() ?? 'json_url',
      endpoint: json['endpoint']?.toString() ?? '',
      httpMethod: (json['http_method']?.toString() ?? 'GET').toUpperCase(),
      staticQuery: _mapFrom(json['static_query']),
      requestHeaders: _stringMapFrom(json['request_headers']),
      inputLocation: json['input_location']?.toString() ?? 'query',
      inputField: json['input_field']?.toString() ?? 'url',
      successCodePath: json['success_code_path']?.toString() ?? 'code',
      successValues: json['success_values'] is List
          ? List<Object?>.from(json['success_values'] as List)
          : const [200],
      resultUrlPath: json['result_url_path']?.toString() ?? 'url',
      timeoutMs: (json['timeout_ms'] as num?)?.toInt() ?? 15000,
      isEnabled: json['is_enabled'] as bool? ?? true,
    );
  }

  factory ShortDramaParserEntity.legacy(String parseUrl) {
    final uri = Uri.tryParse(parseUrl);
    final endpoint = uri == null ? parseUrl : parseUrl.split('?').first;
    final query = uri == null
        ? const <String, dynamic>{}
        : Map<String, dynamic>.from(uri.queryParameters);
    return ShortDramaParserEntity(
      id: 0,
      code: 'legacy-parser',
      name: '旧版解析器',
      endpoint: endpoint,
      staticQuery: query,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': code,
    'name': name,
    'adapter': adapter,
    'endpoint': endpoint,
    'http_method': httpMethod,
    'static_query': staticQuery,
    'request_headers': requestHeaders,
    'input_location': inputLocation,
    'input_field': inputField,
    'success_code_path': successCodePath,
    'success_values': successValues,
    'result_url_path': resultUrlPath,
    'timeout_ms': timeoutMs,
    'is_enabled': isEnabled,
  };
}

/// 映射 Supabase 表 `short_drama_sources`，同时兼容旧字段。
class ShortDramaSourceEntity {
  const ShortDramaSourceEntity({
    required this.id,
    required this.code,
    required this.name,
    required this.endpoint,
    this.adapter = 'maccms_v10_json',
    this.staticQuery = const {},
    this.requestHeaders = const {},
    this.tid,
    this.pageSize = 20,
    this.resolveMode = ShortDramaResolveMode.ifNeeded,
    this.parser,
    this.priority = 0,
    this.isEnabled = true,
    this.failureThreshold = 2,
    this.cooldownSeconds = 300,
    this.requestTimeoutMs = 20000,
    this.genreAliases = const [],
    this.createdAt,
    this.updatedAt,
    this.legacyBaseUrl = '',
    this.legacyParseUrl = '',
  });

  final int id;
  final String code;
  final String name;
  final String adapter;
  final String endpoint;
  final Map<String, dynamic> staticQuery;
  final Map<String, String> requestHeaders;
  final int? tid;
  final int pageSize;
  final ShortDramaResolveMode resolveMode;
  final ShortDramaParserEntity? parser;
  final int priority;
  final bool isEnabled;
  final int failureThreshold;
  final int cooldownSeconds;
  final int requestTimeoutMs;
  final List<ShortDramaGenreAlias> genreAliases;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String legacyBaseUrl;
  final String legacyParseUrl;

  String get baseUrl => endpoint;
  bool get needParse => resolveMode != ShortDramaResolveMode.never;
  String? get parseUrl => parser?.endpoint.isNotEmpty == true
      ? parser!.endpoint
      : legacyParseUrl.isEmpty
      ? null
      : legacyParseUrl;

  factory ShortDramaSourceEntity.fromJson(Map<String, dynamic> json) {
    final legacyBaseUrl = json['base_url']?.toString() ?? '';
    final endpointValue = json['endpoint']?.toString() ?? '';
    final parserJson = json['parser'] ?? json['short_drama_parsers'];
    final legacyParseUrl = json['parse_url']?.toString() ?? '';
    final needParse = json['need_parse'] as bool? ?? false;
    final parser = parserJson is Map
        ? ShortDramaParserEntity.fromJson(Map<String, dynamic>.from(parserJson))
        : legacyParseUrl.isNotEmpty
        ? ShortDramaParserEntity.legacy(legacyParseUrl)
        : null;
    final rawResolveMode = json['resolve_mode']?.toString();

    return ShortDramaSourceEntity(
      id: (json['id'] as num?)?.toInt() ?? 0,
      code: json['code']?.toString().trim().isNotEmpty == true
          ? json['code'].toString()
          : 'legacy-${json['id'] ?? 0}',
      name: json['name']?.toString() ?? '',
      adapter: json['adapter']?.toString() ?? 'maccms_v10_json',
      endpoint: endpointValue.isNotEmpty ? endpointValue : legacyBaseUrl,
      staticQuery: _mapFrom(json['static_query']),
      requestHeaders: _stringMapFrom(json['request_headers']),
      tid: (json['tid'] as num?)?.toInt(),
      pageSize: (json['page_size'] as num?)?.toInt() ?? 20,
      resolveMode: _parseResolveMode(rawResolveMode, needParse: needParse),
      parser: parser,
      priority: (json['priority'] as num?)?.toInt() ?? 0,
      isEnabled: json['is_enabled'] as bool? ?? true,
      failureThreshold: (json['failure_threshold'] as num?)?.toInt() ?? 2,
      cooldownSeconds: (json['cooldown_seconds'] as num?)?.toInt() ?? 300,
      requestTimeoutMs: (json['request_timeout_ms'] as num?)?.toInt() ?? 20000,
      genreAliases: (json['genre_aliases'] as List? ?? const [])
          .whereType<Map>()
          .map(
            (item) =>
                ShortDramaGenreAlias.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList(),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? ''),
      legacyBaseUrl: legacyBaseUrl,
      legacyParseUrl: legacyParseUrl,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': code,
    'name': name,
    'adapter': adapter,
    'endpoint': endpoint,
    'static_query': staticQuery,
    'request_headers': requestHeaders,
    'tid': tid,
    'page_size': pageSize,
    'resolve_mode': resolveMode.name,
    'parser': parser?.toJson(),
    'priority': priority,
    'is_enabled': isEnabled,
    'failure_threshold': failureThreshold,
    'cooldown_seconds': cooldownSeconds,
    'request_timeout_ms': requestTimeoutMs,
    'genre_aliases': genreAliases.map((item) => item.toJson()).toList(),
    'base_url': legacyBaseUrl.isNotEmpty ? legacyBaseUrl : endpoint,
    'need_parse': needParse,
    'parse_url': legacyParseUrl.isNotEmpty ? legacyParseUrl : parseUrl,
  };

  @override
  String toString() => 'ShortDramaSourceEntity(code: $code, name: $name)';
}

class ShortDramaGenreAlias {
  const ShortDramaGenreAlias({required this.label, required this.keywords});

  final String label;
  final List<String> keywords;

  factory ShortDramaGenreAlias.fromJson(Map<String, dynamic> json) {
    return ShortDramaGenreAlias(
      label: json['label']?.toString() ?? '',
      keywords: (json['keywords'] as List? ?? const [])
          .map((item) => item.toString())
          .where((item) => item.isNotEmpty)
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {'label': label, 'keywords': keywords};
}

class ShortDramaSummary {
  const ShortDramaSummary({
    required this.vodId,
    required this.name,
    required this.sourceCode,
    this.typeName = '',
    this.remarks = '',
    this.updatedAt = '',
  });

  final int vodId;
  final String name;
  final String sourceCode;
  final String typeName;
  final String remarks;
  final String updatedAt;

  factory ShortDramaSummary.fromJson(
    Map<String, dynamic> json,
    ShortDramaSourceEntity source,
  ) {
    return ShortDramaSummary(
      vodId: (json['vod_id'] as num?)?.toInt() ?? 0,
      name: _decodeHtml(json['vod_name']?.toString() ?? ''),
      sourceCode: source.code,
      typeName: _decodeHtml(json['type_name']?.toString() ?? ''),
      remarks: _decodeHtml(json['vod_remarks']?.toString() ?? ''),
      updatedAt: json['vod_time']?.toString() ?? '',
    );
  }
}

class ShortDramaPage<T> {
  const ShortDramaPage({
    required this.items,
    required this.page,
    required this.pageCount,
    required this.total,
    required this.sourceCode,
  });

  final List<T> items;
  final int page;
  final int pageCount;
  final int total;
  final String sourceCode;
  bool get hasMore => page < pageCount;
}

class ShortDramaPlaybackArgs {
  const ShortDramaPlaybackArgs({
    required this.drama,
    this.initialEpisodeIndex = 0,
    this.initialPosition = 0,
  });

  final MovieDetailEntity drama;
  final int initialEpisodeIndex;
  final int initialPosition;
}

class ShortDramaFollowEntry {
  const ShortDramaFollowEntry({
    required this.contentKey,
    required this.sourceCode,
    required this.vodId,
    required this.drama,
    required this.updatedAt,
  });

  final String contentKey;
  final String sourceCode;
  final String vodId;
  final MovieDetailEntity drama;
  final DateTime updatedAt;
}

ShortDramaResolveMode _parseResolveMode(
  String? value, {
  required bool needParse,
}) {
  return switch (value) {
    'always' => ShortDramaResolveMode.always,
    'never' => ShortDramaResolveMode.never,
    'ifNeeded' || 'if_needed' => ShortDramaResolveMode.ifNeeded,
    _ => needParse ? ShortDramaResolveMode.always : ShortDramaResolveMode.never,
  };
}

Map<String, dynamic> _mapFrom(Object? value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  return const {};
}

Map<String, String> _stringMapFrom(Object? value) {
  if (value is! Map) return const {};
  return value.map((key, item) => MapEntry(key.toString(), item.toString()));
}

String _decodeHtml(String value) => value
    .replaceAll('&amp;', '&')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>');

String normalizeShortDramaText(String value) =>
    value.trim().toLowerCase().replaceAll(RegExp(r'[\s·•:：,，。.!！?？_-]+'), '');
