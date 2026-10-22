import 'package:zhenhe/generated/json/base/json_field.dart';
import 'package:zhenhe/generated/json/json_parse_rule_entity.g.dart';
import 'dart:convert';
export 'package:zhenhe/generated/json/json_parse_rule_entity.g.dart';

@JsonSerializable()
class JsonParseRuleEntity {
	@JSONField(name: "parse_url")
	String? parseUrl;
	String? code;
	int? codeSuc;
	String? url;
	@JSONField(name: "jx_url")
	String? jxUrl;

	JsonParseRuleEntity();

	factory JsonParseRuleEntity.fromJson(Map<String, dynamic> json) => $JsonParseRuleEntityFromJson(json);

	Map<String, dynamic> toJson() => $JsonParseRuleEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}