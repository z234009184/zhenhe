import 'package:zhenhe/generated/json/base/json_field.dart';
import 'package:zhenhe/generated/json/movie_suggest_entity.g.dart';
import 'dart:convert';
export 'package:zhenhe/generated/json/movie_suggest_entity.g.dart';

@JsonSerializable()
class MovieSuggestEntity {
	String episode = '';
	String img = '';
	String title = '';
	String url = '';
	String type = '';
	String year = '';
	@JSONField(name: 'sub_title')
	String subTitle = '';
	String id = '';

	MovieSuggestEntity();

	factory MovieSuggestEntity.fromJson(Map<String, dynamic> json) => $MovieSuggestEntityFromJson(json);

	Map<String, dynamic> toJson() => $MovieSuggestEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}