import 'package:zhenhe/app/services/reading/reading_parse_worker.dart';
import 'package:zhenhe/app/services/reading/reading_rule_parser.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('耗时规则超时并终止 isolate，不阻塞测试事件循环', () async {
    final timer = Stopwatch()..start();
    await expectLater(
      parseReadingPage(
        {
          'body': '${'a' * 100000}!',
          'fields': {'content': r'text##(a+)+$##'},
        },
        CancelToken(),
        timeout: const Duration(milliseconds: 60),
      ),
      throwsA(isA<ReadingRuleException>()),
    );
    expect(timer.elapsed, lessThan(const Duration(seconds: 3)));
  });
  test('取消解析立即释放任务', () async {
    final t = CancelToken();
    final result = parseReadingPage({
      'body': 'a' * 100000,
      'fields': {'content': 'text'},
    }, t);
    final assertion = expectLater(result, throwsA(isA<DioException>()));
    t.cancel();
    await assertion;
  });
}
