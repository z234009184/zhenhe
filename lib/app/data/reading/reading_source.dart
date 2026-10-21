import 'dart:convert';

import 'package:fast_gbk/fast_gbk.dart';

import '../../services/reading/reading_rule_parser.dart';

class ReadingRequest {
  const ReadingRequest(
    this.url, {
    this.method = 'GET',
    this.body,
    this.headers = const {},
    this.charset = 'utf-8',
    this.useWebView = false,
    this.waitSelector,
  });
  final Uri url;
  final String method;
  final String? body;
  final Map<String, String> headers;
  final String charset;
  final bool useWebView;
  final String? waitSelector;
  List<int>? get bodyBytes => body == null
      ? null
      : charset == 'utf-8'
      ? utf8.encode(body!)
      : gbk.encode(body!);
}

/// 保留原始定义，但只有已验证的静态能力能够创建可执行书源。
class ReadingSource {
  ReadingSource._(this.id, this.version, this.definition);
  final String id;
  final int version;
  final Map<String, dynamic> definition;
  String get name => definition['bookSourceName'] as String;
  String get sourceUrl => definition['bookSourceUrl'] as String;
  String get group => definition['bookSourceGroup'] as String? ?? '';
  int get searchIntervalMs => definition['searchIntervalMs'] as int? ?? 0;
  int get searchMinLength => definition['searchMinLength'] as int? ?? 0;
  String get authPolicy => definition['authPolicy'] as String? ?? 'none';
  String? get loginUrl => definition['loginUrl'] as String?;
  bool get enabledCookieJar => definition['enabledCookieJar'] == true;
  Set<String> get authHosts => {
    Uri.parse(sourceUrl).host.toLowerCase(),
    if (loginUrl != null) Uri.parse(loginUrl!).host.toLowerCase(),
    for (final host in (definition['authHosts'] as List? ?? const []))
      (host as String).toLowerCase(),
  };
  Map<String, String> get authFailure {
    final raw = definition['authFailure'];
    return raw is Map
        ? raw.map((key, value) => MapEntry(key as String, value as String))
        : const {};
  }

  bool allowsAuthHost(String host) => authHosts.contains(host.toLowerCase());
  String get contentNextPageMode =>
      definition['contentNextPageMode'] as String? ?? '';

  static const _requiredRules = {
    'ruleSearch': ['bookList', 'name', 'bookUrl'],
    'ruleBookInfo': ['name'],
    'ruleToc': ['chapterList', 'chapterName', 'chapterUrl'],
    'ruleContent': ['content'],
  };
  static const _ruleFields = {
    'ruleSearch': {
      'bookList',
      'name',
      'bookUrl',
      'author',
      'coverUrl',
      'intro',
      'kind',
      'lastChapter',
      'wordCount',
      'checkKeyWord',
    },
    'ruleBookInfo': {
      'name',
      'author',
      'coverUrl',
      'intro',
      'kind',
      'lastChapter',
      'wordCount',
      'tocUrl',
    },
    'ruleToc': {'chapterList', 'chapterName', 'chapterUrl', 'nextTocUrl'},
    'ruleContent': {'content', 'nextContentUrl', 'replaceRegex'},
  };

