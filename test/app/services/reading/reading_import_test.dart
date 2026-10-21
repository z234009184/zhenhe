import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import '../../../../scripts/import_reading_sources.dart';
import 'reading_source_test.dart' show sourceFixture;

void main() {
  test('单源与数组、重复及非法项报告', () {
    expect(convertReadingSources(sourceFixture()).rows, hasLength(1));
    final result = convertReadingSources([
      sourceFixture(),
      sourceFixture(),
      42,
    ]);
    expect(result.rows, hasLength(1));
    expect(result.duplicates, 1);
    expect(result.errors.single['index'], 3);
    expect(result.rows.single['enabled'], false);
  });

  test('敏感请求头不进入 CSV 或诊断', () {
    final bad = sourceFixture()
      ..['header'] = '{"Authorization":"private-token"}';
    final result = convertReadingSources([bad]);
    expect(result.rows, isEmpty);
    expect(jsonEncode(result.errors), isNot(contains('private-token')));
    expect(result.csv, isNot(contains('private-token')));
  });

  test('CSV 中的双引号和中文正确转义，原 JSON 字段保留', () {
    final fixture = sourceFixture()..['bookSourceName'] = '书源,"甲"';
    final result = convertReadingSources(fixture);
    expect(result.csv, contains('"书源,""甲"""'));
    expect(result.rows.single['definition'], fixture);
  });

  test('适配定义保留安全原始定义，拒绝凭据原定义', () {
    final original = sourceFixture()..['bookSourceName'] = '原始';
    final adapted = sourceFixture()..['bookSourceName'] = '适配';
    final result = convertReadingSources({
      'original_definition': original,
      'definition': adapted,
    });
    expect(result.rows.single['original_definition'], original);
    expect(result.rows.single['definition'], adapted);
    expect(result.csv, contains('original_definition'));
    final bad = {...original, 'header': "{'cookie':'session=private-token'}"};
    final rejected = convertReadingSources({
      'original_definition': bad,
      'definition': adapted,
    });
    expect(rejected.rows, isEmpty);
    expect(jsonEncode(rejected.errors), isNot(contains('private-token')));
    final adaptedWithSecret = sourceFixture()
      ..['privateApiKey'] = 'private-token';
    final rejectedAdapted = convertReadingSources(adaptedWithSecret);
    expect(rejectedAdapted.rows, isEmpty);
    expect(
      jsonEncode(rejectedAdapted.errors),
      isNot(contains('private-token')),
    );
    expect(
      convertReadingSources(sourceFixture()..['enabledCookieJar'] = false).rows,
      hasLength(1),
    );
  });
}
