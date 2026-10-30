import 'package:zhenhe/app/data/reading/reading_source.dart';
import 'package:zhenhe/app/services/reading/reading_rule_parser.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> sourceFixture() => {
  'bookSourceName': '测试书源',
  'bookSourceUrl': 'https://books.example',
  'bookSourceType': 0,
  'searchUrl': '/search?q={{key}}&page={{page}}',
  'ruleSearch': {'bookList': '.book', 'name': 'h2@text', 'bookUrl': 'a@href'},
  'ruleBookInfo': {'name': 'h1@text', 'tocUrl': 'a.toc@href'},
  'ruleToc': {
    'chapterList': '.chapters a',
    'chapterName': 'text',
    'chapterUrl': 'href',
  },
  'ruleContent': {'content': '#content@text'},
};

void main() {
  test('原始 JSON 往返和模板替换', () {
    final raw = sourceFixture()..['customMetadata'] = '保留';
    final source = ReadingSource.fromDefinition(raw);
    expect(source.definition, raw);
    expect(source.buildSearchRequest('山 & 海', page: 2).url.queryParameters, {
      'q': '山 & 海',
      'page': '2',
    });
    expect(ReadingSource.fromRow(source.toImportRow()).name, '测试书源');
    expect(source.toImportRow()['enabled'], false);
  });

  test('POST 参数与请求头', () {
    final raw = sourceFixture()
      ..['searchUrl'] = '/search,{"method":"POST","body":"q={{key}}"}'
      ..['header'] = '{"User-Agent":"Zhenhe"}';
    final request = ReadingSource.fromDefinition(raw).buildSearchRequest('甲&乙');
    expect(request.method, 'POST');
    expect(Uri.splitQueryString(request.body!)['q'], '甲&乙');
    expect(request.headers['User-Agent'], 'Zhenhe');
  });

  test('GBK 中文参数和单引号字面量配置', () {
    final raw = sourceFixture()
      ..['searchUrl'] =
          "/search,{'charset':'gb2312','method':'POST','body':'q={{key}}'}"
      ..['searchIntervalMs'] = 120000;
    final source = ReadingSource.fromDefinition(raw);
    final request = source.buildSearchRequest('西游记');
    expect(source.searchIntervalMs, 120000);
    expect(request.charset, 'gb2312');
    expect(request.body, 'q=%CE%F7%D3%CE%BC%C7');
    expect(request.bodyBytes, 'q=%CE%F7%D3%CE%BC%C7'.codeUnits);
  });

  test('来源最短关键词明确提示且不消耗网络请求', () {
    final source = ReadingSource.fromDefinition(
      sourceFixture()..['searchMinLength'] = 10,
    );
    expect(
      () => source.buildSearchRequest('三体'),
      throwsA(isA<ReadingRuleException>()),
    );
  });

  test('单引号配置仍拒绝脚本和非字面量', () {
    for (final config in [
      "/search,{'method':run()}",
      "/search,{'method':'GET'+'POST'}",
      "/search,{'headers':{'Cookie':'secret'}}",
    ]) {
      expect(
        () => ReadingSource.fromDefinition(
          sourceFixture()..['searchUrl'] = config,
        ),
        throwsA(isA<FormatException>()),
      );
    }
  });

  test('拒绝敏感请求头、脚本、登录和非文本源', () {
    final invalid = [
      sourceFixture()..['header'] = '{"Cookie":"secret-value"}',
      sourceFixture()..['jsLib'] = 'secret-value',
      sourceFixture()..['loginUrl'] = '/login',
      sourceFixture()..['bookSourceType'] = 2,
      sourceFixture()..['ruleBookInfo'] = {'name': '@js:java.get()'},
      sourceFixture()..['searchUrl'] = '/search?q={{java.get()}}',
      sourceFixture()..['searchUrl'] = '/search,{"webView":"yes"}',
      sourceFixture()..['bookSourceUrl'] = 'file:///private/file',
    ];
    for (final raw in invalid) {
      expect(
        () => ReadingSource.fromDefinition(raw),
        throwsA(isA<FormatException>()),
      );
      try {
        ReadingSource.fromDefinition(raw);
      } catch (e) {
        expect(e.toString(), isNot(contains('secret-value')));
      }
    }
  });

  test('网页登录必须显式声明策略，CookieJar 和 WebView 各自独立', () {
    final source = ReadingSource.fromDefinition(
      sourceFixture()
        ..['authPolicy'] = 'optional'
        ..['loginUrl'] = 'https://login.books.example/'
        ..['enabledCookieJar'] = true
        ..['authHosts'] = ['sso.books.example']
        ..['authFailure'] = {'urlContains': '/login'}
        ..['searchUrl'] = '/search?q={{key}},{"webView":true}',
    );
    expect(source.authPolicy, 'optional');
    expect(source.allowsAuthHost('sso.books.example'), isTrue);
    expect(source.allowsAuthHost('other.example'), isFalse);
    expect(source.buildSearchRequest('测试').useWebView, isTrue);
    expect(
      source.buildStageRequest('detail', source.sourceUrl).useWebView,
      isFalse,
    );
    expect(source.authFailure['urlContains'], '/login');

    for (final invalid in [
      sourceFixture()..['loginUrl'] = 'https://login.books.example/',
      sourceFixture()
        ..['authPolicy'] = 'required'
        ..['loginUrl'] = 'http://books.example/login'
        ..['enabledCookieJar'] = true,
      sourceFixture()
        ..['authPolicy'] = 'required'
        ..['loginUrl'] = 'https://books.example/login',
      sourceFixture()..['authPolicy'] = 'unknown',
    ]) {
      expect(
        () => ReadingSource.fromDefinition(invalid),
        throwsFormatException,
      );
    }
  });

  test('网页等待选择器必须与 WebView 一起配置', () {
    final valid = ReadingSource.fromDefinition(
      sourceFixture()
        ..['searchUrl'] =
            '/search?q={{key}},{"webView":true,"waitSelector":".book"}',
    );
    expect(valid.buildSearchRequest('测试').waitSelector, '.book');
    for (final config in [
      '/search?q={{key}},{"waitSelector":".book"}',
      '/search?q={{key}},{"webView":true,"waitSelector":"body\\nscript"}',
    ]) {
      expect(
        () => ReadingSource.fromDefinition(
          sourceFixture()..['searchUrl'] = config,
        ),
        throwsFormatException,
      );
    }
  });

  test('接受可验证的 XPath 详情规则', () {
    final source = ReadingSource.fromDefinition(
      sourceFixture()..['ruleBookInfo'] = {'name': '//h1/text()'},
    );
    expect(source.rules('ruleBookInfo')['name'], '//h1/text()');
  });

  test('详情、目录与正文可配置字面量 POST 请求', () {
    final source = ReadingSource.fromDefinition(
      sourceFixture()
        ..['requestContent'] = {
          'method': 'POST',
          'body': 'chapter={{chapterUrl}}&page={{page}}',
          'charset': 'utf-8',
        },
    );
    final request = source.buildStageRequest(
      'content',
      'https://example.com/read',
      values: {'chapterUrl': '/chapter/1', 'page': '2'},
    );
    expect(request.method, 'POST');
    expect(request.body, 'chapter=%2Fchapter%2F1&page=2');
    expect(
      request.headers['Content-Type'],
      contains('application/x-www-form-urlencoded'),
    );
    expect(
      () => ReadingSource.fromDefinition(
        sourceFixture()
          ..['requestDetail'] = {
            'headers': {'Cookie': 'secret-value'},
          },
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('缺少必需规则时拒绝导入', () {
    expect(
      () => ReadingSource.fromDefinition(sourceFixture()..remove('ruleToc')),
      throwsA(isA<FormatException>()),
    );
  });
}
