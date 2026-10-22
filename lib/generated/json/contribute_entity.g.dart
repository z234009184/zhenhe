import 'package:zhenhe/generated/json/base/json_convert_content.dart';
import 'package:zhenhe/app/data/contribute_entity.dart';

ContributeEntity $ContributeEntityFromJson(Map<String, dynamic> json) {
  final ContributeEntity contributeEntity = ContributeEntity();
  final int? id = jsonConvert.convert<int>(json['id']);
  if (id != null) {
    contributeEntity.id = id;
  }
  final String? url = jsonConvert.convert<String>(json['url']);
  if (url != null) {
    contributeEntity.url = url;
  }
  final String? wechatUrl = jsonConvert.convert<String>(json['wechat_url']);
  if (wechatUrl != null) {
    contributeEntity.wechatUrl = wechatUrl;
  }
  return contributeEntity;
}

Map<String, dynamic> $ContributeEntityToJson(ContributeEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['id'] = entity.id;
  data['url'] = entity.url;
  data['wechat_url'] = entity.wechatUrl;
  return data;
}

extension ContributeEntityExtension on ContributeEntity {
  ContributeEntity copyWith({
    int? id,
    String? url,
    String? wechatUrl,
  }) {
    return ContributeEntity()
      ..id = id ?? this.id
      ..url = url ?? this.url
      ..wechatUrl = wechatUrl ?? this.wechatUrl;
  }
}