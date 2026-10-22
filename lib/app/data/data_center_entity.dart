import 'package:zhenhe/generated/json/base/json_field.dart';
import 'package:zhenhe/generated/json/data_center_entity.g.dart';
import 'dart:convert';
export 'package:zhenhe/generated/json/data_center_entity.g.dart';

@JsonSerializable()
class DataCenterEntity {
	late int accounts = 0;
	late int cost = 0;
	late int income = 0;
	@JSONField(name: "movie_count")
	late String movieCount = '';
	@JSONField(name: "resource_count")
	late int resourceCount = 0;
	@JSONField(name: "wechat_count")
	late int wechatCount = 0;

	DataCenterEntity();

	factory DataCenterEntity.fromJson(Map<String, dynamic> json) => $DataCenterEntityFromJson(json);

	Map<String, dynamic> toJson() => $DataCenterEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}