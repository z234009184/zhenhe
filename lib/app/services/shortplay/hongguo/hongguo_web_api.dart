// 官网 SSR 目录/分集/搜索/分享解析。
//
// 官网页面无需签名：分类页与分集页都内嵌 `_ROUTER_DATA` 或 `vid_list`，
// 这里只读取其中的 JSON 字面量，不执行任何远端脚本。

import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../data/shortplay/shortplay_models.dart';
import '../shortplay_api.dart';
import 'hongguo_mapper.dart';

/// 红果官网站点数据源。
class HongguoWebApi {
  HongguoWebApi({required Dio dio, this.baseUrl = defaultBaseUrl}) : _dio = dio;

  static const defaultBaseUrl = 'https://hongguoduanju.com';
  static const _userAgent =
      'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';
  static const _seriesId = r'^[0-9]{15,20}$';

  final Dio _dio;
  final String baseUrl;

  /// 分类页：推荐/真人剧使用 `real-drama`，漫剧与 AI 剧各有独立分类。
  Future<ShortplayCatalogPage> fetchCatalogPage({
    required ShortplayCategory category,
    required int page,
    required CancelToken cancelToken,
  }) async {
    final contentType = _contentType(category);
    final target = page < 1 ? 1 : page;
    final url =
        '$baseUrl/category/$contentType${target > 1 ? '?page=$target' : ''}';
    final html = await _fetchHtml(url, stage: '目录', cancelToken: cancelToken);
    final router = routerData(html);
    if (router == null) {
      throw const ShortplayApiException('目录：来源页面未返回目录数据');
    }
    final loader = router['loaderData'];
    Map<String, dynamic>? route;
    if (loader is Map) {
      for (final value in loader.values) {
        if (value is Map) {
          final categoryRoute = value['categoryRoute'];
          if (categoryRoute is Map &&
              '${categoryRoute['contentType']}' == contentType) {
            route = Map<String, dynamic>.from(value);
            break;
          }
        }
      }
    }
    if (route == null ||
        route['isSuccess'] == false ||
        route['recommendList'] is! List) {
      throw const ShortplayApiException('目录：来源目录暂不可用');
    }
    final rows = (route['recommendList'] as List).whereType<Map>().toList();
    final items = HongguoMapper.seriesList(rows);
    if (rows.isNotEmpty && items.isEmpty) {
      throw const ShortplayApiException('目录：暂无可展示的短剧');
    }
    final pagination = route['pagination'] is Map
        ? Map<String, dynamic>.from(route['pagination'] as Map)
        : const <String, dynamic>{};
    final totalPages =
        int.tryParse(HongguoMapper.text(pagination['totalPages'])) ??
        int.tryParse(HongguoMapper.text(route['totalPages'])) ??
        0;
    final advances = items.isNotEmpty && totalPages > target;
    return ShortplayCatalogPage(
      items: List.unmodifiable(items),
      nextCursor: advances ? ShortplayCursor(target + 1, '') : null,
    );
  }

