String _text(Object? value) => value?.toString().trim() ?? '';
Uri? _httpUri(Object? value) {
  final uri = Uri.tryParse(_text(value));
  return uri != null &&
          (uri.scheme == 'http' || uri.scheme == 'https') &&
          uri.host.isNotEmpty &&
          uri.userInfo.isEmpty
      ? uri
      : null;
}

/// 分享解析只保留作品身份与剧名，不持久化原始分享文案。
class ShortplayShareInfo {
  const ShortplayShareInfo({required this.videoId, this.title});
  final String videoId;
  final String? title;
}

class ShortplaySeries {
  const ShortplaySeries({
    required this.id,
    required this.title,
    this.cover,
    this.intro = '',
    this.episodeCount,
    this.tags = const [],
    this.heat = '',
    this.status = '',
  });
  final String id;
  final String title;
  final Uri? cover;
  final String intro, heat, status;
  final int? episodeCount;
  final List<String> tags;
  Map<String, dynamic> toJson() => {
    'series_id': id,
    'title': title,
    if (cover != null) 'cover': cover.toString(),
    'video_desc': intro,
    if (episodeCount != null) 'episode_cnt': episodeCount,
    'categories': tags,
    'rec_text': heat,
    'status': status == '已完结'
        ? 2
        : status == '连载中'
        ? 1
        : 0,
  };

  factory ShortplaySeries.fromSearchJson(Map<String, dynamic> json) {
    final detail = json['video_detail'] is Map
        ? Map<String, dynamic>.from(json['video_detail'] as Map)
        : <String, dynamic>{};
    return ShortplaySeries.fromJson({
      ...json,
      'series_id':
          detail['series_id_str'] ?? detail['series_id'] ?? json['series_id'],
      'title': _text(
        detail['series_title'] ?? json['title'],
      ).replaceAll(RegExp(r'</?em>'), ''),
      'cover': json['cover'] ?? detail['series_cover'],
      'video_desc': detail['series_intro'],
      'episode_cnt': detail['episode_cnt'] ?? json['episode_cnt'],
      'status': detail['status'] ?? detail['series_status'],
    });
  }
  factory ShortplaySeries.fromJson(Map<String, dynamic> json) {
    final id = _text(json['series_id'] ?? json['book_id'] ?? json['id']);
    final title = _text(json['title'] ?? json['book_name'] ?? json['name']);
    if (id.isEmpty || title.isEmpty) throw const FormatException('目录字段无效');
    return ShortplaySeries(
      id: id,
      title: title,
      cover: _httpUri(json['cover'] ?? json['thumb_url']),
      intro: _text(
        json['video_desc'] ??
            json['intro'] ??
            json['description'] ??
            json['abstract'],
      ),
      episodeCount: int.tryParse(
        _text(json['episode_cnt'] ?? json['serial_count']),
      ),
      tags: List.unmodifiable(
        (json['categories'] is List
                ? json['categories'] as List
                : _text(json['tags']).split(','))
            .map(_text)
            .where((e) => e.isNotEmpty)
            .toSet(),
      ),
      heat: _text(json['rec_text'] ?? json['read_cnt_text']),
      status: switch (_text(json['status'])) {
        '1' => '连载中',
        '2' => '已完结',
        _ => '',
      },
    );
  }
}

class ShortplayEpisodeDirectory {
  const ShortplayEpisodeDirectory({required this.episodes, this.series});
  final List<ShortplayEpisode> episodes;
  final ShortplaySeries? series;

  ShortplaySeries mergeSeries(ShortplaySeries fallback) => ShortplaySeries(
    id: fallback.id,
    title: series?.title ?? fallback.title,
    cover: series?.cover ?? fallback.cover,
    intro: (series?.intro.isNotEmpty ?? false) ? series!.intro : fallback.intro,
    episodeCount: episodes.length,
    tags: (series?.tags.isNotEmpty ?? false) ? series!.tags : fallback.tags,
    heat: (series?.heat.isNotEmpty ?? false) ? series!.heat : fallback.heat,
    status: (series?.status.isNotEmpty ?? false)
        ? series!.status
        : fallback.status,
  );
}

enum ShortplayCategory {
  recommend('推荐'),
  live('真人剧'),
  comic('漫剧'),
  ai('AI剧');

  const ShortplayCategory(this.label);
  final String label;

  /// 红果没有可用的男频/女频筛选值，分类栏不再显示受众切换。
  bool get hasAudience => false;
}

enum ShortplayAudience {
  all('全部', 'all'),
  male('男频', 'male'),
  female('女频', 'female');

  const ShortplayAudience(this.label, this.value);
  final String label, value;
}

class ShortplayCursor {
  const ShortplayCursor(this.offset, this.sessionId);
  final int offset;
  final String sessionId;
}

class ShortplayCatalogPage {
  const ShortplayCatalogPage({required this.items, this.nextCursor});
  final List<ShortplaySeries> items;
  final ShortplayCursor? nextCursor;
}

class ShortplaySearchPage {
  const ShortplaySearchPage({required this.items, this.nextOffset});
  final List<ShortplaySeries> items;
  final int? nextOffset;
}

class ShortplayEpisode {
  const ShortplayEpisode({
    required this.seriesId,
    required this.videoId,
    required this.index,
    required this.title,
  });
  final String seriesId, videoId, title;
  final int index;
  // 接口 title 可能是整剧简介，界面以零基索引对应的集数标识选集。
  String get displayTitle => '第${index + 1}集';
  factory ShortplayEpisode.fromJson(
    String seriesId,
    int index,
    Map<String, dynamic> json,
  ) {
    final videoId = _text(
      json['item_id'] ?? json['video_id'] ?? json['videoId'],
    );
    if (seriesId.isEmpty || videoId.isEmpty || index < 0) {
      throw const FormatException('剧集字段无效');
    }
    final title = _text(json['title'] ?? json['name']);
    return ShortplayEpisode(
      seriesId: seriesId,
      videoId: videoId,
      index: index,
      title: title.isEmpty ? '第${index + 1}集' : title,
    );
  }
}

/// 临时播放参数，仅存内存；不提供序列化，不在字符串中展示秘密。
class ShortplayMediaSource {
  factory ShortplayMediaSource.local({
    required Uri file,
    required String definition,
    List<String> definitions = const [],
  }) {
    if (file.scheme != 'file') throw const FormatException('本地缓存地址无效');
    return ShortplayMediaSource(
      url: file,
      keyHex: '',
      codec: 'h264',
      definition: definition,
      definitions: definitions,
    );
  }
  const ShortplayMediaSource({
    required this.url,
    required this.keyHex,
    required this.codec,
    this.definition = '',
    this.definitions = const [],
  });
  final String definition;
  final List<String> definitions;
  final Uri url;
  final String keyHex, codec;
  bool get isLocal => url.scheme == 'file';
  @override
  String toString() => 'ShortplayMediaSource(敏感播放参数已隐藏)';
}
