/// 豆瓣影视完整详情实体
/// 包含演职员、剧照等完整信息
class DoubanMovieDetailEntity {
  final String? id; // 豆瓣ID
  final String? title; // 标题
  final String? originalTitle; // 原始标题
  final String? year; // 年份
  final String? rating; // 评分
  final String? ratingCount; // 评分人数
  final List<String>? genres; // 类型
  final String? duration; // 时长
  final List<String>? countries; // 制片国家/地区
  final List<String>? languages; // 语言
  final String? releaseDate; // 上映日期
  final String? summary; // 剧情简介
  final String? poster; // 海报URL

  // 演职员信息
  final List<DoubanCelebritySimple>? directors; // 导演
  final List<DoubanCelebritySimple>? writers; // 编剧
  final List<DoubanCelebritySimple>? actors; // 演员

  // 剧照
  final List<String>? photos; // 剧照URL列表

  DoubanMovieDetailEntity({
    this.id,
    this.title,
    this.originalTitle,
    this.year,
    this.rating,
    this.ratingCount,
    this.genres,
    this.duration,
    this.countries,
    this.languages,
    this.releaseDate,
    this.summary,
    this.poster,
    this.directors,
    this.writers,
    this.actors,
    this.photos,
  });

  factory DoubanMovieDetailEntity.fromJson(Map<String, dynamic> json) {
    return DoubanMovieDetailEntity(
      id: json['id'] as String?,
      title: json['title'] as String?,
      originalTitle: json['originalTitle'] as String?,
      year: json['year'] as String?,
      rating: json['rating'] as String?,
      ratingCount: json['ratingCount'] as String?,
      genres: (json['genres'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList(),
      duration: json['duration'] as String?,
      countries: (json['countries'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList(),
      languages: (json['languages'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList(),
      releaseDate: json['releaseDate'] as String?,
      summary: json['summary'] as String?,
      poster: json['poster'] as String?,
      directors: (json['directors'] as List<dynamic>?)
          ?.map(
            (e) => DoubanCelebritySimple.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
      writers: (json['writers'] as List<dynamic>?)
          ?.map(
            (e) => DoubanCelebritySimple.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
      actors: (json['actors'] as List<dynamic>?)
          ?.map(
            (e) => DoubanCelebritySimple.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
      photos: (json['photos'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'originalTitle': originalTitle,
      'year': year,
      'rating': rating,
      'ratingCount': ratingCount,
      'genres': genres,
      'duration': duration,
      'countries': countries,
      'languages': languages,
      'releaseDate': releaseDate,
      'summary': summary,
      'poster': poster,
      'directors': directors?.map((e) => e.toJson()).toList(),
      'writers': writers?.map((e) => e.toJson()).toList(),
      'actors': actors?.map((e) => e.toJson()).toList(),
      'photos': photos,
    };
  }
}

/// 豆瓣影人简要信息（用于影视详情页的演职员卡片）
class DoubanCelebritySimple {
  final String? id; // 影人ID
  final String? name; // 姓名
  final String? avatar; // 头像URL
  final String? role; // 角色（对于演员）或职位（对于导演、编剧）
  final String? roleTitle; // 饰演的角色名称（仅演员）

  DoubanCelebritySimple({
    this.id,
    this.name,
    this.avatar,
    this.role,
    this.roleTitle,
  });

  factory DoubanCelebritySimple.fromJson(Map<String, dynamic> json) {
    return DoubanCelebritySimple(
      id: json['id'] as String?,
      name: json['name'] as String?,
      avatar: json['avatar'] as String?,
      role: json['role'] as String?,
      roleTitle: json['roleTitle'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'avatar': avatar,
      'role': role,
      'roleTitle': roleTitle,
    };
  }
}

/// 豆瓣影人完整详情实体
class DoubanCelebrityDetailEntity {
  final String? id; // 影人ID
  final String? name; // 姓名
  final String? nameEn; // 英文名
  final String? avatar; // 头像URL
  final String? gender; // 性别
  final String? birthDate; // 出生日期
  final String? birthPlace; // 出生地
  final String? constellation; // 星座
  final String? profession; // 职业
  final List<String>? aka; // 更多中文名
  final List<String>? akaEn; // 更多英文名
  final String? imdb; // IMDb编号
  final String? summary; // 人物简介

  // 人物图片
  final List<String>? photos;

  // 代表作品（收藏最多的5部）
  final List<DoubanWorkSimple>? topWorks;

  // 合作最多的人物
  final List<DoubanCelebritySimple>? cooperators;

  DoubanCelebrityDetailEntity({
    this.id,
    this.name,
    this.nameEn,
    this.avatar,
    this.gender,
    this.birthDate,
    this.birthPlace,
    this.constellation,
    this.profession,
    this.aka,
    this.akaEn,
    this.imdb,
    this.summary,
    this.photos,
    this.topWorks,
    this.cooperators,
  });

  factory DoubanCelebrityDetailEntity.fromJson(Map<String, dynamic> json) {
    return DoubanCelebrityDetailEntity(
      id: json['id'] as String?,
      name: json['name'] as String?,
      nameEn: json['nameEn'] as String?,
      avatar: json['avatar'] as String?,
      gender: json['gender'] as String?,
      birthDate: json['birthDate'] as String?,
      birthPlace: json['birthPlace'] as String?,
      constellation: json['constellation'] as String?,
      profession: json['profession'] as String?,
      aka: (json['aka'] as List<dynamic>?)?.map((e) => e as String).toList(),
      akaEn: (json['akaEn'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList(),
      imdb: json['imdb'] as String?,
      summary: json['summary'] as String?,
      photos: (json['photos'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList(),
      topWorks: (json['topWorks'] as List<dynamic>?)
          ?.map((e) => DoubanWorkSimple.fromJson(e as Map<String, dynamic>))
          .toList(),
      cooperators: (json['cooperators'] as List<dynamic>?)
          ?.map(
            (e) => DoubanCelebritySimple.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'nameEn': nameEn,
      'avatar': avatar,
      'gender': gender,
      'birthDate': birthDate,
      'birthPlace': birthPlace,
      'constellation': constellation,
      'profession': profession,
      'aka': aka,
      'akaEn': akaEn,
      'imdb': imdb,
      'summary': summary,
      'photos': photos,
      'topWorks': topWorks?.map((e) => e.toJson()).toList(),
      'cooperators': cooperators?.map((e) => e.toJson()).toList(),
    };
  }
}

/// 豆瓣作品简要信息（用于影人详情页的代表作品）
class DoubanWorkSimple {
  final String? id; // 作品豆瓣ID
  final String? title; // 标题
  final String? poster; // 海报
  final String? rating; // 评分
  final String? year; // 年份
  final String? role; // 在该作品中的角色/职位

  DoubanWorkSimple({
    this.id,
    this.title,
    this.poster,
    this.rating,
    this.year,
    this.role,
  });

  factory DoubanWorkSimple.fromJson(Map<String, dynamic> json) {
    return DoubanWorkSimple(
      id: json['id'] as String?,
      title: json['title'] as String?,
      poster: json['poster'] as String?,
      rating: json['rating'] as String?,
      year: json['year'] as String?,
      role: json['role'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'poster': poster,
      'rating': rating,
      'year': year,
      'role': role,
    };
  }
}