  factory ReadingSource.fromDefinition(
    Map<String, dynamic> raw, {
    String? id,
    int version = 1,
  }) {
    // 深拷贝：调用方修改导入对象不得改变已经校验的源。
    final data = jsonDecode(jsonEncode(raw)) as Map<String, dynamic>;
    void fail(String field) => throw FormatException('书源字段无效或首期不支持：$field');
    if (data['bookSourceName'] is! String ||
        (data['bookSourceName'] as String).trim().isEmpty) {
      fail('bookSourceName');
    }
    if (data['bookSourceGroup'] != null && data['bookSourceGroup'] is! String) {
      fail('bookSourceGroup');
    }
    if (data['bookSourceUrl'] is! String) fail('bookSourceUrl');
    final url = data['bookSourceUrl'] as String;
    validateHttpUrl(url);
    if (version < 1) fail('version');
    if (data['bookSourceType'] != null && data['bookSourceType'] != 0) {
      fail('bookSourceType');
    }
    if (data['searchIntervalMs'] != null &&
        (data['searchIntervalMs'] is! int ||
            (data['searchIntervalMs'] as int) < 0 ||
            (data['searchIntervalMs'] as int) > 300000)) {
      fail('searchIntervalMs');
    }
    if (data['searchMinLength'] != null &&
        (data['searchMinLength'] is! int ||
            (data['searchMinLength'] as int) < 0 ||
            (data['searchMinLength'] as int) > 50)) {
      fail('searchMinLength');
    }
    if (data['contentNextPageMode'] != null &&
        data['contentNextPageMode'] != 'numeric_suffix') {
      fail('contentNextPageMode');
    }
    final authPolicy = data['authPolicy'] ?? 'none';
    if (!{'none', 'optional', 'required'}.contains(authPolicy)) {
      fail('authPolicy');
    }
    final loginUrl = data['loginUrl'];
    if (authPolicy != 'none') {
      if (loginUrl is! String ||
          loginUrl.isEmpty ||
          data['enabledCookieJar'] != true) {
        fail('loginUrl');
      }
      validateHttpUrl(loginUrl);
      if (Uri.parse(loginUrl).scheme != 'https') fail('loginUrl');
    } else if (loginUrl != null && loginUrl.toString().isNotEmpty) {
      fail('authPolicy');
    }
    final hosts = data['authHosts'];
    if (hosts != null &&
        (hosts is! List ||
            hosts.length > 8 ||
            hosts.any(
              (host) =>
                  host is! String ||
                  host.isEmpty ||
                  host.length > 253 ||
                  Uri.tryParse('https://$host')?.host.toLowerCase() !=
                      host.toLowerCase() ||
                  host.contains(RegExp(r'[/\\:@*]')),
            ))) {
      fail('authHosts');
    }
    final authFailure = data['authFailure'];
    if (authFailure != null && authPolicy == 'none') fail('authFailure');
    if (authFailure != null &&
        (authFailure is! Map ||
            authFailure.keys.any(
              (key) => !{'urlContains', 'bodyContains'}.contains(key),
            ) ||
            authFailure.values.any(
              (value) =>
                  value is! String || value.isEmpty || value.length > 200,
            ))) {
      fail('authFailure');
    }
    for (final key in [
      'jsLib',
      'loginUi',
      'loginCheckJs',
      'coverDecodeJs',
      'bookSourceVariable',
    ]) {
      if (data[key] != null && data[key].toString().isNotEmpty) fail(key);
    }
    if (data['enableDangerousApi'] == true) fail('enableDangerousApi');
    if (data['searchUrl'] is! String || (data['searchUrl'] as String).isEmpty) {
      fail('searchUrl');
    }
    final parser = ReadingRuleParser();
    for (final entry in _requiredRules.entries) {
      var value = data[entry.key];
      if (value is String) {
        try {
          value = jsonDecode(value);
        } catch (_) {
          fail(entry.key);
        }
      }
      if (value is! Map) fail(entry.key);
      final rules = value as Map;
      for (final field in entry.value) {
        if (rules[field] is! String || (rules[field] as String).isEmpty) {
          fail('${entry.key}.$field');
        }
      }
      for (final field in rules.keys) {
        final rule = rules[field];
        if (rule == null || rule == '') continue;
        if (!_ruleFields[entry.key]!.contains(field) || rule is! String) {
          fail('${entry.key}.不支持的字段');
        }
        if (field == 'checkKeyWord') continue;
        if (field == 'replaceRegex' && !(rule as String).startsWith('##')) {
          fail('ruleContent.replaceRegex');
        }
        try {
          parser.validate(
            field == 'replaceRegex' ? 'text$rule' : rule as String,
          );
        } on ReadingRuleException {
          fail('${entry.key}.$field');
        }
      }
    }
    final source = ReadingSource._(id ?? url, version, Map.unmodifiable(data));
    source.buildSearchRequest('验证关键词测试样本长度足够');
    for (final stage in ['detail', 'toc', 'content']) {
      source.buildStageRequest(
        stage,
        url,
        values: const {
          'bookUrl': 'https://example.com/book',
          'chapterUrl': 'https://example.com/chapter',
          'page': '1',
        },
      );
    }
    return source;
  }

  factory ReadingSource.fromRow(Map<String, dynamic> row) =>
      ReadingSource.fromDefinition(
        Map<String, dynamic>.from(row['definition'] as Map),
        id: row['id'] as String?,
        version: (row['version'] as num?)?.toInt() ?? 1,
      );

  Map<String, dynamic> rules(String key) {
    final value = definition[key];
    return Map<String, dynamic>.from(
      value is String ? jsonDecode(value) as Map : value as Map,
    );
  }

