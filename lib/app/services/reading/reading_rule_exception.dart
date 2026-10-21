/// 只包含固定诊断信息，不把第三方响应或规则中的凭据写入错误消息。
class ReadingRuleException implements Exception {
  const ReadingRuleException(this.message);
  final String message;
  @override
  String toString() => message;
}
