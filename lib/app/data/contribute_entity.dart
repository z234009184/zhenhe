import 'package:zhenhe/generated/json/base/json_field.dart';
import 'dart:convert';
import '../../generated/json/contribute_entity.g.dart';

@JsonSerializable()
class ContributeEntity
{
	late int id = 0;
	late String url = '';
	@JSONField(name: "wechat_url")
	late String wechatUrl = '';

	ContributeEntity();

	factory ContributeEntity.fromJson(Map<String, dynamic> json) => $ContributeEntityFromJson(json);

	Map<String, dynamic> toJson() => $ContributeEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}