  Map<String, dynamic> toImportRow() => {
    'source_url': sourceUrl,
    'name': name,
    'group_name': group,
    'definition': definition,
    'enabled': false,
    'sort_order': 0,
  };

  ReadingRequest buildSearchRequest(String keyword, {int page = 1}) {
    if (keyword.runes.length < searchMinLength) {
      throw ReadingRuleException('此书源至少需要 $searchMinLength 个字符的关键词');
    }
    var template = definition['searchUrl'] as String;
    final start = template.indexOf(RegExp(r',\s*\{'));
    final options = <String, dynamic>{};
    if (start >= 0) {
      try {
        options.addAll(_literalObject(template.substring(start + 1)));
      } catch (_) {
        throw const FormatException('searchUrl 请求选项必须是字面量对象');
      }
      template = template.substring(0, start);
    }
    if (options.keys.any(
      (k) => !{
        'method',
        'body',
        'headers',
        'charset',
        'webView',
        'waitSelector',
      }.contains(k),
    )) {
      throw const FormatException('searchUrl 包含不支持的请求选项');
    }
    final charset = options['charset']?.toString().toLowerCase() ?? 'utf-8';
    if (options['webView'] != null && options['webView'] is! bool) {
      throw const FormatException('webView 必须是布尔值');
    }
    _validateWaitSelector(options);
    if (!{'utf-8', 'utf8', 'gbk', 'gb2312'}.contains(charset)) {
      throw const FormatException('请求编码不支持');
    }
    final encodedKey = (charset == 'gbk' || charset == 'gb2312')
        ? gbk
              .encode(keyword)
              .map(
                (byte) =>
                    byte < 128 &&
                        ((byte >= 48 && byte <= 57) ||
                            (byte >= 65 && byte <= 90) ||
                            (byte >= 97 && byte <= 122))
                    ? String.fromCharCode(byte)
                    : '%${byte.toRadixString(16).padLeft(2, '0').toUpperCase()}',
              )
              .join()
        : Uri.encodeQueryComponent(keyword);
    String substitute(String value) => value
        .replaceAll('{{key}}', encodedKey)
        .replaceAll('{{page}}', page.toString());
    template = substitute(template);
    for (final key in ['body']) {
      if (options[key] is String) {
        options[key] = substitute(options[key] as String);
      }
    }
    if (RegExp(
      r'\{\{|<js>|@js:|java\.',
      caseSensitive: false,
    ).hasMatch('$template${options['body'] ?? ''}')) {
      throw const FormatException('searchUrl 包含不支持的表达式');
    }
    final method = (options['method'] ?? 'GET').toString().toUpperCase();
    if (!{'GET', 'POST'}.contains(method) ||
        (options['body'] != null && options['body'] is! String)) {
      throw const FormatException('请求方法或正文格式不支持');
    }
    final url = Uri.parse(sourceUrl).resolve(template);
    validateHttpUrl(url.toString());
    final headers = {
      ..._headers(definition['header']),
      ..._headers(options['headers']),
    };
    if (method == 'POST') {
      headers.putIfAbsent(
        'Content-Type',
        () =>
            'application/x-www-form-urlencoded; charset=${charset == 'utf8' ? 'utf-8' : charset}',
      );
    }
    return ReadingRequest(
      url,
      method: method,
      body: options['body'] as String?,
      headers: headers,
      charset: charset == 'utf8' ? 'utf-8' : charset,
      useWebView: options['webView'] == true,
      waitSelector: options['waitSelector'] as String?,
    );
  }

