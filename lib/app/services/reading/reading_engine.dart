import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:fast_gbk/fast_gbk.dart';

import '../../data/reading/reading_book.dart';
import '../../data/reading/reading_source.dart';
import 'reading_rule_parser.dart';
import 'reading_parse_worker.dart';
import 'reading_site_session_service.dart';

class ReadingSiteLoginRequired extends ReadingRuleException {
  const ReadingSiteLoginRequired(this.sourceId) : super('此书源需要先登录站点');
  final String sourceId;
}

typedef ReadingWebPageLoader =
    Future<({String body, String url})> Function(
      ReadingSource source,
      ReadingRequest request,
      CancelToken token,
    );

typedef ReadingTransport =
    Future<String> Function(ReadingRequest request, CancelToken token);

String decodeReadingResponse(List<int> bytes, {String? contentType}) {
  final headerCharset = RegExp(
    r'''charset\s*=\s*["']?([a-zA-Z0-9_-]+)''',
    caseSensitive: false,
  ).firstMatch(contentType ?? '')?.group(1)?.toLowerCase();
  final asciiHead = latin1.decode(bytes.take(4096).toList());
  final metaCharset = RegExp(
    r'''<meta[^>]+charset\s*=\s*["']?([a-zA-Z0-9_-]+)''',
    caseSensitive: false,
  ).firstMatch(asciiHead)?.group(1)?.toLowerCase();
  final charset = headerCharset ?? metaCharset ?? 'utf-8';
  try {
    return switch (charset) {
      'utf-8' || 'utf8' => utf8.decode(bytes),
      'gbk' || 'gb2312' || 'gb18030' => gbk.decode(bytes),
      _ => throw const ReadingRuleException('书源页面编码不支持'),
    };
  } on FormatException {
    throw const ReadingRuleException('书源页面解码失败');
  }
}

bool isReadingPlaceholder(String body) {
  final title =
      RegExp(
        r'<title[^>]*>([^<]*)</title>',
        caseSensitive: false,
      ).firstMatch(body)?.group(1)?.trim().toLowerCase() ??
      '';
  if (RegExp(
    r'^(redirecting|just a moment|too many requests|访问过于频繁|请求过于频繁)',
  ).hasMatch(title)) {
    return true;
  }
  return body.length < 1200 &&
      RegExp(
        r'redirecting|too many requests|访问过于频繁|请求过于频繁|搜索过于频繁|请稍后再试|关键字最少|关键词最少',
        caseSensitive: false,
      ).hasMatch(body);
}

