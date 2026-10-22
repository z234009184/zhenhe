import 'package:zhenhe/generated/json/base/json_convert_content.dart';
import 'package:zhenhe/app/data/movie_suggest_entity.dart';

MovieSuggestEntity $MovieSuggestEntityFromJson(Map<String, dynamic> json) {
  final MovieSuggestEntity movieSuggestEntity = MovieSuggestEntity();
  final String? episode = jsonConvert.convert<String>(json['episode']);
  if (episode != null) {
    movieSuggestEntity.episode = episode;
  }
  final String? img = jsonConvert.convert<String>(json['img']);
  if (img != null) {
    movieSuggestEntity.img = img;
  }
  final String? title = jsonConvert.convert<String>(json['title']);
  if (title != null) {
    movieSuggestEntity.title = title;
  }
  final String? url = jsonConvert.convert<String>(json['url']);
  if (url != null) {
    movieSuggestEntity.url = url;
  }
  final String? type = jsonConvert.convert<String>(json['type']);
  if (type != null) {
    movieSuggestEntity.type = type;
  }
  final String? year = jsonConvert.convert<String>(json['year']);
  if (year != null) {
    movieSuggestEntity.year = year;
  }
  final String? subTitle = jsonConvert.convert<String>(json['sub_title']);
  if (subTitle != null) {
    movieSuggestEntity.subTitle = subTitle;
  }
  final String? id = jsonConvert.convert<String>(json['id']);
  if (id != null) {
    movieSuggestEntity.id = id;
  }
  return movieSuggestEntity;
}

Map<String, dynamic> $MovieSuggestEntityToJson(MovieSuggestEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['episode'] = entity.episode;
  data['img'] = entity.img;
  data['title'] = entity.title;
  data['url'] = entity.url;
  data['type'] = entity.type;
  data['year'] = entity.year;
  data['sub_title'] = entity.subTitle;
  data['id'] = entity.id;
  return data;
}

extension MovieSuggestEntityExtension on MovieSuggestEntity {
  MovieSuggestEntity copyWith({
    String? episode,
    String? img,
    String? title,
    String? url,
    String? type,
    String? year,
    String? subTitle,
    String? id,
  }) {
    return MovieSuggestEntity()
      ..episode = episode ?? this.episode
      ..img = img ?? this.img
      ..title = title ?? this.title
      ..url = url ?? this.url
      ..type = type ?? this.type
      ..year = year ?? this.year
      ..subTitle = subTitle ?? this.subTitle
      ..id = id ?? this.id;
  }
}