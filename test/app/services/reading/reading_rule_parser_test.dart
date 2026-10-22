import 'package:zhenhe/app/services/reading/reading_rule_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final parser = ReadingRuleParser();
  const html =
      '<ul id="books"><li class="item"><a href="/one">山间来信</a>'
      '<span>作者：林舟</span></li><li class="item"><a href="/two">海边来信</a>'
      '<span>作者：江河</span></li></ul>';

  test('CSS 与 Legado 静态链式选择器保持顺序和相对链接', () {
    final rows = parser.elements(html, 'id.books.0@class.item');
    expect(rows, hasLength(2));
    expect(parser.text(rows.first, 'tag.a.0@text'), '山间来信');
    expect(parser.text(rows.last, 'a@href'), '/two');
    expect(parser.text(rows.first, 'span@text##作者：'), '林舟');
    expect(parser.text(html, '#books li.-1@a@text'), '海边来信');
  });

  test('正文保留段落并去除脚本', () {
    expect(
      parser.text(
        '<div id="c">第一段<br>第二段<p>第三段</p>'
            '<script>secret()</script></div>',
        '#c@text',
      ),
      '第一段\n第二段\n第三段',
    );
  });

  test('基础 JSON 路径支持列表和索引', () {
    const json = '{"data":{"books":[{"title":"甲"},{"title":"乙"}]}}';
    expect(parser.elements(json, r'$.data.books[*]'), hasLength(2));
    expect(parser.text(json, r'$.data.books[1].title'), '乙');
    expect(parser.text(json, r'$.data.books[*].title'), '甲\n乙');
  });

  test('不支持规则不能被当成空结果', () {
    for (final rule in ['@js:result', '{{java.get()}}', 'tag.a[0:2]@text']) {
      expect(
        () => parser.text(html, rule),
        throwsA(isA<ReadingRuleException>()),
      );
    }
  });

  test('XPath 从 HTML 列表节点提取属性和正文', () {
    const page =
        '<section><a href="/a"><b>甲</b></a>'
        '<a href="/b"><b>乙</b></a></section>';
    final links = parser.elements(page, '//section/a');
    expect(links, hasLength(2));
    expect(parser.text(links.last, './@href'), '/b');
    expect(parser.text(page, '//section/a[1]/b/text()'), '甲');
  });

  test('JSONPath 支持递归字段和过滤，保留列表顺序', () {
    const data =
        '{"books":[{"title":"甲","score":1},'
        '{"title":"乙","score":2}],"other":{"title":"丙"}}';
    expect(parser.text(data, r'$..title'), '甲\n乙\n丙');
    expect(parser.text(data, r'$.books[?@.score>1].title'), '乙');
  });

  test('静态模板插入规则结果，但拒绝脚本和不闭合表达式', () {
    const page = '<h1>山间来信</h1><span class="author">林舟</span>';
    expect(
      parser.text(page, '《{{h1@text}}》 · {{.author@text}}'),
      '《山间来信》 · 林舟',
    );
    for (final rule in ['{{java.get()}}', '{{h1@text}', '{{@js:1}}']) {
      expect(
        () => parser.text(page, rule),
        throwsA(isA<ReadingRuleException>()),
      );
    }
  });

  test('Default 多类、排除位置、倒序与列表交错', () {
    const page =
        '<ul><li class="novel hot">甲</li>'
        '<li class="novel hot">乙</li><li class="novel hot">丙</li>'
        '<li class="side">旁一</li><li class="side">旁二</li></ul>';
    expect(parser.elements(page, 'class.novel hot'), hasLength(3));
    expect(parser.elements(page, 'class.novel hot!0'), hasLength(2));
    expect(parser.text(page, 'class.novel hot.-1@text'), '丙');
    expect(
      parser
          .elements(page, '-class.novel hot')
          .map((node) => parser.text(node, '@text')),
      ['丙', '乙', '甲'],
    );
    expect(
      parser
          .elements(page, 'class.novel hot%%class.side')
          .map((node) => parser.text(node, '@text')),
      ['甲', '旁一', '乙', '旁二', '丙'],
    );
  });

  test('列表正则按匹配顺序提供捕获组并限制空匹配', () {
    final rows = parser.elements(
      '<a href="/a">甲</a><a href="/b">乙</a>',
      r'@regex:<a href="([^"]+)">([^<]+)</a>',
    );
    expect(rows, hasLength(2));
    expect(parser.text(rows.first, r'$[1]'), '/a');
    expect(parser.text(rows.last, r'$[2]'), '乙');
    expect(
      () => parser.elements('abc', '@regex:.*?'),
      throwsA(isA<ReadingRuleException>()),
    );
  });

  test('无匹配为空，非法 CSS 明确失败', () {
    expect(parser.text(html, '.missing@text'), '');
    expect(
      () => parser.text(html, '[broken@text'),
      throwsA(isA<ReadingRuleException>()),
    );
  });

  test('正则捕获组替换', () {
    expect(parser.text('<p>章节 12</p>', r'p@text##章节 (\d+)##第$1章'), '第12章');
  });

  test('当前节点属性、contains 和 HTML 不改变规则含义', () {
    final nodes = parser.elements(
      '<a href="/book">在线阅读全文</a>',
      'a:contains(在线阅读)',
    );
    expect(parser.text(nodes.single, '@href'), '/book');
    expect(
      parser.text('<div><p>甲</p><p>乙</p></div>', 'div@html'),
      '<p>甲</p><p>乙</p>',
    );
  });

  test('组合位置过滤、兄弟选择器与合并回退保序', () {
    const page =
        '<div id="list"><dt>前言</dt><dd><a href="/old">旧章</a></dd>'
        '<dt>正文</dt><dd><a href="/one">第一章</a></dd>'
        '<dd><a href="/two">第二章</a></dd></div>'
        '<ul><li><a>甲</a></li><li>空</li><li><a>乙</a></li></ul>';
    expect(parser.elements(page, '#list dt:contains(正文) ~ dd a'), hasLength(2));
    expect(parser.text(page, '#list dt:contains(正文) + dd a@text'), '第一章');
    expect(parser.elements(page, 'li:has(a):eq(1)'), hasLength(1));
    expect(parser.elements(page, 'li:has(> a):eq(1)'), hasLength(1));
    expect(
      parser.elements(page, 'li:has(a), #list dt:contains(正文)'),
      hasLength(3),
    );
    expect(parser.text(page, '.missing@text||li:has(a):eq(0) a@text'), '甲');
    expect(
      parser.text(page, 'li:has(a):eq(0) a@text&&li:has(a):eq(1) a@text'),
      '甲\n乙',
    );
  });

  test('运算符在引号和正则中不拆分，列表合并去重', () {
    const page = '<div data-label="A||B"><a href="/one">甲</a></div>';
    expect(parser.text(page, '[data-label="A||B"] a@text'), '甲');
    expect(parser.text(page, r'a@text##甲\|\|乙##新'), '甲');
    expect(parser.elements(page, 'a&&a'), hasLength(1));
    expect(
      () => parser.text(page, 'a&&'),
      throwsA(isA<ReadingRuleException>()),
    );
  });

  test('onclick 只作静态属性和正则提取，不执行页面脚本', () {
    const page =
        '''<div onclick="window.open('/novel/42.html', '_blank')"><h3>书名</h3></div>''';
    final rows = parser.elements(page, 'div:has(h3)');
    expect(
      parser.text(
        rows.single,
        r'''@onclick##window\.open\(['"]([^'"]+)['"].*##$1''',
      ),
      '/novel/42.html',
    );
  });
}
