import 'reading_rule_exception.dart';

void validateReadingScript(String script) {
  if (script.isEmpty ||
      script.length > 4096 ||
      RegExp(
        r'\bjava\.|\bfetch\s*\(|\bXMLHttpRequest\b|\bimport\s*\(',
        caseSensitive: false,
      ).hasMatch(script)) {
    throw const ReadingRuleException('脚本包含未开放的宿主能力或长度超限');
  }
}
