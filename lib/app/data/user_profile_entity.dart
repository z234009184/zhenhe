import 'package:zhenhe/generated/json/base/json_field.dart';
import 'package:zhenhe/generated/json/user_profile_entity.g.dart';
import 'dart:convert';
export 'package:zhenhe/generated/json/user_profile_entity.g.dart';

@JsonSerializable()
class UserProfileEntity {
	late String id = '';
	@JSONField(name: "updated_at")
	late String updatedAt = '';
	late String username = '';
	@JSONField(name: "full_name")
	dynamic fullName;
	@JSONField(name: "avatar_url")
	late String avatarUrl = '';
	late String website = '';
	late int gender = 0;
	String? email;
	String? password;
	@JSONField(name: "vip_status")
	bool vipStatus = false;
	@JSONField(name: "vip_expire_at")
	String? vipExpireAt;

	UserProfileEntity();

	factory UserProfileEntity.fromJson(Map<String, dynamic> json) => $UserProfileEntityFromJson(json);

	Map<String, dynamic> toJson() => $UserProfileEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}