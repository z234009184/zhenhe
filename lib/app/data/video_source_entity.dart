import 'dart:convert';
import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/generated/json/base/json_field.dart';
import 'package:zhenhe/generated/json/video_source_entity.g.dart';

@JsonSerializable()
class VideoSourceEntity {
  String name = '';
  String url = '';
  String jx_url = '';
  String danmakuApiUrl = '';
  String? json_parse;
  int flag = -1;
  @JSONField(name: "vip_only")
  bool vipOnly = false;
  String searchName = '';
  List<MovieDetailEntity> searchResult = [];
  bool available = false;
  String uid = '';
  int customScrollIndex = 0;
  int resultCount = 0;

  VideoSourceEntity({
    this.uid = '',
    this.name = '',
    this.url = '',
    this.flag = -1,
  });

  factory VideoSourceEntity.fromJson(Map<String, dynamic> json) =>
      $VideoSourceEntityFromJson(json);

  Map<String, dynamic> toJson() => $VideoSourceEntityToJson(this);

  @override
  String toString() {
    return jsonEncode(this);
  }
}
