import 'package:zhenhe/app/data/merged_movie_entity.dart';

// 自动生成的JSON序列化代码占位文件
// 实际代码将由 build_runner 生成

MergedMovieEntity $MergedMovieEntityFromJson(Map<String, dynamic> json) {
  final entity = MergedMovieEntity();
  entity.vodName = json['vod_name'] as String?;
  entity.vodPic = json['vod_pic'] as String?;
  entity.vodActor = json['vod_actor'] as String?;
  entity.vodDirector = json['vod_director'] as String?;
  entity.vodContent = json['vod_content'] as String?;
  entity.vodYear = json['vod_year'] as String?;
  entity.vodArea = json['vod_area'] as String?;
  entity.vodClass = json['vod_class'] as String?;
  entity.vodLang = json['vod_lang'] as String?;
  entity.vodDoubanId = json['vod_douban_id'] as int?;
  entity.vodDoubanScore = json['vod_douban_score'] as String?;
  entity.vodRemarks = json['vod_remarks'] as String?;
  return entity;
}

Map<String, dynamic> $MergedMovieEntityToJson(MergedMovieEntity entity) {
  return {
    'vod_name': entity.vodName,
    'vod_pic': entity.vodPic,
    'vod_actor': entity.vodActor,
    'vod_director': entity.vodDirector,
    'vod_content': entity.vodContent,
    'vod_year': entity.vodYear,
    'vod_area': entity.vodArea,
    'vod_class': entity.vodClass,
    'vod_lang': entity.vodLang,
    'vod_douban_id': entity.vodDoubanId,
    'vod_douban_score': entity.vodDoubanScore,
    'vod_remarks': entity.vodRemarks,
  };
}
