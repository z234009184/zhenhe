import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:dio/dio.dart';

import '../../../data/shortplay/shortplay_models.dart';
import '../../../utils/app_constants.dart';
import '../shortplay_codec_family.dart';
import 'shortplay_resolver_config.dart';

/// 取址失败日志级别：400/401 属于契约或鉴权问题记 error，其余降级记 warn。
enum ShortplayResolverFailureLevel { debug, warn, error }

/// 取址服务的调用异常。
///
/// 脱敏红线：消息中仅允许出现阶段、状态码、安全错误码与耗时，
/// 严禁拼接播放 URL、`base_url`、`key_hex`、`apikey`、`Authorization` 或原始响应体。
class ShortplayResolverException implements Exception {
  const ShortplayResolverException(
    this.message, {
    this.statusCode,
    this.code = '',
    this.level = ShortplayResolverFailureLevel.warn,
  });

  final String message;
  final int? statusCode;
  final String code;
  final ShortplayResolverFailureLevel level;

  @override
  String toString() => 'ShortplayResolverException($message)';
}

/// 裁剪版短剧取址服务 HTTP 客户端（一期仅实现 resolve 与 episodes）。
///
/// - `POST /v1/shortplay/resolve`：取流 + 编码白名单过滤 + 清晰度选择
/// - `POST /v1/shortplay/episodes`：分集列表
///
/// 鉴权头同时发送 `apikey` 与 `Authorization: Bearer`，取值默认使用
/// [AppConstants.supabaseAnonKey]，不新增任何密钥。
class ShortplayResolverClient {
  ShortplayResolverClient({
    required Dio dio,
    required ShortplayResolverConfig config,
    Duration budget = const Duration(seconds: 8),
    String? anonKey,
  }) : _dio = dio,
       _config = config,
       _budget = budget,
       _anonKey = anonKey ?? AppConstants.supabaseAnonKey;

  static const String resolvePath = '/v1/shortplay/resolve';
  static const String episodesPath = '/v1/shortplay/episodes';

  /// 仅允许安全短错误码进入异常与日志，防止服务端回显 URL 或凭据。
  static final RegExp _safeErrorCode = RegExp(r'^[a-zA-Z0-9_.-]{1,64}$');

  final Dio _dio;
  final ShortplayResolverConfig _config;
  final Duration _budget;
  final String _anonKey;

  /// 单次取址总预算（默认 8s）；busy 重试的退避与第二次请求共享此预算。
  Duration get budget => _budget;

  /// 实际单次超时：`min(config.timeoutMs, budget)`。
  Duration get effectiveTimeout => _timeoutWithin(null);

  Duration _timeoutWithin(Duration? budget) {
    final capMs = math.min(
      _config.timeoutMs,
      (budget ?? _budget).inMilliseconds,
    );
    return Duration(milliseconds: math.max(1, capMs));
  }

  /// 解析单集播放地址；失败抛 [ShortplayResolverException]，由装饰器回落本地链路。
  Future<ShortplayMediaSource> resolve(
    ShortplayEpisode episode, {
    String? definition,
    required CancelToken cancelToken,
    Duration? budget,
  }) async {
    final body = await _postJson(
      resolvePath,
      <String, dynamic>{
        'series_id': episode.seriesId.trim(),
        'episode_id': episode.videoId.trim(),
        'prefer': '',
      },
      cancelToken,
      '取址',
      budget: budget,
    );
    return _parseMediaSource(body, definition);
  }