  /// 分集页：`/player/{sid}` 的 `vid_list` 下标即集数。
  ///
  /// 严格拒绝 `v1_` 等混淆串以及集数少于 `episode_cnt` 的残缺预览列表。
  Future<ShortplayEpisodeDirectory> fetchDirectory(
    String seriesId, {
    required CancelToken cancelToken,
  }) async {
    if (!RegExp(_seriesId).hasMatch(seriesId)) {
      throw const ShortplayApiException('剧集：短剧标识无效');
    }
    final html = await _fetchHtml(
      '$baseUrl/player/$seriesId',
      stage: '剧集',
      cancelToken: cancelToken,
    );
    final match = RegExp(r'"vid_list"\s*:\s*\[([^\]]*)\]').firstMatch(html);
    if (match == null) {
      throw const ShortplayApiException('剧集：官网页面未找到分集数据');
    }
    final vids = <String>[];
    final seen = <String>{};
    for (final raw in match.group(1)!.split(',')) {
      final videoId = raw.trim().replaceAll(RegExp(r'^"|"$'), '');
      if (videoId.isEmpty) continue;
      if (!RegExp(r'^[0-9]{15,20}$').hasMatch(videoId)) {
        throw const ShortplayApiException('剧集：官网分集列表为空');
      }
      if (!seen.add(videoId)) {
        throw const ShortplayApiException('剧集：官网分集数据异常');
      }
      vids.add(videoId);
    }
    if (vids.isEmpty) {
      throw const ShortplayApiException('剧集：官网分集列表为空');
    }
    final expectedCount = _pickJsonPositiveInt(html, 'episode_cnt');
    if (expectedCount > 0 && vids.length < expectedCount) {
      throw const ShortplayApiException('剧集：官网仅返回残缺预览分集');
    }
    final title = pickJsonString(html, 'series_name');
    final cover = pickJsonString(html, 'series_cover');
    final series = ShortplaySeries(
      id: seriesId,
      title: title.isEmpty ? '未命名短剧' : title,
      cover: HongguoMapper.httpUri(cover),
      episodeCount: vids.length,
    );
    return ShortplayEpisodeDirectory(
      episodes: List.unmodifiable([
        for (var index = 0; index < vids.length; index++)
          ShortplayEpisode(
            seriesId: seriesId,
            videoId: vids[index],
            index: index,
            title: '第${index + 1}集',
          ),
      ]),
      series: series,
    );
  }

  /// 官网搜索：`/api/search/result` 返回 JSON；页面本身已不再内嵌搜索结果。
  ///
  /// [offset] 从 0 起，对应官网页码 `offset + 1`；仍有下一页时返回 nextOffset。
  Future<ShortplaySearchPage> search(
    String keyword, {
    int offset = 0,
    required CancelToken cancelToken,
  }) async {
    final key = keyword.trim();
    if (key.isEmpty) throw const ShortplayApiException('搜索：关键词无效');
    final page = offset < 0 ? 1 : offset + 1;
    final json = await _fetchJson(
      '$baseUrl/api/search/result?aid=8662'
      '&query=${Uri.encodeQueryComponent(key)}&page=$page',
      stage: '搜索',
      cancelToken: cancelToken,
    );
    final rows = json['searchList'];
    if (rows is! List) {
      throw const ShortplayApiException('搜索：返回结构无效');
    }
    final list = rows.whereType<Map>().toList();
    final items = HongguoMapper.seriesList(list);
    if (list.isNotEmpty && items.isEmpty) {
      throw const ShortplayApiException('搜索：返回的条目无法识别');
    }
    return ShortplaySearchPage(
      items: List.unmodifiable(items),
      nextOffset: json['hasMore'] == true ? page : null,
    );
  }

  /// 分享文本 → 有效短剧；逐个候选通过 [directoryLoader]（或默认官网分集页）校验。
  Future<ShortplayShareInfo> share(
    String text, {
    required CancelToken cancelToken,
    Future<ShortplayEpisodeDirectory> Function(
      String seriesId, {
      required CancelToken cancelToken,
    })?
    directoryLoader,
  }) async {
    final candidates = <String>{};
    for (final match in RegExp(r'[0-9]{15,20}').allMatches(text)) {
      candidates.add(match.group(0)!);
      if (candidates.length >= 5) break;
    }
    if (candidates.isEmpty) {
      throw const ShortplayApiException('请先输入分享链接或口令');
    }
    final loadDir = directoryLoader ?? fetchDirectory;
    for (final id in candidates) {
      try {
        final directory = await loadDir(id, cancelToken: cancelToken);
        return ShortplayShareInfo(
          videoId: id,
          title: directory.series?.title ?? '分享短剧',
        );
      } on ShortplayApiException {
        if (cancelToken.isCancelled) rethrow;
      }
    }
    if (cancelToken.isCancelled) throw cancelToken.cancelError!;
    throw const ShortplayApiException('未识别到有效短剧');
  }

