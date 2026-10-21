import 'movie_detail_entity.dart';

enum MediaContentType {
  all('全部'),
  movie('电影'),
  tv('电视剧'),
  variety('综艺'),
  anime('动漫'),
  documentary('纪录片'),
  shortDrama('短剧'),
  other('其他');

  const MediaContentType(this.label);

  final String label;

  String get storageValue => name;

  static MediaContentType fromStorage(String? value) {
    if (value == null || value.isEmpty) return MediaContentType.other;
    return MediaContentType.values.firstWhere(
      (type) => type.name == value || type.label == value,
      orElse: () => MediaContentType.other,
    );
  }
}

class FavoriteRecord {
  const FavoriteRecord({
    required this.entity,
    required this.favoritedAt,
    required this.contentType,
  });

  final MovieDetailEntity entity;
  final DateTime favoritedAt;
  final MediaContentType contentType;

  static FavoriteRecord fromMap(Map<String, dynamic> map) {
    final entity = MovieDetailEntity.fromJson(map);
    final storedType = MediaContentType.fromStorage(
      map['content_type']?.toString(),
    );
    return FavoriteRecord(
      entity: entity,
      favoritedAt: parseFavoritedAt(map),
      contentType: storedType == MediaContentType.other
          ? classify(entity)
          : storedType,
    );
  }

  static DateTime parseFavoritedAt(Map<String, dynamic> map) {
    for (final key in const ['favorited_at', 'created_at', 'updated_at']) {
      final value = map[key];
      if (value is DateTime) return value.toLocal();
      final parsed = DateTime.tryParse(value?.toString() ?? '');
      if (parsed != null) return parsed.toLocal();
    }
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  static MediaContentType classify(MovieDetailEntity entity) {
    if (entity.isShortDrama) return MediaContentType.shortDrama;

    final text = '${entity.typeName ?? ''} ${entity.vodClass ?? ''}'
        .toLowerCase();
    if (_containsAny(text, const ['短剧', '微短剧'])) {
      return MediaContentType.shortDrama;
    }
    if (_containsAny(text, const ['纪录片', '纪录', 'documentary'])) {
      return MediaContentType.documentary;
    }
    if (_containsAny(text, const ['动漫', '动画', 'anime', 'cartoon'])) {
      return MediaContentType.anime;
    }
    if (_containsAny(text, const ['综艺', '真人秀', 'variety'])) {
      return MediaContentType.variety;
    }
    if (_containsAny(text, const [
      '电视剧',
      '连续剧',
      '国产剧',
      '美剧',
      '英剧',
      '韩剧',
      '日剧',
      '港剧',
      '台剧',
      'tv series',
    ])) {
      return MediaContentType.tv;
    }
    if (_containsAny(text, const ['电影', '影片', 'movie', 'film'])) {
      return MediaContentType.movie;
    }
    return MediaContentType.other;
  }

  static bool matchesQuery(FavoriteRecord record, String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return true;
    final entity = record.entity;
    final searchable = [
      entity.vodName,
      entity.vodSub,
      entity.vodYear,
      entity.typeName,
      entity.vodClass,
      record.contentType.label,
    ].whereType<String>().join(' ').toLowerCase();
    return searchable.contains(normalized);
  }

  static bool _containsAny(String value, List<String> keywords) {
    return keywords.any(value.contains);
  }
}
