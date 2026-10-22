import 'dart:convert';
import 'package:zhenhe/generated/json/base/json_field.dart';
import 'package:zhenhe/generated/json/movie_info_entity.g.dart';

@JsonSerializable()
class MovieInfoEntity {
  @JSONField(name: "episodes_info")
  String? episodesInfo;
  String? rate;
  String title = '';
  String? url;
  bool? playable;
  String cover = '';
  String? id;
  @JSONField(name: "is_new")
  bool? isNew;

  MovieInfoEntity();

  factory MovieInfoEntity.fromJson(Map<String, dynamic> json) =>
      $MovieInfoEntityFromJson(json);

  Map<String, dynamic> toJson() => $MovieInfoEntityToJson(this);

  @override
  String toString() {
    return jsonEncode(this);
  }
}
