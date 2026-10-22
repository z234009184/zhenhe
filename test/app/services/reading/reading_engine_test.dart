import 'dart:convert';
import 'dart:typed_data';

import 'package:zhenhe/app/data/reading/reading_source.dart';
import 'package:zhenhe/app/data/reading/reading_book.dart';
import 'package:zhenhe/app/services/reading/reading_engine.dart';
import 'package:zhenhe/app/services/reading/reading_parse_worker.dart';
import 'package:zhenhe/app/services/reading/reading_rule_parser.dart';
import 'package:zhenhe/app/services/reading/reading_site_session_service.dart';
import 'package:dio/dio.dart';
import 'package:fast_gbk/fast_gbk.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reading_source_test.dart' show sourceFixture;

class _SecretMemory implements ReadingSecretStore {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

class _RateLimitedAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString('请求过于频繁', 429);

  @override
  void close({bool force = false}) {}
}

class _CrossHostRedirectAdapter implements HttpClientAdapter {
  final seen = <RequestOptions>[];
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    seen.add(options);
    if (options.uri.host == 'books.example') {
      return ResponseBody.fromString(
        '',
        302,
        headers: {
          'location': ['https://other.example/result'],
        },
      );
    }
    return ResponseBody.fromString(
      '<div class="book"><h2>山间来信</h2><a href="/book">详情</a></div>',
      200,
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  final pages = {
    '/search': '<div class="book"><h2>山间来信</h2><a href="/book">详情</a></div>',
    '/book': '<h1>山间来信</h1><a class="toc" href="/toc">目录</a>',
    '/toc': '<div class="chapters"><a href="/chapter">第一章</a></div>',
    '/chapter': '<div id="content">这是自编的测试正文。<p>第二段。</p></div>',
  };

  test('required 无会话提示登录，会话只附加到允许域名', () async {
    final raw = sourceFixture();
    raw['authPolicy'] = 'required';
    raw['loginUrl'] = 'https://login.books.example/signin';
    raw['enabledCookieJar'] = true;
    final source = ReadingSource.fromDefinition(raw);
    final site = ReadingSiteSessionService(
      userId: 'u1',
      currentUserId: () => 'u1',
      storage: _SecretMemory(),
    );
    ReadingRequest? captured;
    final engine = ReadingEngine(
      siteSessions: site,
      transport: (request, token) async {
        captured = request;
        return pages['/search']!;
      },
    );
    addTearDown(engine.close);
    await expectLater(
      engine.search(source, '山间', token: CancelToken()),
      throwsA(isA<ReadingSiteLoginRequired>()),
    );
    expect(captured, isNull);
    await site.save(source, [
      const ReadingSiteCookie(
        name: 'sid',
        value: 'private',
        domain: 'books.example',
      ),
    ]);
    await engine.search(source, '山间', token: CancelToken());
    expect(captured!.headers['Cookie'], 'sid=private');
    expect(
      await site.cookieHeader(source, Uri.parse('https://other.example/book')),
      isNull,
    );
    site.invalidate();
  });

  test('required 源可从设备站点会话恢复后继续搜索', () async {
    final raw = sourceFixture()
      ..['authPolicy'] = 'required'
      ..['loginUrl'] = 'https://books.example/login'
      ..['enabledCookieJar'] = true;
    final source = ReadingSource.fromDefinition(raw);
    final site = ReadingSiteSessionService(
      userId: 'u1',
      currentUserId: () => 'u1',
      storage: _SecretMemory(),
    );
    var recoveries = 0;
    ReadingRequest? captured;
    final engine = ReadingEngine(
      siteSessions: site,
      recoverSiteSession: (source) async {
        recoveries++;
        await site.save(source, [
          const ReadingSiteCookie(
            name: 'sid',
            value: 'restored',
            domain: 'books.example',
          ),
        ]);
        return true;
      },
      transport: (request, token) async {
        captured = request;
        return pages['/search']!;
      },
    );
    addTearDown(engine.close);
    final books = await engine.search(source, '山间', token: CancelToken());
    expect(books, hasLength(1));
    expect(recoveries, 1);
    expect(captured?.headers['Cookie'], 'sid=restored');
  });

  test('设备站点会话退出后旧本机快照不能继续授权 required 源', () async {
    final raw = sourceFixture()
      ..['authPolicy'] = 'required'
      ..['loginUrl'] = 'https://books.example/login'
      ..['enabledCookieJar'] = true;
    final source = ReadingSource.fromDefinition(raw);
    final site = ReadingSiteSessionService(
      userId: 'u1',
      currentUserId: () => 'u1',
      storage: _SecretMemory(),
    );
    await site.save(source, [
      const ReadingSiteCookie(
        name: 'sid',
        value: 'stale',
        domain: 'books.example',
      ),
    ]);
    var transportCalls = 0;
    final engine = ReadingEngine(
      siteSessions: site,
      recoverSiteSession: (source) async {
        await site.clear(source);
        return false;
      },
      transport: (_, __) async {
        transportCalls++;
        return pages['/search']!;
      },
    );
    addTearDown(engine.close);
    await expectLater(
      engine.search(source, '山间', token: CancelToken()),
      throwsA(isA<ReadingSiteLoginRequired>()),
    );
    expect(transportCalls, 0);
  });

  test('网页搜索使用网页加载结果并保留取消与规则解析', () async {
    final raw = sourceFixture()
      ..['searchUrl'] =
          '/search?q={{key}},{"webView":true,"waitSelector":".book"}';
    final source = ReadingSource.fromDefinition(raw);
    ReadingRequest? captured;
    final engine = ReadingEngine(
      webPageLoader: (source, request, token) async {
        captured = request;
        return (
          body: pages['/search']!,
          url: 'https://books.example/search?q=mountain',
        );
      },
    );
    addTearDown(engine.close);
    final books = await engine.search(source, '山间', token: CancelToken());
    expect(books, hasLength(1));
    expect(captured?.waitSelector, '.book');
    expect(captured?.useWebView, isTrue);
  });

  test('未配置登录特征时限流页不被误判为登录失败', () async {
    final raw = sourceFixture();
    raw['authPolicy'] = 'optional';
    raw['loginUrl'] = 'https://books.example/login';
    raw['enabledCookieJar'] = true;
    final source = ReadingSource.fromDefinition(raw);
    final engine = ReadingEngine(
      transport: (_, __) async => '<title>Too Many Requests</title>',
    );
    addTearDown(engine.close);
    await expectLater(
      engine.search(source, '山间', token: CancelToken()),
      throwsA(
        isA<ReadingRuleException>().having(
          (e) => e.message,
          'message',
          isNot(contains('登录')),
        ),
      ),
    );
  });

  test('网页请求只允许 HTTPS 与明确的书源域名，结果取消后不发布', () async {
    final raw = sourceFixture();
    raw['searchUrl'] =
        'https://unlisted.example/search?q={{key}},{"webView":true}';
    final source = ReadingSource.fromDefinition(raw);
    var calls = 0;
    final engine = ReadingEngine(
      webPageLoader: (source, request, token) async {
        calls++;
        return (body: pages['/search']!, url: request.url.toString());
      },
    );
    addTearDown(engine.close);
    await expectLater(
      engine.search(source, '山间', token: CancelToken()),
      throwsA(isA<ReadingRuleException>()),
    );
    expect(calls, 0);
  });

  test('HTTP 跨域重定向不会转发书源 Cookie', () async {
    final raw = sourceFixture()
      ..['authPolicy'] = 'optional'
      ..['loginUrl'] = 'https://books.example/login'
      ..['enabledCookieJar'] = true;
    final source = ReadingSource.fromDefinition(raw);
    final site = ReadingSiteSessionService(
      userId: 'u1',
      currentUserId: () => 'u1',
      storage: _SecretMemory(),
    );
    await site.save(source, [
      const ReadingSiteCookie(
        name: 'sid',
        value: 'private',
        domain: 'books.example',
      ),
    ]);
    final adapter = _CrossHostRedirectAdapter();
    final engine = ReadingEngine(siteSessions: site, adapter: adapter);
    addTearDown(engine.close);
    await engine.search(source, '山间', token: CancelToken());
    expect(adapter.seen, hasLength(2));
    expect(adapter.seen.first.headers['Cookie'], 'sid=private');
    expect(adapter.seen.last.headers.containsKey('Cookie'), isFalse);
  });

  test('搜索详情目录正文闭环，保持来源身份', () async {
    final source = ReadingSource.fromDefinition(sourceFixture());
    final engine = ReadingEngine(
      transport: (request, token) async => pages[request.url.path]!,
    );
    addTearDown(engine.close);
    final token = CancelToken();
    final results = await engine.search(source, '山间', token: token);
    final book = await engine.detail(source, results.single, token: token);
    final chapters = await engine.chapters(source, book, token: token);
    expect(book.sourceId, source.id);
    expect(chapters.single.url, 'https://books.example/chapter');
    expect(
      await engine.content(source, chapters.single, token: token),
      '这是自编的测试正文。\n第二段。',
    );
  });

  test('新版模板包裹的书籍链接仍可搜索', () async {
    final raw = sourceFixture();
    (raw['ruleSearch'] as Map)['bookUrl'] = '{{a@href}}';
    final source = ReadingSource.fromDefinition(raw);
    final engine = ReadingEngine(
      transport: (request, token) async => pages[request.url.path]!,
    );
    addTearDown(engine.close);
    final books = await engine.search(source, '山间', token: CancelToken());
    expect(books.single.url, 'https://books.example/book');
  });

  test('目录分页循环不返回不完整的成功结果', () async {
    final raw = sourceFixture();
    (raw['ruleToc'] as Map)['nextTocUrl'] = '.next@href';
    final source = ReadingSource.fromDefinition(raw);
    final engine = ReadingEngine(
      transport: (request, token) async => request.url.path == '/toc'
          ? '${pages['/toc']}<a class="next" href="/toc">下一页</a>'
          : pages[request.url.path]!,
    );
    addTearDown(engine.close);
    final token = CancelToken();
    final results = await engine.search(source, '山间', token: token);
    final book = await engine.detail(source, results.single, token: token);
    await expectLater(
      engine.chapters(source, book, token: token),
      throwsA(isA<ReadingRuleException>()),
    );
  });

  test('请求返回前取消不能发布结果', () async {
    final token = CancelToken();
    final engine = ReadingEngine(
      transport: (request, _) async {
        token.cancel();
        return pages['/search']!;
      },
    );
    addTearDown(engine.close);
    await expectLater(
      engine.search(
        ReadingSource.fromDefinition(sourceFixture()),
        '山间',
        token: token,
      ),
      throwsA(isA<DioException>()),
    );
  });

  test('解析隔离任务保留不支持的宿主调用提示', () async {
    await expectLater(
      parseReadingPage({
        'body': '<p>正文</p>',
        'fields': const {'content': '@js:java.getCookie("x")'},
      }, CancelToken()),
      throwsA(
        isA<ReadingRuleException>().having(
          (error) => error.message,
          'message',
          contains('宿主能力'),
        ),
      ),
    );
  });

  test('无匹配可为空列表，空详情正文明确报错', () async {
    final source = ReadingSource.fromDefinition(sourceFixture());
    final engine = ReadingEngine(transport: (request, token) async => '');
    addTearDown(engine.close);
    expect(await engine.search(source, '没有', token: CancelToken()), isEmpty);
    await expectLater(
      engine.detail(
        source,
        ReadingBook(
          sourceId: source.id,
          url: 'https://books.example/book',
          name: '测试',
        ),
        token: CancelToken(),
      ),
      throwsA(isA<ReadingRuleException>()),
    );
    await expectLater(
      engine.content(
        source,
        const ReadingChapter(name: '测试', url: 'https://books.example/chapter'),
        token: CancelToken(),
      ),
      throwsA(isA<ReadingRuleException>()),
    );
  });

  test('正文分页相对地址合并，循环则失败', () async {
    final raw = sourceFixture();
    (raw['ruleContent'] as Map)['nextContentUrl'] = '.next@href';
    final source = ReadingSource.fromDefinition(raw);
    var loop = false;
    final engine = ReadingEngine(
      transport: (request, token) async {
        if (request.url.path == '/one') {
          return '<div id="content">第一页</div><a class="next" href="two">下一页</a>';
        }
        return '<div id="content">第二页</div>${loop ? '<a class="next" href="one">下一页</a>' : ''}';
      },
    );
    addTearDown(engine.close);
    const chapter = ReadingChapter(
      name: '第一章',
      url: 'https://books.example/one',
    );
    expect(
      await engine.content(source, chapter, token: CancelToken()),
      '第一页\n\n第二页',
    );
    loop = true;
    await expectLater(
      engine.content(source, chapter, token: CancelToken()),
      throwsA(isA<ReadingRuleException>()),
    );
  });

  test('数字章节的分页后不误读下一章', () async {
    final raw = sourceFixture()..['contentNextPageMode'] = 'numeric_suffix';
    (raw['ruleContent'] as Map)['nextContentUrl'] = '.next@href';
    final source = ReadingSource.fromDefinition(raw);
    final engine = ReadingEngine(
      transport: (request, token) async => switch (request.url.path) {
        '/book/123.html' =>
          '<div id="content">第一页</div><a class="next" href="123_2.html">下一页</a>',
        '/book/123_2.html' =>
          '<div id="content">第二页</div><a class="next" href="124.html">下一章</a>',
        _ => throw StateError('不应请求下一章'),
      },
    );
    addTearDown(engine.close);
    expect(
      await engine.content(
        source,
        const ReadingChapter(
          name: '本章',
          url: 'https://books.example/book/123.html',
        ),
        token: CancelToken(),
      ),
      '第一页\n\n第二页',
    );
  });

  test('数字章节也支持短横线续页且不误读下一章', () async {
    final raw = sourceFixture()..['contentNextPageMode'] = 'numeric_suffix';
    (raw['ruleContent'] as Map)['nextContentUrl'] = '.next@href';
    final source = ReadingSource.fromDefinition(raw);
    final engine = ReadingEngine(
      transport: (request, token) async => switch (request.url.path) {
        '/book/123.html' =>
          '<div id="content">第一页</div><a class="next" href="123-2.html">下一页</a>',
        '/book/123-2.html' =>
          '<div id="content">第二页</div><a class="next" href="124.html">下一章</a>',
        _ => throw StateError('不应请求下一章'),
      },
    );
    addTearDown(engine.close);
    expect(
      await engine.content(
        source,
        const ReadingChapter(
          name: '本章',
          url: 'https://books.example/book/123.html',
        ),
        token: CancelToken(),
      ),
      '第一页\n\n第二页',
    );
  });

  test('响应编码优先响应头再使用页面声明，未知或错误编码报错', () {
    final gbkPage = gbk.encode('<meta charset="gbk"><h1>西游记</h1>');
    expect(decodeReadingResponse(gbkPage), contains('西游记'));
    expect(
      decodeReadingResponse(gbkPage, contentType: 'text/html; charset=GB2312'),
      contains('西游记'),
    );
    expect(
      () => decodeReadingResponse(
        gbkPage,
        contentType: 'text/html; charset=utf-8',
      ),
      throwsA(isA<ReadingRuleException>()),
    );
    expect(
      () => decodeReadingResponse(
        utf8.encode('中文'),
        contentType: 'text/html; charset=iso-8859-1',
      ),
      throwsA(isA<ReadingRuleException>()),
    );
  });

  test('限流与占位页不能当成空搜索结果', () async {
    final source = ReadingSource.fromDefinition(sourceFixture());
    for (final page in ['<title>Redirecting</title>', '请求过于频繁，请稍后再试']) {
      final engine = ReadingEngine(transport: (_, _) async => page);
      await expectLater(
        engine.search(source, '山间', token: CancelToken()),
        throwsA(isA<ReadingRuleException>()),
      );
      engine.close();
    }
  });

  test('HTTP 429 明确提示限流', () async {
    final engine = ReadingEngine(adapter: _RateLimitedAdapter());
    addTearDown(engine.close);
    await expectLater(
      engine.search(
        ReadingSource.fromDefinition(sourceFixture()),
        '山间',
        token: CancelToken(),
      ),
      throwsA(
        isA<ReadingRuleException>().having(
          (error) => error.message,
          'message',
          contains('过于频繁'),
        ),
      ),
    );
  });

  test('搜索间隔等待可以取消且不会发出第二次请求', () async {
    final source = ReadingSource.fromDefinition(
      sourceFixture()..['searchIntervalMs'] = 1000,
    );
    var calls = 0;
    final engine = ReadingEngine(
      transport: (_, _) async {
        calls++;
        return pages['/search']!;
      },
    );
    addTearDown(engine.close);
    await engine.search(source, '山间', token: CancelToken());
    final token = CancelToken();
    final pending = engine.search(source, '海边', token: token);
    token.cancel();
    await expectLater(pending, throwsA(isA<DioException>()));
    expect(calls, 1);
  });

  test('同源并发搜索按间隔依次发出', () async {
    final source = ReadingSource.fromDefinition(
      sourceFixture()..['searchIntervalMs'] = 100,
    );
    final sentAt = <DateTime>[];
    final engine = ReadingEngine(
      transport: (_, _) async {
        sentAt.add(DateTime.now());
        return pages['/search']!;
      },
    );
    addTearDown(engine.close);
    await Future.wait([
      engine.search(source, '山间', token: CancelToken()),
      engine.search(source, '海边', token: CancelToken()),
    ]);
    expect(sentAt, hasLength(2));
    expect(
      sentAt.last.difference(sentAt.first).inMilliseconds,
      greaterThanOrEqualTo(90),
    );
  });
}
