import 'package:zhenhe/generated/json/base/json_convert_content.dart';
import 'package:zhenhe/app/data/video_source_entity.dart';
import 'package:zhenhe/app/data/movie_detail_entity.dart';

VideoSourceEntity $VideoSourceEntityFromJson(Map<String, dynamic> json) {
  final VideoSourceEntity videoSourceEntity = VideoSourceEntity();
  final String? name = jsonConvert.convert<String>(json['name']);
  if (name != null) {
    videoSourceEntity.name = name;
  }
  final String? url = jsonConvert.convert<String>(json['url']);
  if (url != null) {
    videoSourceEntity.url = url;
  }
  final String? jx_url = jsonConvert.convert<String>(json['jx_url']);
  if (jx_url != null) {
    videoSourceEntity.jx_url = jx_url;
  }
  final String? danmakuApiUrl =
      jsonConvert.convert<String>(json['danmaku_api_url']) ??
      jsonConvert.convert<String>(json['danmakuApiUrl']);
  if (danmakuApiUrl != null) {
    videoSourceEntity.danmakuApiUrl = danmakuApiUrl;
  }
  final String? json_parse = jsonConvert.convert<String>(json['json_parse']);
  if (json_parse != null) {
    videoSourceEntity.json_parse = json_parse;
  }
  final int? flag = jsonConvert.convert<int>(json['flag']);
  if (flag != null) {
    videoSourceEntity.flag = flag;
  }
  final bool? vipOnly = jsonConvert.convert<bool>(json['vip_only']);
  if (vipOnly != null) {
    videoSourceEntity.vipOnly = vipOnly;
  }
  final String? searchName = jsonConvert.convert<String>(json['searchName']);
  if (searchName != null) {
    videoSourceEntity.searchName = searchName;
  }
  final List<MovieDetailEntity>? searchResult =
      (json['searchResult'] as List<dynamic>?)
          ?.map(
            (e) =>
                jsonConvert.convert<MovieDetailEntity>(e) as MovieDetailEntity,
          )
          .toList();
  if (searchResult != null) {
    videoSourceEntity.searchResult = searchResult;
  }
  final bool? available = jsonConvert.convert<bool>(json['available']);
  if (available != null) {
    videoSourceEntity.available = available;
  }
  final String? uid = jsonConvert.convert<String>(json['uid']);
  if (uid != null) {
    videoSourceEntity.uid = uid;
  }
  final int? customScrollIndex = jsonConvert.convert<int>(
    json['customScrollIndex'],
  );
  if (customScrollIndex != null) {
    videoSourceEntity.customScrollIndex = customScrollIndex;
  }
  final int? resultCount = jsonConvert.convert<int>(json['resultCount']);
  if (resultCount != null) {
    videoSourceEntity.resultCount = resultCount;
  }
  return videoSourceEntity;
}

Map<String, dynamic> $VideoSourceEntityToJson(VideoSourceEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['name'] = entity.name;
  data['url'] = entity.url;
  data['jx_url'] = entity.jx_url;
  data['danmaku_api_url'] = entity.danmakuApiUrl;
  data['json_parse'] = entity.json_parse;
  data['flag'] = entity.flag;
  data['vip_only'] = entity.vipOnly;
  data['searchName'] = entity.searchName;
  data['searchResult'] = entity.searchResult.map((v) => v.toJson()).toList();
  data['available'] = entity.available;
  data['uid'] = entity.uid;
  data['customScrollIndex'] = entity.customScrollIndex;
  data['resultCount'] = entity.resultCount;
  return data;
}

extension VideoSourceEntityExtension on VideoSourceEntity {
  VideoSourceEntity copyWith({
    String? name,
    String? url,
    String? jx_url,
    String? danmakuApiUrl,
    String? json_parse,
    int? flag,
    bool? vipOnly,
    String? searchName,
    List<MovieDetailEntity>? searchResult,
    bool? available,
    String? uid,
    int? customScrollIndex,
    int? resultCount,
  }) {
    return VideoSourceEntity()
      ..name = name ?? this.name
      ..url = url ?? this.url
      ..jx_url = jx_url ?? this.jx_url
      ..danmakuApiUrl = danmakuApiUrl ?? this.danmakuApiUrl
      ..json_parse = json_parse ?? this.json_parse
      ..flag = flag ?? this.flag
      ..vipOnly = vipOnly ?? this.vipOnly
      ..searchName = searchName ?? this.searchName
      ..searchResult = searchResult ?? this.searchResult
      ..available = available ?? this.available
      ..uid = uid ?? this.uid
      ..customScrollIndex = customScrollIndex ?? this.customScrollIndex
      ..resultCount = resultCount ?? this.resultCount;
  }
}