  Future<String> _fetchHtml(
    String url, {
    required String stage,
    required CancelToken cancelToken,
    int maxBytes = 8 * 1024 * 1024,
    String accept = 'text/html,application/xhtml+xml',
  }) async {
    if (cancelToken.isCancelled) throw cancelToken.cancelError!;
    final Response<String> response;
    try {
      response = await _dio.get<String>(
        url,
        cancelToken: cancelToken,
        options: Options(
          headers: {
            'User-Agent': _userAgent,
            'Referer': '$baseUrl/',
            'Accept': accept,
          },
          responseType: ResponseType.plain,
          followRedirects: false,
          extra: const {'sensitive': true},
          validateStatus: (status) =>
              status != null && status >= 200 && status < 300,
        ),
      );
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) rethrow;
      final status = error.response?.statusCode;
      throw ShortplayApiException(
        status != null ? '$stage：HTTP $status' : '$stage：网络连接失败',
      );
    }
    if (cancelToken.isCancelled) throw cancelToken.cancelError!;
    final text = response.data ?? '';
    if (text.isEmpty) throw ShortplayApiException('$stage：页面为空');
    if (text.length > maxBytes) {
      throw ShortplayApiException('$stage：页面过大');
    }
    return text;
  }

  Future<Map<String, dynamic>> _fetchJson(
    String url, {
    required String stage,
    required CancelToken cancelToken,
  }) async {
    final text = await _fetchHtml(
      url,
      stage: stage,
      cancelToken: cancelToken,
      maxBytes: 4 * 1024 * 1024,
      accept: 'application/json, text/plain, */*',
    );
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw ShortplayApiException('$stage：返回结构无效');
    }
    if (decoded is! Map) throw ShortplayApiException('$stage：返回结构无效');
    final code = decoded['code'];
    if (code is String) {
      throw ShortplayApiException(
        '$stage：搜索服务暂不可用（${decoded['message'] ?? code}）',
      );
    }
    return Map<String, dynamic>.from(decoded);
  }

  static String _contentType(ShortplayCategory category) =>
      switch (category.name) {
        'comic' => 'comic-drama',
        'ai' => 'ai-drama',
        _ => 'real-drama',
      };

  /// 读取 `_ROUTER_DATA` 的 JSON 赋值，绝不执行页面脚本。
  static Map<String, dynamic>? routerData(String html) {
    final marker = html.indexOf('_ROUTER_DATA');
    if (marker < 0) return null;
    final start = html.indexOf('{', marker);
    if (start < 0) return null;
    final end = _matchObject(html, start);
    if (end == null) return null;
    try {
      final decoded = jsonDecode(html.substring(start, end));
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } on FormatException {
      return null;
    }
  }

  /// 字符串感知的括号匹配，避免 JSON 内的花括号破坏截取。
  static int? _matchObject(String source, int start) {
    var depth = 0;
    var inString = false;
    var escaped = false;
    for (var index = start; index < source.length; index++) {
      final char = source.codeUnitAt(index);
      if (inString) {
        if (escaped) {
          escaped = false;
        } else if (char == 0x5c) {
          escaped = true;
        } else if (char == 0x22) {
          inString = false;
        }
        continue;
      }
      if (char == 0x22) {
        inString = true;
      } else if (char == 0x7b) {
        depth++;
      } else if (char == 0x7d) {
        depth--;
        if (depth == 0) return index + 1;
      }
    }
    return null;
  }

  static int _pickJsonPositiveInt(String html, String key) {
    final match = RegExp('"$key"\\s*:\\s*"?(\\d+)"?').firstMatch(html);
    if (match == null) return 0;
    return int.tryParse(match.group(1)!) ?? 0;
  }

  /// 从 HTML 中安全取出字符串字段（不执行脚本）。
  static String pickJsonString(String html, String key) {
    final match = RegExp(
      '"$key"\\s*:\\s*("(?:\\\\.|[^"\\\\])*")',
    ).firstMatch(html);
    if (match == null) return '';
    try {
      final decoded = jsonDecode(match.group(1)!);
      return decoded is String
          ? decoded
                .replaceAll(r'\/', '/')
                .replaceAll(r'\u0026', '&')
                .replaceAll('&amp;', '&')
          : '';
    } on FormatException {
      return '';
    }
  }
}
