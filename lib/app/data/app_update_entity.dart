import 'dart:convert';
import 'package:danbo/generated/json/base/json_field.dart';
import 'package:danbo/generated/json/app_update_entity.g.dart';

@JsonSerializable()
class AppUpdateEntity {

	late bool requireUpdate;
	late bool isForce;
	late String title;
	late String newVersion;
	late String content;
	late String url;
  
  AppUpdateEntity();

  factory AppUpdateEntity.fromJson(Map<String, dynamic> json) => $AppUpdateEntityFromJson(json);

  Map<String, dynamic> toJson() => $AppUpdateEntityToJson(this);

  @override
  String toString() {
    return jsonEncode(this);
  }
}