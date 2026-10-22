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
	@Deprecated('已迁移至 VIP 体系，使用 vipStatus 替代')
	String? cdkey;
	@JSONField(name: "vip_status")
	bool vipStatus = false;
	@JSONField(name: "vip_expire_at")
	String? vipExpireAt;
	@JSONField(name: "vip_level")
	int vipLevel = 0;

	UserProfileEntity();

	factory UserProfileEntity.fromJson(Map<String, dynamic> json) => $UserProfileEntityFromJson(json);

	Map<String, dynamic> toJson() => $UserProfileEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}