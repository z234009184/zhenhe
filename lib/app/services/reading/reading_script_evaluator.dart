import 'dart:convert';
import 'dart:io';

import 'package:jsf/jsf.dart';

import 'reading_rule_exception.dart';
import 'reading_script_policy.dart';

export 'reading_script_policy.dart';

/// 每次调用创建独立 QuickJS 实例；产品路径只在阅读解析 isolate 中调用。
/// 不注册 Dart 函数、模块或平台对象，因此脚本不能取得网络及身份能力。
String evaluateReadingScript(
  String script, {
  required Object? result,
  Map<String, Object?> book = const {},
  Map<String, Object?> chapter = const {},
  int page = 1,
  String baseUrl = '',
}) {
  validateReadingScript(script);
  if (!Platform.isMacOS) {
    throw const ReadingRuleException('当前平台的脚本能力尚未验证');
  }
  final context = jsonEncode({
    'result': result,
    'book': book,
    'chapter': chapter,
    'page': page,
    'baseUrl': baseUrl,
  });
  if (context.length > 256 * 1024) {
    throw const ReadingRuleException('脚本上下文过大');
  }
  JsRuntime? runtime;
  try {
    runtime = JsRuntime(
      options: const JsRuntimeOptions(
        memoryLimitBytes: 16 * 1024 * 1024,
        maxStackSizeBytes: 256 * 1024,
        timeout: Duration(milliseconds: 500),
      ),
    );
    runtime.eval('''
      const __reading = $context;
      const result = __reading.result;
      const book = __reading.book;
      const chapter = __reading.chapter;
      const page = __reading.page;
      const baseUrl = __reading.baseUrl;
    ''');
    final Object? value = runtime.eval(script);
    final output = switch (value) {
      null => '',
      String text => text,
      num number => number.toString(),
      bool boolean => boolean.toString(),
      _ => jsonEncode(value),
    };
    if (utf8.encode(output).length > 256 * 1024) {
      throw const ReadingRuleException('脚本输出过大');
    }
    return output;
  } on ReadingRuleException {
    rethrow;
  } catch (_) {
    throw const ReadingRuleException('脚本执行失败或超过资源限制');
  } finally {
    runtime?.dispose();
  }
}
