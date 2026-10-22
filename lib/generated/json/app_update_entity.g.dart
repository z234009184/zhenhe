import 'package:zhenhe/generated/json/base/json_convert_content.dart';
import 'package:zhenhe/app/data/app_update_entity.dart';

AppUpdateEntity $AppUpdateEntityFromJson(Map<String, dynamic> json) {
  final AppUpdateEntity appUpdateEntity = AppUpdateEntity();
  final bool? requireUpdate = jsonConvert.convert<bool>(json['requireUpdate']);
  if (requireUpdate != null) {
    appUpdateEntity.requireUpdate = requireUpdate;
  }
  final bool? isForce = jsonConvert.convert<bool>(json['isForce']);
  if (isForce != null) {
    appUpdateEntity.isForce = isForce;
  }
  final String? title = jsonConvert.convert<String>(json['title']);
  if (title != null) {
    appUpdateEntity.title = title;
  }
  final String? newVersion = jsonConvert.convert<String>(json['newVersion']);
  if (newVersion != null) {
    appUpdateEntity.newVersion = newVersion;
  }
  final String? content = jsonConvert.convert<String>(json['content']);
  if (content != null) {
    appUpdateEntity.content = content;
  }
  final String? url = jsonConvert.convert<String>(json['url']);
  if (url != null) {
    appUpdateEntity.url = url;
  }
  return appUpdateEntity;
}

Map<String, dynamic> $AppUpdateEntityToJson(AppUpdateEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['requireUpdate'] = entity.requireUpdate;
  data['isForce'] = entity.isForce;
  data['title'] = entity.title;
  data['newVersion'] = entity.newVersion;
  data['content'] = entity.content;
  data['url'] = entity.url;
  return data;
}

extension AppUpdateEntityExtension on AppUpdateEntity {
  AppUpdateEntity copyWith({
    bool? requireUpdate,
    bool? isForce,
    String? title,
    String? newVersion,
    String? content,
    String? url,
  }) {
    return AppUpdateEntity()
      ..requireUpdate = requireUpdate ?? this.requireUpdate
      ..isForce = isForce ?? this.isForce
      ..title = title ?? this.title
      ..newVersion = newVersion ?? this.newVersion
      ..content = content ?? this.content
      ..url = url ?? this.url;
  }
}