  /// 拉取分集目录：`POST /v1/shortplay/episodes`，入参 `{"series_id": "<纯数字>"}`。
  ///
  /// 映射规则：
  /// - 按服务端返回顺序落地，不做字符串排序；
  /// - 服务端 `index` 为 1 基，模型 [ShortplayEpisode.index] 为 0 基，故减 1；
  /// - `total` 必须等于 `episodes.length`，否则按解析失败抛异常，不返回半截数据；
  /// - 200 且 `episodes: []`、`total: 0` 时正常返回空列表（由装饰器决定不回落）。
  Future<ShortplayEpisodeDirectory> fetchEpisodeDirectory(
    String seriesId, {
    required CancelToken cancelToken,
  }) async {
    final id = seriesId.trim();
    final body = await _postJson(
      episodesPath,
      <String, dynamic>{'series_id': id},
      cancelToken,
      '分集',
    );
    final rawEpisodes = body['episodes'];
    if (rawEpisodes is! List) {
      throw const ShortplayResolverException('分集响应结构无效');
    }
    final total = _intOrNull(body['total']);
    if (total == null || total != rawEpisodes.length) {
      throw ShortplayResolverException(
        '分集响应不完整 total=${total ?? '缺失'} count=${rawEpisodes.length}',
      );
    }

    final episodes = <ShortplayEpisode>[];
    for (var position = 0; position < rawEpisodes.length; position++) {
      final map = _asMap(rawEpisodes[position]);
      if (map == null) {
        throw const ShortplayResolverException('分集结构无效');
      }
      final videoId = '${map['video_id'] ?? ''}'.trim();
      if (videoId.isEmpty) {
        throw const ShortplayResolverException('分集结构无效');
      }
      final rawIndex = _intOrNull(map['index']);
      final indexFromOne = rawIndex != null && rawIndex >= 1
          ? rawIndex
          : position + 1;
      final title = '${map['title'] ?? ''}'.trim();
      episodes.add(
        ShortplayEpisode(
          seriesId: id,
          videoId: videoId,
          index: indexFromOne - 1,
          title: title.isEmpty ? '第$indexFromOne集' : title,
        ),
      );
    }

    ShortplaySeries? series;
    final rawSeries = _asMap(body['series']);
    if (rawSeries != null) {
      final seriesTitle = '${rawSeries['title'] ?? ''}'.trim();
      if (seriesTitle.isNotEmpty) {
        series = ShortplaySeries(
          id: id,
          title: seriesTitle,
          episodeCount: episodes.length,
        );
      }
    }

    return ShortplayEpisodeDirectory(
      episodes: List<ShortplayEpisode>.unmodifiable(episodes),
      series: series,
    );
  }

  /// 拉取分集列表：`fetchEpisodeDirectory` 的列表视图。
  Future<List<ShortplayEpisode>> fetchEpisodes(
    String seriesId, {
    required CancelToken cancelToken,
  }) async => (await fetchEpisodeDirectory(
    seriesId,
    cancelToken: cancelToken,
  )).episodes;

  /// 共用 POST：携带 Supabase anon key 鉴权头、受预算约束超时、状态码与日志分级。
  Future<Map<String, dynamic>> _postJson(
    String path,
    Map<String, dynamic> data,
    CancelToken cancelToken,
    String stage, {
    Duration? budget,
  }) async {
    final baseUrl = _config.baseUrl;
    if (baseUrl == null) {
      throw const ShortplayResolverException('取址服务未配置');
    }
    if (cancelToken.isCancelled) throw cancelToken.cancelError!;

    final uri = Uri.parse('$baseUrl$path');
    final timeout = _timeoutWithin(budget);
    final child = CancelToken();
    unawaited(
      cancelToken.whenCancel.then((_) {
        if (!child.isCancelled) child.cancel('调用方取消');
      }),
    );

    final Response<dynamic> response;
    try {
      response = await _dio
          .postUri<dynamic>(
            uri,
            data: data,
            options: Options(
              headers: <String, String>{
                'apikey': _anonKey,
                'Authorization': 'Bearer $_anonKey',
                'Content-Type': 'application/json',
              },
              responseType: ResponseType.json,
              validateStatus: (_) => true,
              sendTimeout: timeout,
              receiveTimeout: timeout,
            ),
            cancelToken: child,
          )
          .timeout(timeout);
    } on TimeoutException {
      if (!child.isCancelled) child.cancel('$stage超时');
      throw ShortplayResolverException('$stage超时 ${timeout.inMilliseconds}ms');
    } on DioException catch (error) {
      if (CancelToken.isCancel(error) || cancelToken.isCancelled) {
        throw cancelToken.isCancelled ? cancelToken.cancelError! : error;
      }
      // 严禁拼接 error.message / requestOptions.uri，防止泄露地址或鉴权头。
      throw ShortplayResolverException('$stage网络失败 ${error.type.name}');
    }

    final status = response.statusCode ?? 0;
    if (status == 200) {
      final body = _asMap(response.data);
      if (body == null) {
        throw ShortplayResolverException('$stage响应不是 JSON');
      }
      return body;
    }

    final code = _errorCode(response.data);
    final label = code.isEmpty ? status.toString() : '$status $code';
    throw ShortplayResolverException(
      '$stage服务返回 $label',
      statusCode: status,
      code: code,
      level: switch (status) {
        400 || 401 => ShortplayResolverFailureLevel.error,
        _ => ShortplayResolverFailureLevel.warn,
      },
    );
  }

