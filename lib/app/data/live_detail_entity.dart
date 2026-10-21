import 'dart:convert';
import 'package:danbo/generated/json/base/json_field.dart';
import 'package:danbo/generated/json/live_detail_entity.g.dart';

@JsonSerializable()
class LiveDetailEntity {
  late String name;
  late String url;
  late String url2;

  LiveDetailEntity({this.name = '', this.url = '', this.url2 = ''});

  factory LiveDetailEntity.fromJson(Map<String, dynamic> json) =>
      $LiveDetailEntityFromJson(json);

  Map<String, dynamic> toJson() => $LiveDetailEntityToJson(this);

  @override
  String toString() {
    return jsonEncode(this);
  }
}
