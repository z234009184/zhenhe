import 'package:zhenhe/generated/json/base/json_convert_content.dart';
import 'package:zhenhe/app/data/user_profile_entity.dart';

UserProfileEntity $UserProfileEntityFromJson(Map<String, dynamic> json) {
  final UserProfileEntity userProfileEntity = UserProfileEntity();
  final String? id = jsonConvert.convert<String>(json['id']);
  if (id != null) {
    userProfileEntity.id = id;
  }
  final String? updatedAt = jsonConvert.convert<String>(json['updated_at']);
  if (updatedAt != null) {
    userProfileEntity.updatedAt = updatedAt;
  }
  final String? username = jsonConvert.convert<String>(json['username']);
  if (username != null) {
    userProfileEntity.username = username;
  }
  final dynamic fullName = json['full_name'];
  if (fullName != null) {
    userProfileEntity.fullName = fullName;
  }
  final String? avatarUrl = jsonConvert.convert<String>(json['avatar_url']);
  if (avatarUrl != null) {
    userProfileEntity.avatarUrl = avatarUrl;
  }
  final String? website = jsonConvert.convert<String>(json['website']);
  if (website != null) {
    userProfileEntity.website = website;
  }
  final int? gender = jsonConvert.convert<int>(json['gender']);
  if (gender != null) {
    userProfileEntity.gender = gender;
  }
  final String? email = jsonConvert.convert<String>(json['email']);
  if (email != null) {
    userProfileEntity.email = email;
  }
  final String? password = jsonConvert.convert<String>(json['password']);
  if (password != null) {
    userProfileEntity.password = password;
  }
  final String? cdkey = jsonConvert.convert<String>(json['cdkey']);
  if (cdkey != null) {
    userProfileEntity.cdkey = cdkey;
  }
  final bool? vipStatus = jsonConvert.convert<bool>(json['vip_status']);
  if (vipStatus != null) {
    userProfileEntity.vipStatus = vipStatus;
  }
  final String? vipExpireAt = jsonConvert.convert<String>(json['vip_expire_at']);
  if (vipExpireAt != null) {
    userProfileEntity.vipExpireAt = vipExpireAt;
  }
  final int? vipLevel = jsonConvert.convert<int>(json['vip_level']);
  if (vipLevel != null) {
    userProfileEntity.vipLevel = vipLevel;
  }
  return userProfileEntity;
}

Map<String, dynamic> $UserProfileEntityToJson(UserProfileEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['id'] = entity.id;
  data['updated_at'] = entity.updatedAt;
  data['username'] = entity.username;
  data['full_name'] = entity.fullName;
  data['avatar_url'] = entity.avatarUrl;
  data['website'] = entity.website;
  data['gender'] = entity.gender;
  data['email'] = entity.email;
  data['password'] = entity.password;
  data['cdkey'] = entity.cdkey;
  data['vip_status'] = entity.vipStatus;
  data['vip_expire_at'] = entity.vipExpireAt;
  data['vip_level'] = entity.vipLevel;
  return data;
}

extension UserProfileEntityExtension on UserProfileEntity {
  UserProfileEntity copyWith({
    String? id,
    String? updatedAt,
    String? username,
    dynamic fullName,
    String? avatarUrl,
    String? website,
    int? gender,
    String? email,
    String? password,
    String? cdkey,
    bool? vipStatus,
    String? vipExpireAt,
    int? vipLevel,
  }) {
    return UserProfileEntity()
      ..id = id ?? this.id
      ..updatedAt = updatedAt ?? this.updatedAt
      ..username = username ?? this.username
      ..fullName = fullName ?? this.fullName
      ..avatarUrl = avatarUrl ?? this.avatarUrl
      ..website = website ?? this.website
      ..gender = gender ?? this.gender
      ..email = email ?? this.email
      ..password = password ?? this.password
      ..cdkey = cdkey ?? this.cdkey
      ..vipStatus = vipStatus ?? this.vipStatus
      ..vipExpireAt = vipExpireAt ?? this.vipExpireAt
      ..vipLevel = vipLevel ?? this.vipLevel;
  }
}