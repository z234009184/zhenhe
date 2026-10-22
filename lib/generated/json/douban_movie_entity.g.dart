import 'package:zhenhe/generated/json/base/json_convert_content.dart';
import 'package:zhenhe/app/data/douban_movie_entity.dart';

DoubanMovieEntity $DoubanMovieEntityFromJson(Map<String, dynamic> json) {
  final DoubanMovieEntity doubanMovieEntity = DoubanMovieEntity();
  final String? context = jsonConvert.convert<String>(json['@context']);
  if (context != null) {
    doubanMovieEntity.context = context;
  }
  final String? name = jsonConvert.convert<String>(json['name']);
  if (name != null) {
    doubanMovieEntity.name = name;
  }
  final String? url = jsonConvert.convert<String>(json['url']);
  if (url != null) {
    doubanMovieEntity.url = url;
  }
  final String? image = jsonConvert.convert<String>(json['image']);
  if (image != null) {
    doubanMovieEntity.image = image;
  }
  final List<DoubanPerson>? director = jsonConvert
      .convertListNotNull<DoubanPerson>(json['director']);
  if (director != null) {
    doubanMovieEntity.director = director;
  }
  final List<DoubanPerson>? author = jsonConvert
      .convertListNotNull<DoubanPerson>(json['author']);
  if (author != null) {
    doubanMovieEntity.author = author;
  }
  final List<DoubanPerson>? actor = jsonConvert
      .convertListNotNull<DoubanPerson>(json['actor']);
  if (actor != null) {
    doubanMovieEntity.actor = actor;
  }
  final String? datePublished = jsonConvert.convert<String>(
    json['datePublished'],
  );
  if (datePublished != null) {
    doubanMovieEntity.datePublished = datePublished;
  }
  final List<String>? genre = jsonConvert.convertListNotNull<String>(
    json['genre'],
  );
  if (genre != null) {
    doubanMovieEntity.genre = genre;
  }
  final String? duration = jsonConvert.convert<String>(json['duration']);
  if (duration != null) {
    doubanMovieEntity.duration = duration;
  }
  final String? description = jsonConvert.convert<String>(json['description']);
  if (description != null) {
    doubanMovieEntity.description = description;
  }
  final String? type = jsonConvert.convert<String>(json['@type']);
  if (type != null) {
    doubanMovieEntity.type = type;
  }
  final DoubanRating? aggregateRating = jsonConvert.convert<DoubanRating>(
    json['aggregateRating'],
  );
  if (aggregateRating != null) {
    doubanMovieEntity.aggregateRating = aggregateRating;
  }
  return doubanMovieEntity;
}

Map<String, dynamic> $DoubanMovieEntityToJson(DoubanMovieEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['@context'] = entity.context;
  data['name'] = entity.name;
  data['url'] = entity.url;
  data['image'] = entity.image;
  data['director'] = entity.director;
  data['author'] = entity.author;
  data['actor'] = entity.actor;
  data['datePublished'] = entity.datePublished;
  data['genre'] = entity.genre;
  data['duration'] = entity.duration;
  data['description'] = entity.description;
  data['@type'] = entity.type;
  data['aggregateRating'] = entity.aggregateRating;
  return data;
}

DoubanPerson $DoubanPersonFromJson(Map<String, dynamic> json) {
  final DoubanPerson doubanPerson = DoubanPerson();
  final String? type = jsonConvert.convert<String>(json['@type']);
  if (type != null) {
    doubanPerson.type = type;
  }
  final String? url = jsonConvert.convert<String>(json['url']);
  if (url != null) {
    doubanPerson.url = url;
  }
  final String? name = jsonConvert.convert<String>(json['name']);
  if (name != null) {
    doubanPerson.name = name;
  }
  return doubanPerson;
}

Map<String, dynamic> $DoubanPersonToJson(DoubanPerson entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['@type'] = entity.type;
  data['url'] = entity.url;
  data['name'] = entity.name;
  return data;
}

DoubanRating $DoubanRatingFromJson(Map<String, dynamic> json) {
  final DoubanRating doubanRating = DoubanRating();
  final String? type = jsonConvert.convert<String>(json['@type']);
  if (type != null) {
    doubanRating.type = type;
  }
  final String? ratingCount = jsonConvert.convert<String>(json['ratingCount']);
  if (ratingCount != null) {
    doubanRating.ratingCount = ratingCount;
  }
  final String? bestRating = jsonConvert.convert<String>(json['bestRating']);
  if (bestRating != null) {
    doubanRating.bestRating = bestRating;
  }
  final String? worstRating = jsonConvert.convert<String>(json['worstRating']);
  if (worstRating != null) {
    doubanRating.worstRating = worstRating;
  }
  final String? ratingValue = jsonConvert.convert<String>(json['ratingValue']);
  if (ratingValue != null) {
    doubanRating.ratingValue = ratingValue;
  }
  return doubanRating;
}

Map<String, dynamic> $DoubanRatingToJson(DoubanRating entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['@type'] = entity.type;
  data['ratingCount'] = entity.ratingCount;
  data['bestRating'] = entity.bestRating;
  data['worstRating'] = entity.worstRating;
  data['ratingValue'] = entity.ratingValue;
  return data;
}
