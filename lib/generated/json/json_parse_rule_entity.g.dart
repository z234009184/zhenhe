import 'package:zhenhe/generated/json/base/json_convert_content.dart';
import 'package:zhenhe/app/data/json_parse_rule_entity.dart';

JsonParseRuleEntity $JsonParseRuleEntityFromJson(Map<String, dynamic> json) {
  final JsonParseRuleEntity jsonParseRuleEntity = JsonParseRuleEntity();
  final String? parseUrl = jsonConvert.convert<String>(json['parse_url']);
  if (parseUrl != null) {
    jsonParseRuleEntity.parseUrl = parseUrl;
  }
  final String? code = jsonConvert.convert<String>(json['code']);
  if (code != null) {
    jsonParseRuleEntity.code = code;
  }
  final int? codeSuc = jsonConvert.convert<int>(json['codeSuc']);
  if (codeSuc != null) {
    jsonParseRuleEntity.codeSuc = codeSuc;
  }
  final String? url = jsonConvert.convert<String>(json['url']);
  if (url != null) {
    jsonParseRuleEntity.url = url;
  }
  final String? jxUrl = jsonConvert.convert<String>(json['jx_url']);
  if (jxUrl != null) {
    jsonParseRuleEntity.jxUrl = jxUrl;
  }
  return jsonParseRuleEntity;
}

Map<String, dynamic> $JsonParseRuleEntityToJson(JsonParseRuleEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['parse_url'] = entity.parseUrl;
  data['code'] = entity.code;
  data['codeSuc'] = entity.codeSuc;
  data['url'] = entity.url;
  data['jx_url'] = entity.jxUrl;
  return data;
}

extension JsonParseRuleEntityExtension on JsonParseRuleEntity {
  JsonParseRuleEntity copyWith({
    String? parseUrl,
    String? code,
    int? codeSuc,
    String? url,
    String? jxUrl,
  }) {
    return JsonParseRuleEntity()
      ..parseUrl = parseUrl ?? this.parseUrl
      ..code = code ?? this.code
      ..codeSuc = codeSuc ?? this.codeSuc
      ..url = url ?? this.url
      ..jxUrl = jxUrl ?? this.jxUrl;
  }
}