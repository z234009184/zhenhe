import 'reading_rule_exception.dart';
import 'reading_script_policy.dart';

export 'reading_script_policy.dart';

String evaluateReadingScript(
  String script, {
  required Object? result,
  Map<String, Object?> book = const {},
  Map<String, Object?> chapter = const {},
  int page = 1,
  String baseUrl = '',
}) {
  validateReadingScript(script);
  throw const ReadingRuleException('当前运行环境未提供脚本能力');
}
