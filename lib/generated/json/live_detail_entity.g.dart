import 'package:zhenhe/generated/json/base/json_convert_content.dart';
import 'package:zhenhe/app/data/live_detail_entity.dart';

LiveDetailEntity $LiveDetailEntityFromJson(Map<String, dynamic> json) {
  final LiveDetailEntity liveDetailEntity = LiveDetailEntity();
  final String? name = jsonConvert.convert<String>(json['name']);
  if (name != null) {
    liveDetailEntity.name = name;
  }
  final String? url = jsonConvert.convert<String>(json['url']);
  if (url != null) {
    liveDetailEntity.url = url;
  }
  final String? url2 = jsonConvert.convert<String>(json['url2']);
  if (url2 != null) {
    liveDetailEntity.url2 = url2;
  }
  return liveDetailEntity;
}

Map<String, dynamic> $LiveDetailEntityToJson(LiveDetailEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['name'] = entity.name;
  data['url'] = entity.url;
  data['url2'] = entity.url2;
  return data;
}

extension LiveDetailEntityExtension on LiveDetailEntity {
  LiveDetailEntity copyWith({
    String? name,
    String? url,
    String? url2,
  }) {
    return LiveDetailEntity()
      ..name = name ?? this.name
      ..url = url ?? this.url
      ..url2 = url2 ?? this.url2;
  }
}