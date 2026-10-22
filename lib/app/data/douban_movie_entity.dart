import 'package:zhenhe/generated/json/base/json_field.dart';
import 'package:zhenhe/generated/json/douban_movie_entity.g.dart';

@JsonSerializable()
class DoubanMovieEntity {
  @JSONField(name: "@context")
  String? context;

  String? name;
  String? url;
  String? image;

  List<DoubanPerson>? director;
  List<DoubanPerson>? author;
  List<DoubanPerson>? actor;

  @JSONField(name: "datePublished")
  String? datePublished;

  List<String>? genre;
  String? duration;
  String? description;

  @JSONField(name: "@type")
  String? type;

  @JSONField(name: "aggregateRating")
  DoubanRating? aggregateRating;

  DoubanMovieEntity();

  factory DoubanMovieEntity.fromJson(Map<String, dynamic> json) =>
      $DoubanMovieEntityFromJson(json);

  Map<String, dynamic> toJson() => $DoubanMovieEntityToJson(this);
}

@JsonSerializable()
class DoubanPerson {
  @JSONField(name: "@type")
  String? type;
  String? url;
  String? name;

  DoubanPerson();

  factory DoubanPerson.fromJson(Map<String, dynamic> json) =>
      $DoubanPersonFromJson(json);

  Map<String, dynamic> toJson() => $DoubanPersonToJson(this);
}

@JsonSerializable()
class DoubanRating {
  @JSONField(name: "@type")
  String? type;

  @JSONField(name: "ratingCount")
  String? ratingCount;

  @JSONField(name: "bestRating")
  String? bestRating;

  @JSONField(name: "worstRating")
  String? worstRating;

  @JSONField(name: "ratingValue")
  String? ratingValue;

  DoubanRating();

  factory DoubanRating.fromJson(Map<String, dynamic> json) =>
      $DoubanRatingFromJson(json);

  Map<String, dynamic> toJson() => $DoubanRatingToJson(this);
}
