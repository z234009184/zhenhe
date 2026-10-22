import 'package:zhenhe/generated/json/base/json_convert_content.dart';
import 'package:zhenhe/app/data/movie_info_entity.dart';

MovieInfoEntity $MovieInfoEntityFromJson(Map<String, dynamic> json) {
  final MovieInfoEntity movieInfoEntity = MovieInfoEntity();
  final String? episodesInfo = jsonConvert.convert<String>(
      json['episodes_info']);
  if (episodesInfo != null) {
    movieInfoEntity.episodesInfo = episodesInfo;
  }
  final String? rate = jsonConvert.convert<String>(json['rate']);
  if (rate != null) {
    movieInfoEntity.rate = rate;
  }
  final String? title = jsonConvert.convert<String>(json['title']);
  if (title != null) {
    movieInfoEntity.title = title;
  }
  final String? url = jsonConvert.convert<String>(json['url']);
  if (url != null) {
    movieInfoEntity.url = url;
  }
  final bool? playable = jsonConvert.convert<bool>(json['playable']);
  if (playable != null) {
    movieInfoEntity.playable = playable;
  }
  final String? cover = jsonConvert.convert<String>(json['cover']);
  if (cover != null) {
    movieInfoEntity.cover = cover;
  }
  final String? id = jsonConvert.convert<String>(json['id']);
  if (id != null) {
    movieInfoEntity.id = id;
  }
  final bool? isNew = jsonConvert.convert<bool>(json['is_new']);
  if (isNew != null) {
    movieInfoEntity.isNew = isNew;
  }
  return movieInfoEntity;
}

Map<String, dynamic> $MovieInfoEntityToJson(MovieInfoEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['episodes_info'] = entity.episodesInfo;
  data['rate'] = entity.rate;
  data['title'] = entity.title;
  data['url'] = entity.url;
  data['playable'] = entity.playable;
  data['cover'] = entity.cover;
  data['id'] = entity.id;
  data['is_new'] = entity.isNew;
  return data;
}

extension MovieInfoEntityExtension on MovieInfoEntity {
  MovieInfoEntity copyWith({
    String? episodesInfo,
    String? rate,
    String? title,
    String? url,
    bool? playable,
    String? cover,
    String? id,
    bool? isNew,
  }) {
    return MovieInfoEntity()
      ..episodesInfo = episodesInfo ?? this.episodesInfo
      ..rate = rate ?? this.rate
      ..title = title ?? this.title
      ..url = url ?? this.url
      ..playable = playable ?? this.playable
      ..cover = cover ?? this.cover
      ..id = id ?? this.id
      ..isNew = isNew ?? this.isNew;
  }
}