  /// 释放独立连接。
  void close() => _dio.close(force: true);

  ShortplayMediaSource _parseMediaSource(
    Map<String, dynamic> body,
    String? preferQuality,
  ) {
    final streams = body['streams'];
    if (streams is! List) {
      throw const ShortplayResolverException('响应缺少 streams');
    }

    final entries = <_ResolverStream>[];
    for (final item in streams) {
      final map = _asMap(item);
      if (map == null) continue;
      final url = _mediaUri(map['url']);
      if (url == null) continue;
      final quality = '${map['quality'] ?? ''}'.trim();
      final codec = ShortplayCodecFamily.canonical('${map['codec'] ?? ''}');
      entries.add(
        _ResolverStream(
          quality: quality,
          codec: codec,
          url: url,
          keyHex: '${map['key_hex'] ?? ''}'.trim(),
        ),
      );
    }
    if (entries.isEmpty) {
      throw const ShortplayResolverException('响应没有可用播放地址');
    }

    final allowed = _config.codecs.toSet();
    final decodable = entries
        .where((stream) => allowed.contains(stream.codec))
        .toList(growable: false);
    if (decodable.isEmpty) {
      throw ShortplayResolverException(
        '无可用编码（白名单 ${_config.codecs.join('/')}）',
      );
    }

    final wanted = preferQuality?.trim().toLowerCase() ?? '';
    final candidates = wanted.isEmpty
        ? decodable
        : decodable
              .where((stream) => stream.quality.toLowerCase() == wanted)
              .toList(growable: false);
    final sorted = <_ResolverStream>[
      ...(candidates.isEmpty ? decodable : candidates),
    ]..sort(_compareStreams);
    final selected = sorted.first;

    final definitions = <String>{
      for (final stream in decodable)
        if (stream.quality.isNotEmpty) stream.quality,
    }.toList()..sort((a, b) => _rank(b).compareTo(_rank(a)));

    return ShortplayMediaSource(
      url: selected.url,
      keyHex: selected.keyHex,
      codec: selected.codec,
      definition: selected.quality,
      definitions: List<String>.unmodifiable(definitions),
    );
  }

  int _compareStreams(_ResolverStream a, _ResolverStream b) {
    final byQuality = _rank(b.quality).compareTo(_rank(a.quality));
    final aH264 = a.codec == ShortplayCodecFamily.h264 ? 0 : 1;
    final bH264 = b.codec == ShortplayCodecFamily.h264 ? 0 : 1;
    if (_config.prefer == ShortplayResolverPrefer.compat) {
      if (aH264 != bH264) return aH264 - bH264;
      return byQuality;
    }
    if (byQuality != 0) return byQuality;
    return aH264 - bH264;
  }

  static int _rank(String quality) =>
      int.tryParse(quality.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  static int? _intOrNull(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  static String _errorCode(Object? data) {
    final body = _asMap(data);
    final raw = body?['error'];
    if (raw is! String) return '';
    final text = raw.trim();
    return _safeErrorCode.hasMatch(text) ? text : '';
  }

  static Map<String, dynamic>? _asMap(Object? data) {
    if (data is Map) return Map<String, dynamic>.from(data);
    if (data is String) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  /// 只接受带主机名、无用户信息的 http/https 地址；非法地址跳过。
  static Uri? _mediaUri(Object? value) {
    if (value is! String) return null;
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      return null;
    }
    return uri;
  }
}

class _ResolverStream {
  const _ResolverStream({
    required this.quality,
    required this.codec,
    required this.url,
    required this.keyHex,
  });

  final String quality;
  final String codec;
  final Uri url;
  final String keyHex;
}
