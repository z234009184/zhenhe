import 'package:zhenhe/app/services/reading/reading_rule_parser.dart';
import 'package:zhenhe/app/services/reading/reading_parse_worker.dart';
import 'package:zhenhe/app/services/reading/reading_script_evaluator.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  test('只读取传入上下文并返回有限文本', () {
    expect(
      evaluateReadingScript(
        'result + " · " + book.name + " · " + page',
        result: '正文',
        book: const {'name': '山间来信'},
        page: 2,
      ),
      '正文 · 山间来信 · 2',
    );
  });

  test('未注入的宿主 API 不可用', () {
    expect(
      () => evaluateReadingScript('java.getCookie("x")', result: ''),
      throwsA(isA<ReadingRuleException>()),
    );
  });

  test('死循环有运行时上限', () {
    expect(
      () => evaluateReadingScript('while (true) {}', result: ''),
      throwsA(isA<ReadingRuleException>()),
    );
  });

  test('脚本内存和输出均有限额', () {
    expect(
      () => evaluateReadingScript('new Array(100000000).fill(1)', result: ''),
      throwsA(isA<ReadingRuleException>()),
    );
    expect(
      () => evaluateReadingScript('"x".repeat(300000)', result: ''),
      throwsA(isA<ReadingRuleException>()),
    );
  });

  test('阅读解析 isolate 使用脚本并传递上下文', () async {
    final parsed = await parseReadingPage({
      'body': '正文',
      'book': const {'name': '山间来信'},
      'chapter': const {'name': '第一章'},
      'page': 3,
      'fields': const {
        'content': '@js:book.name + chapter.name + page + result',
      },
    }, CancelToken());
    expect((parsed['rows'] as List).first['content'], '山间来信第一章3正文');
  });
}
