import 'package:zhenhe/generated/json/base/json_convert_content.dart';
import 'package:zhenhe/app/data/data_center_entity.dart';

DataCenterEntity $DataCenterEntityFromJson(Map<String, dynamic> json) {
  final DataCenterEntity dataCenterEntity = DataCenterEntity();
  final int? accounts = jsonConvert.convert<int>(json['accounts']);
  if (accounts != null) {
    dataCenterEntity.accounts = accounts;
  }
  final int? cost = jsonConvert.convert<int>(json['cost']);
  if (cost != null) {
    dataCenterEntity.cost = cost;
  }
  final int? income = jsonConvert.convert<int>(json['income']);
  if (income != null) {
    dataCenterEntity.income = income;
  }
  final String? movieCount = jsonConvert.convert<String>(json['movie_count']);
  if (movieCount != null) {
    dataCenterEntity.movieCount = movieCount;
  }
  final int? resourceCount = jsonConvert.convert<int>(json['resource_count']);
  if (resourceCount != null) {
    dataCenterEntity.resourceCount = resourceCount;
  }
  final int? wechatCount = jsonConvert.convert<int>(json['wechat_count']);
  if (wechatCount != null) {
    dataCenterEntity.wechatCount = wechatCount;
  }
  return dataCenterEntity;
}

Map<String, dynamic> $DataCenterEntityToJson(DataCenterEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['accounts'] = entity.accounts;
  data['cost'] = entity.cost;
  data['income'] = entity.income;
  data['movie_count'] = entity.movieCount;
  data['resource_count'] = entity.resourceCount;
  data['wechat_count'] = entity.wechatCount;
  return data;
}

extension DataCenterEntityExtension on DataCenterEntity {
  DataCenterEntity copyWith({
    int? accounts,
    int? cost,
    int? income,
    String? movieCount,
    int? resourceCount,
    int? wechatCount,
  }) {
    return DataCenterEntity()
      ..accounts = accounts ?? this.accounts
      ..cost = cost ?? this.cost
      ..income = income ?? this.income
      ..movieCount = movieCount ?? this.movieCount
      ..resourceCount = resourceCount ?? this.resourceCount
      ..wechatCount = wechatCount ?? this.wechatCount;
  }
}