/// 与 App 的认证 HTTP 链路完全隔离。关闭时取消所属请求和连接。
class ReadingEngine {
  ReadingEngine({
    ReadingTransport? transport,
    HttpClientAdapter? adapter,
    this.siteSessions,
    this.webPageLoader,
    this.recoverSiteSession,
  }) : _transport = transport {
    if (adapter != null) _dio.httpClientAdapter = adapter;
  }
  final ReadingTransport? _transport;
  final ReadingSiteSessionService? siteSessions;
  final ReadingWebPageLoader? webPageLoader;
  final Future<bool> Function(ReadingSource source)? recoverSiteSession;
  final Map<String, DateTime> _lastSearch = {};
  final Map<String, Future<void>> _searchQueue = {};
  final _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 20),
      sendTimeout: const Duration(seconds: 12),
      followRedirects: false,
      responseType: ResponseType.stream,
    ),
  );

  Future<({String body, String url})> _load(
    ReadingSource source,
    ReadingRequest request,
    CancelToken token, [
    int redirects = 0,
  ]) async {
    if (token.isCancelled) throw token.cancelError!;
    ReadingSource.validateHttpUrl(request.url.toString());
    if ((source.authPolicy != 'none' || request.useWebView) &&
        !(Platform.isAndroid || Platform.isIOS || Platform.isMacOS)) {
      throw const ReadingRuleException('站点网页登录暂不支持当前平台');
    }
    if (source.authPolicy != 'none' && siteSessions != null) {
      await recoverSiteSession?.call(source);
    }
    if (source.authPolicy == 'required' &&
        !(await siteSessions?.hasSession(source) ?? false)) {
      throw ReadingSiteLoginRequired(source.id);
    }
    if (request.useWebView) {
      if (request.url.scheme != 'https' ||
          !source.allowsAuthHost(request.url.host)) {
        throw const ReadingRuleException('网页请求目标不在书源允许域名内');
      }
      if (webPageLoader == null) {
        throw const ReadingRuleException('此书源需要网页加载，当前平台尚未接入');
      }
      final result = await webPageLoader!(source, request, token);
      if (token.isCancelled) throw token.cancelError!;
      if (result.body.length > ReadingRuleParser.maxInputLength ||
          isReadingPlaceholder(result.body)) {
        throw const ReadingRuleException('书源网页过大或返回限流占位页');
      }
      _checkAuthFailure(source, result.body, result.url);
      return result;
    }
    final cookie = await siteSessions?.cookieHeader(source, request.url);
    if (token.isCancelled) throw token.cancelError!;
    final headers = {...request.headers, if (cookie != null) 'Cookie': cookie};
    if (_transport != null) {
      final value = await _transport(
        ReadingRequest(
          request.url,
          method: request.method,
          body: request.body,
          headers: headers,
          charset: request.charset,
        ),
        token,
      );
      if (token.isCancelled) throw token.cancelError!;
      if (value.length > ReadingRuleParser.maxInputLength) {
        throw const ReadingRuleException('响应内容过大');
      }
      if (isReadingPlaceholder(value)) {
        throw const ReadingRuleException('书源返回限流或跳转占位页');
      }
      _checkAuthFailure(source, value, request.url.toString());
      return (body: value, url: request.url.toString());
    }
    try {
      final response = await _dio.request<ResponseBody>(
        request.url.toString(),
        data: request.bodyBytes,
        cancelToken: token,
        options: Options(
          method: request.method,
          headers: headers,
          validateStatus: (s) => s != null && s >= 200 && (s < 400 || s == 429),
        ),
      );
      if (response.statusCode == 429) {
        throw const ReadingRuleException('书源请求过于频繁，请稍后再试');
      }
      if (response.statusCode! >= 300) {
        final location = response.headers.value('location');
        if (location == null || redirects >= 4) {
          throw const ReadingRuleException('书源重定向异常');
        }
        // 每次重定向都重新按目标域名计算 Cookie；不转发源站的会话。
        await response.data!.stream.listen(null).cancel();
        final keepPost =
            response.statusCode == 307 || response.statusCode == 308;
        return _load(
          source,
          ReadingRequest(
            request.url.resolve(location),
            method: keepPost ? request.method : 'GET',
            body: keepPost ? request.body : null,
            headers: request.headers,
            charset: request.charset,
            useWebView: request.useWebView,
          ),
          token,
          redirects + 1,
        );
      }
      final bytes = <int>[];
      await for (final chunk in response.data!.stream) {
        if (token.isCancelled) throw token.cancelError!;
        if (bytes.length + chunk.length > ReadingRuleParser.maxInputLength) {
          throw const ReadingRuleException('响应内容过大');
        }
        bytes.addAll(chunk);
      }
      if (token.isCancelled) throw token.cancelError!;
      final body = decodeReadingResponse(
        bytes,
        contentType: response.headers.value('content-type'),
      );
      if (isReadingPlaceholder(body)) {
        throw const ReadingRuleException('书源返回限流或跳转占位页');
      }
      _checkAuthFailure(source, body, request.url.toString());
      return (body: body, url: request.url.toString());
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) rethrow;
      throw const ReadingRuleException('书源请求失败，请稍后重试或更换书源');
    }
  }

  void _checkAuthFailure(ReadingSource source, String body, String url) {
    final signature = source.authFailure;
    if (signature.isEmpty) return;
    final urlPart = signature['urlContains'];
    final bodyPart = signature['bodyContains'];
    if ((urlPart == null || url.contains(urlPart)) &&
        (bodyPart == null || body.contains(bodyPart))) {
      throw ReadingSiteLoginRequired(source.id);
    }
  }

  Future<void> _waitForSearch(ReadingSource source, CancelToken token) async {
    final interval = source.searchIntervalMs;
    if (interval == 0) return;
    final previous = _searchQueue[source.id];
    final release = Completer<void>();
    _searchQueue[source.id] = release.future;
    try {
      if (previous != null) {
        await Future.any<void>([
          previous,
          token.whenCancel.then<void>((error) => throw error),
        ]);
      }
      if (token.isCancelled) throw token.cancelError!;
      final last = _lastSearch[source.id];
      if (last != null) {
        final left =
            Duration(milliseconds: interval) - DateTime.now().difference(last);
        if (left > Duration.zero) {
          final done = Completer<void>();
          final timer = Timer(left, () => done.complete());
          token.whenCancel.then((error) {
            if (!done.isCompleted) done.completeError(error);
          });
          try {
            await done.future;
          } finally {
            timer.cancel();
          }
        }
      }
      if (token.isCancelled) throw token.cancelError!;
      _lastSearch[source.id] = DateTime.now();
    } finally {
      release.complete();
      if (identical(_searchQueue[source.id], release.future)) {
        _searchQueue.remove(source.id);
      }
    }
  }

  String _url(String base, String value, {bool required = false}) {
    if (value.isEmpty) {
      if (required) throw const ReadingRuleException('书源未返回有效链接');
      return '';
    }
    final url = Uri.parse(base).resolve(value).toString();
    ReadingSource.validateHttpUrl(url);
    return url;
  }

  Future<List<ReadingBook>> search(
    ReadingSource source,
    String keyword, {
    required CancelToken token,
    int page = 1,
  }) async {
    final request = source.buildSearchRequest(keyword, page: page);
    await _waitForSearch(source, token);
    final data = await _load(source, request, token);
    final rules = source.rules('ruleSearch');
    final results = <ReadingBook>[];
    final seen = <String>{};
    final parsed = await parseReadingPage({
      'body': data.body,
      'page': page,
      'baseUrl': data.url,
      'list': rules['bookList'],
      'fields': {
        for (final k in ['name', 'bookUrl', 'author', 'intro', 'coverUrl'])
          k: rules[k] ?? '',
      },
    }, token);
    for (final item in (parsed['rows'] as List).cast<Map>()) {
      if (token.isCancelled) throw token.cancelError!;
      final name = item['name'] as String;
      final url = _url(data.url, item['bookUrl'] as String, required: true);
      if (name.isEmpty) throw const ReadingRuleException('书源未返回书名，规则可能已失效');
      if (!seen.add(url)) continue;
      results.add(
        ReadingBook(
          sourceId: source.id,
          url: url,
          name: name,
          author: item['author'] as String,
          intro: item['intro'] as String,
          coverUrl: _url(data.url, item['coverUrl'] as String),
        ),
      );
    }
    return results;
  }

  Future<ReadingBook> detail(
    ReadingSource source,
    ReadingBook book, {
    required CancelToken token,
  }) async {
    final data = await _load(
      source,
      source.buildStageRequest(
        'detail',
        book.url,
        values: {'bookUrl': book.url, 'page': '1'},
      ),
      token,
    );
    final rules = source.rules('ruleBookInfo');
    final parsed = await parseReadingPage({
      'body': data.body,
      'book': book.toJson(),
      'baseUrl': data.url,
      'fields': {
        for (final k in ['name', 'tocUrl', 'author', 'intro', 'coverUrl'])
          k: rules[k] ?? '',
      },
    }, token);
    final item = (parsed['rows'] as List).first as Map;
    final name = item['name'] as String;
    if (name.isEmpty) throw const ReadingRuleException('详情为空，书源可能已失效');
    final toc = item['tocUrl'] as String;
    return ReadingBook(
      sourceId: source.id,
      url: book.url,
      name: name,
      author: item['author'] as String,
      intro: item['intro'] as String,
      coverUrl: _url(data.url, item['coverUrl'] as String),
      tocUrl: toc.isEmpty ? data.url : _url(data.url, toc),
    );
  }

  Future<List<ReadingChapter>> chapters(
    ReadingSource source,
    ReadingBook book, {
    required CancelToken token,
  }) async {
    var url = book.tocUrl.isEmpty ? book.url : book.tocUrl;
    final visited = <String>{};
    final chapterUrls = <String>{};
    final result = <ReadingChapter>[];
    final rules = source.rules('ruleToc');
    while (url.isNotEmpty) {
      if (!visited.add(url) || visited.length > 50) {
        throw const ReadingRuleException('目录分页循环或超过上限');
      }
      final data = await _load(
        source,
        source.buildStageRequest(
          'toc',
          url,
          values: {'bookUrl': book.url, 'page': visited.length.toString()},
        ),
        token,
      );
      final parsed = await parseReadingPage({
        'body': data.body,
        'book': book.toJson(),
        'page': visited.length,
        'baseUrl': data.url,
        'list': rules['chapterList'],
        'fields': {
          'chapterUrl': rules['chapterUrl'],
          'chapterName': rules['chapterName'],
        },
        'next': rules['nextTocUrl'],
      }, token);
      for (final item in (parsed['rows'] as List).cast<Map>()) {
        final link = _url(
          data.url,
          item['chapterUrl'] as String,
          required: true,
        );
        final name = item['chapterName'] as String;
        if (name.isEmpty) throw const ReadingRuleException('目录缺少章节名称');
        if (chapterUrls.add(link)) {
          result.add(ReadingChapter(name: name, url: link));
        }
      }
      url = _url(data.url, parsed['next'] as String);
    }
    if (result.isEmpty) throw const ReadingRuleException('目录为空，书源可能已失效');
    return result;
  }

  Future<String> content(
    ReadingSource source,
    ReadingChapter chapter, {
    required CancelToken token,
    ReadingBook? book,
  }) async {
    var url = chapter.url;
    final visited = <String>{};
    final pages = <String>[];
    final rules = source.rules('ruleContent');
    while (url.isNotEmpty) {
      if (!visited.add(url) || visited.length > 10) {
        throw const ReadingRuleException('正文分页循环或超过上限');
      }
      final data = await _load(
        source,
        source.buildStageRequest(
          'content',
          url,
          values: {
            if (book != null) 'bookUrl': book.url,
            'chapterUrl': chapter.url,
            'page': (pages.length + 1).toString(),
          },
        ),
        token,
      );
      final parsed = await parseReadingPage({
        'body': data.body,
        if (book != null) 'book': book.toJson(),
        'chapter': chapter.toJson(),
        'page': pages.length + 1,
        'baseUrl': data.url,
        'fields': {'content': rules['content']},
        'next': rules['nextContentUrl'],
        'plainContent': true,
        'replace': rules['replaceRegex'],
      }, token);
      final text = ((parsed['rows'] as List).first as Map)['content'] as String;
      if (text.trim().isEmpty) throw const ReadingRuleException('正文为空，书源可能已失效');
      pages.add(text);
      final next = _url(data.url, parsed['next'] as String);
      if (next == url) {
        throw const ReadingRuleException('正文分页循环或超过上限');
      }
      if (source.contentNextPageMode == 'numeric_suffix' &&
          next.isNotEmpty &&
          !_isNumericChapterPage(chapter.url, next)) {
        break;
      }
      url = next;
    }
    return pages.join('\n\n');
  }

  /// 媒体正文必须保留 URL 顺序，不能经过文字正文的 HTML 清理。
  Future<List<String>> mediaUrls(
    ReadingSource source,
    ReadingChapter chapter, {
    required CancelToken token,
    ReadingBook? book,
    int maxItems = 300,
  }) async {
    var url = chapter.url;
    final visited = <String>{};
    final urls = <String>[];
    final rules = source.rules('ruleContent');
    while (url.isNotEmpty) {
      if (!visited.add(url) || visited.length > 10) {
        throw const ReadingRuleException('媒体章节分页循环或超过上限');
      }
      final data = await _load(
        source,
        source.buildStageRequest(
          'content',
          url,
          values: {
            if (book != null) 'bookUrl': book.url,
            'chapterUrl': chapter.url,
            'page': visited.length.toString(),
          },
        ),
        token,
      );
      final parsed = await parseReadingPage({
        'body': data.body,
        if (book != null) 'book': book.toJson(),
        'chapter': chapter.toJson(),
        'page': visited.length,
        'baseUrl': data.url,
        'fields': {'content': rules['content']},
        'next': rules['nextContentUrl'],
      }, token);
      final value =
          ((parsed['rows'] as List).first as Map)['content'] as String;
      for (final part in value.split(RegExp(r'[\r\n]+'))) {
        final item = part.trim();
        if (item.isEmpty) continue;
        final resolved = _url(data.url, item, required: true);
        if (!urls.contains(resolved)) urls.add(resolved);
        if (urls.length > maxItems) {
          throw const ReadingRuleException('媒体章节内容过多');
        }
      }
      url = _url(data.url, parsed['next'] as String);
    }
    if (urls.isEmpty) throw const ReadingRuleException('媒体章节没有可用地址');
    return urls;
  }

  bool _isNumericChapterPage(String chapterUrl, String nextUrl) {
    String stem(String url) =>
        Uri.parse(url).pathSegments.last.replaceFirst(RegExp(r'\.[^.]+$'), '');
    final chapterUri = Uri.parse(chapterUrl);
    final nextUri = Uri.parse(nextUrl);
    if (chapterUri.host != nextUri.host ||
        chapterUri.pathSegments.length != nextUri.pathSegments.length ||
        chapterUri.pathSegments
                .take(chapterUri.pathSegments.length - 1)
                .join('/') !=
            nextUri.pathSegments
                .take(nextUri.pathSegments.length - 1)
                .join('/')) {
      return false;
    }
    final base = stem(chapterUrl);
    if (!RegExp(r'^\d+$').hasMatch(base)) return false;
    return RegExp(
      '^${RegExp.escape(base)}[-_][0-9]+\$',
    ).hasMatch(stem(nextUrl));
  }

  void close() => _dio.close(force: true);
}