  ReadingRequest buildStageRequest(
    String stage,
    String url, {
    Map<String, String> values = const {},
  }) {
    final field = switch (stage) {
      'detail' => 'requestDetail',
      'toc' => 'requestToc',
      'content' => 'requestContent',
      _ => throw const FormatException('阅读请求阶段不支持'),
    };
    validateHttpUrl(url);
    final raw = definition[field];
    if (raw == null || raw == '') {
      return ReadingRequest(Uri.parse(url), headers: headers);
    }
    Map<String, dynamic> options;
    try {
      options = raw is String
          ? _literalObject(raw)
          : Map<String, dynamic>.from(raw as Map);
    } catch (_) {
      throw FormatException('$field 必须是字面量对象');
    }
    if (options.keys.any(
      (key) => !{
        'method',
        'body',
        'headers',
        'charset',
        'webView',
        'waitSelector',
      }.contains(key),
    )) {
      throw FormatException('$field 包含不支持的选项');
    }
    final method = (options['method'] ?? 'GET').toString().toUpperCase();
    if (options['webView'] != null && options['webView'] is! bool) {
      throw FormatException('$field webView 必须是布尔值');
    }
    _validateWaitSelector(options);
    final charset = (options['charset'] ?? 'utf-8').toString().toLowerCase();
    if (!{'GET', 'POST'}.contains(method) ||
        !{'utf-8', 'utf8', 'gbk', 'gb2312'}.contains(charset) ||
        (options['body'] != null && options['body'] is! String)) {
      throw FormatException('$field 请求方法、正文或编码不支持');
    }
    var body = options['body'] as String?;
    if (body != null) {
      body = body.replaceAllMapped(RegExp(r'\{\{([^{}]+)\}\}'), (match) {
        final key = match[1]!;
        if (!{'bookUrl', 'chapterUrl', 'page'}.contains(key) ||
            !values.containsKey(key)) {
          throw FormatException('$field 包含不支持的模板变量');
        }
        return Uri.encodeQueryComponent(values[key]!);
      });
      if (body.contains(
        RegExp(r'\{\{|\}\}|<js>|@js:|java\.', caseSensitive: false),
      )) {
        throw FormatException('$field 包含不支持的表达式');
      }
    }
    final requestHeaders = {...headers, ..._headers(options['headers'])};
    if (method == 'POST') {
      requestHeaders.putIfAbsent(
        'Content-Type',
        () =>
            'application/x-www-form-urlencoded; charset=${charset == 'utf8' ? 'utf-8' : charset}',
      );
    }
    return ReadingRequest(
      Uri.parse(url),
      method: method,
      body: body,
      headers: requestHeaders,
      charset: charset == 'utf8' ? 'utf-8' : charset,
      useWebView: options['webView'] == true,
      waitSelector: options['waitSelector'] as String?,
    );
  }

  static void _validateWaitSelector(Map<String, dynamic> options) {
    final selector = options['waitSelector'];
    if (selector != null &&
        (options['webView'] != true ||
            selector is! String ||
            selector.isEmpty ||
            selector.length > 160 ||
            selector.contains(RegExp(r'[\r\n]')))) {
      throw const FormatException('waitSelector 仅支持网页请求中的简短 CSS 选择器');
    }
  }

  static Map<String, dynamic> _literalObject(String value) {
    try {
      return Map<String, dynamic>.from(jsonDecode(value) as Map);
    } catch (_) {
      final output = StringBuffer();
      var quoted = false;
      for (var i = 0; i < value.length; i++) {
        final char = value[i];
        if (!quoted && char == "'") {
          quoted = true;
          output.write('"');
        } else if (quoted && char == r'\' && i + 1 < value.length) {
          final next = value[++i];
          if (next == "'") {
            output.write("'");
          } else {
            output.write('\\$next');
          }
        } else if (quoted && char == '"') {
          output.write(r'\"');
        } else if (quoted && char == "'") {
          quoted = false;
          output.write('"');
        } else {
          output.write(char);
        }
      }
      if (quoted) throw const FormatException('请求选项引号未闭合');
      return Map<String, dynamic>.from(jsonDecode(output.toString()) as Map);
    }
  }

  Map<String, String> get headers => _headers(definition['header']);

  static Map<String, String> _headers(Object? raw) {
    if (raw == null || raw == '') return {};
    Object? value = raw;
    if (value is String) {
      try {
        value = jsonDecode(value);
      } catch (_) {
        throw const FormatException('header 必须是标准 JSON');
      }
    }
    if (value is! Map) throw const FormatException('header 必须是对象');
    final result = <String, String>{};
    for (final entry in value.entries) {
      if (entry.key is! String ||
          entry.value is! String ||
          !{
            'user-agent',
            'referer',
            'accept',
            'accept-language',
            'content-type',
          }.contains(entry.key.toString().toLowerCase()) ||
          entry.value.toString().contains(RegExp(r'[\r\n]'))) {
        throw const FormatException('header 包含敏感或不支持的字段');
      }
      result[entry.key as String] = entry.value as String;
    }
    return result;
  }

  static void validateHttpUrl(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null ||
        !{'https', 'http'}.contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      throw const FormatException('书源地址必须是无凭据的 HTTP(S) 地址');
    }
    if (uri.queryParameters.keys.any(
      (k) => RegExp(
        r'token|secret|password|api.?key|authorization|cookie',
        caseSensitive: false,
      ).hasMatch(k),
    )) {
      throw const FormatException('书源地址包含敏感参数');
    }
  }
}
