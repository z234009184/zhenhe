import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/generated/json/base/json_field.dart';
import 'package:zhenhe/generated/json/merged_movie_entity.g.dart';

/// 合并后的影片实体
///
/// 用于聚合同一影片的多个播放源信息,实现搜索结果智能合并。
/// 通过豆瓣ID或名称相似度判断是否为同一影片。
@JsonSerializable()
class MergedMovieEntity {
  // === 主影片信息(从最优源选取) ===

  /// 影片名称
  @JSONField(name: "vod_name")
  String? vodName;

  /// 海报图片URL
  @JSONField(name: "vod_pic")
  String? vodPic;

  /// 演员列表
  @JSONField(name: "vod_actor")
  String? vodActor;

  /// 导演
  @JSONField(name: "vod_director")
  String? vodDirector;

  /// 简介/剧情
  @JSONField(name: "vod_content")
  String? vodContent;

  /// 年份
  @JSONField(name: "vod_year")
  String? vodYear;

  /// 地区
  @JSONField(name: "vod_area")
  String? vodArea;

  /// 分类/类型
  @JSONField(name: "vod_class")
  String? vodClass;

  /// 语言
  @JSONField(name: "vod_lang")
  String? vodLang;

  /// 豆瓣ID(用于去重和匹配)
  @JSONField(name: "vod_douban_id")
  int? vodDoubanId;

  /// 豆瓣评分
  @JSONField(name: "vod_douban_score")
  String? vodDoubanScore;

  /// 备注信息(如:更新至第10集)
  @JSONField(name: "vod_remarks")
  String? vodRemarks;

  // === 多源信息 ===

  /// 所有播放源列表
  @JSONField(serialize: false, deserialize: false)
  List<MovieDetailEntity> sources = [];

  /// 主播放源(默认推荐的源)
  @JSONField(serialize: false, deserialize: false)
  MovieDetailEntity? primarySource;

  // === 统计信息 ===

  /// 总源数
  @JSONField(serialize: false, deserialize: false)
  int totalSources = 0;

  /// 最大剧集数(所有源中剧集最多的)
  @JSONField(serialize: false, deserialize: false)
  int maxEpisodes = 0;

  // === 匹配信息 ===

  /// 匹配质量
  @JSONField(serialize: false, deserialize: false)
  MatchQuality matchQuality = MatchQuality.unknown;

  MergedMovieEntity();

  factory MergedMovieEntity.fromJson(Map<String, dynamic> json) =>
      $MergedMovieEntityFromJson(json);

  Map<String, dynamic> toJson() => $MergedMovieEntityToJson(this);

  @override
  String toString() {
    // 避免循环引用,不直接序列化sources列表
    return 'MergedMovieEntity(vodName: $vodName, totalSources: $totalSources, maxEpisodes: $maxEpisodes)';
  }

  // === 辅助方法 ===

  /// 获取豆瓣ID (别名getter,方便访问)
  int? get doubanId => vodDoubanId;

  /// 获取所有源 (别名getter,方便访问)
  List<MovieDetailEntity> get allSources => sources;

  /// 按优先级排序所有源
  ///
  /// 排序规则:
  /// 1. flag从大到小，越大优先级越高
  /// 2. 剧集数多的优先
  void sortSourcesByPriority() {
    _sortSourcesByPriority({});
  }

  void _sortSourcesByPriority(Map<MovieDetailEntity, int> episodeCounts) {
    sources.sort((a, b) {
      // 1. flag从大到小排序
      if (a.flag != b.flag) return b.flag.compareTo(a.flag);

      // 2. 剧集数多的优先
      final aEpisodes = episodeCounts.putIfAbsent(
        a,
        () => a.getEpisodeList().length,
      );
      final bEpisodes = episodeCounts.putIfAbsent(
        b,
        () => b.getEpisodeList().length,
      );
      if (aEpisodes != bEpisodes) return bEpisodes.compareTo(aEpisodes);

      return 0;
    });
  }

  /// 选择最优主源
  ///
  /// 自动选择最优的播放源作为主源,并从主源复制基本信息
  void selectPrimarySource() {
    if (sources.isEmpty) return;

    // 同一次排序和统计复用解析结果，不跨次缓存可变的播放源数据。
    final episodeCounts = <MovieDetailEntity, int>{
      for (final source in sources) source: source.getEpisodeList().length,
    };
    _sortSourcesByPriority(episodeCounts);

    // 选择第一个作为主源
    primarySource = sources.first;

    // 从主源复制基本信息
    vodName = primarySource!.vodName;
    vodPic = primarySource!.vodPic;
    vodActor = primarySource!.vodActor;
    vodDirector = primarySource!.vodDirector;
    vodContent = primarySource!.vodContent;
    vodYear = primarySource!.vodYear;
    vodArea = primarySource!.vodArea;
    vodClass = primarySource!.vodClass;
    vodLang = primarySource!.vodLang;
    vodDoubanId = primarySource!.vodDoubanId;
    vodDoubanScore = primarySource!.vodDoubanScore;
    vodRemarks = primarySource!.vodRemarks;

    // 更新统计信息
    totalSources = sources.length;
    maxEpisodes = episodeCounts.values.reduce((a, b) => a > b ? a : b);
  }

  /// 获取所有源的剧集数统计
  ///
  /// 返回Map: {源名称: 剧集数}
  Map<String, int> getEpisodeStats() {
    Map<String, int> stats = {};
    for (var source in sources) {
      stats[source.sourceName] = source.getEpisodeList().length;
    }
    return stats;
  }

  /// 获取源名称列表(用于UI展示)
  ///
  /// 示例: ["卧龙资源", "天空资源", "量子资源"]
  List<String> getSourceNames() {
    return sources.map((s) => s.sourceName).toList();
  }

  /// 获取源名称预览字符串(最多显示3个)
  ///
  /// 示例: "卧龙·天空·量子..."
  String getSourceNamesPreview({int maxCount = 3}) {
    if (sources.isEmpty) return '';

    final names = sources.take(maxCount).map((s) => s.sourceName).toList();
    String preview = names.join('·');

    if (sources.length > maxCount) {
      preview += '...';
    }

    return preview;
  }

  /// 是否包含高优先级源
  bool get hasPrioritySource => sources.any((source) => source.flag >= 100);

  /// 获取搜索结果卡片中用于扫读的元信息标签
  List<String> getMetaTags({int maxCount = 4}) {
    final tags = <String>[];

    void addTag(String? value) {
      final text = value?.trim();
      if (text == null || text.isEmpty || text == '--') return;
      if (tags.contains(text)) return;
      tags.add(text);
    }

    addTag(vodYear);
    addTag(vodArea);

    final classText = vodClass?.trim();
    if (classText != null && classText.isNotEmpty) {
      for (final item in classText.split(RegExp(r'[,，/、\s]+'))) {
        addTag(item);
        if (tags.length >= maxCount) break;
      }
    }

    if (tags.length < maxCount) {
      addTag(vodLang);
    }

    return tags.take(maxCount).toList();
  }

  /// 获取搜索结果卡片中的源摘要
  String getSourceSummary({int previewCount = 2}) {
    final parts = <String>[];
    final sourceCount = _effectiveSourceCount;
    final episodeCount = _effectiveMaxEpisodes;

    if (sourceCount > 0) {
      parts.add('$sourceCount 个源');
    }
    if (episodeCount > 0) {
      parts.add('最多 $episodeCount 集');
    }

    final sourcePreview = getSourceNamesPreview(maxCount: previewCount);
    if (sourcePreview.isNotEmpty) {
      parts.add(sourcePreview);
    }

    return parts.join(' · ');
  }

  /// 获取搜索结果排序和推荐的简短原因
  List<String> getMatchReasons({String keyword = '', int maxCount = 4}) {
    final reasons = <String>[];

    void addReason(String value) {
      final text = value.trim();
      if (text.isEmpty || reasons.contains(text)) return;
      reasons.add(text);
    }

    final normalizedKeyword = _normalizeForReason(keyword);
    final normalizedTitle = _normalizeForReason(vodName ?? '');
    if (normalizedKeyword.isNotEmpty && normalizedTitle.isNotEmpty) {
      if (normalizedTitle == normalizedKeyword) {
        addReason('片名完全匹配');
      } else if (normalizedTitle.startsWith(normalizedKeyword)) {
        addReason('片名前缀匹配');
      } else if (normalizedTitle.contains(normalizedKeyword)) {
        addReason('片名包含关键词');
      } else if (normalizedKeyword.contains(normalizedTitle)) {
        addReason('片名匹配');
      }
    }

    final year = (vodYear ?? '').trim();
    if (year.isNotEmpty && keyword.contains(year)) {
      addReason('年份匹配');
    }

    final sourceCount = _effectiveSourceCount;
    if (sourceCount > 1) {
      addReason('$sourceCount个源');
    }

    final episodeCount = _effectiveMaxEpisodes;
    if (episodeCount > 1) {
      addReason('集数更完整');
    }

    if (hasPrioritySource) {
      addReason('高优先源');
    }

    if (reasons.isEmpty && matchQuality != MatchQuality.unknown) {
      addReason(matchQuality.description);
    }

    return reasons.take(maxCount).toList();
  }

  int get _effectiveSourceCount {
    if (totalSources > 0) {
      return totalSources;
    }
    return sources.length;
  }

  int get _effectiveMaxEpisodes {
    if (maxEpisodes > 0) {
      return maxEpisodes;
    }
    if (sources.isEmpty) {
      return 0;
    }
    return sources
        .map((source) => source.getEpisodeList().length)
        .fold<int>(0, (max, count) => count > max ? count : max);
  }

  String _normalizeForReason(String value) {
    return value.toLowerCase().replaceAll(RegExp(r'\s+'), '').trim();
  }

  /// 根据源名称获取对应的MovieDetailEntity
  MovieDetailEntity? getSourceByName(String sourceName) {
    try {
      return sources.firstWhere((s) => s.sourceName == sourceName);
    } catch (e) {
      return null;
    }
  }

  /// 判断是否包含指定的源
  bool hasSource(String sourceName) {
    return sources.any((s) => s.sourceName == sourceName);
  }
}

/// 匹配质量枚举
///
/// 用于标识合并结果的匹配质量,帮助用户识别搜索结果的准确性
enum MatchQuality {
  /// 完美匹配: 豆瓣ID匹配 + 名称相似度>90%
  perfect,

  /// 高质量匹配: 豆瓣ID匹配 OR 名称相似度>90%
  high,

  /// 中等匹配: 名称相似度>70%
  medium,

  /// 低质量匹配: 名称相似度>50%
  low,

  /// 未知: 无法判断匹配质量
  unknown,
}

/// 匹配质量扩展方法
extension MatchQualityExtension on MatchQuality {
  /// 获取匹配质量的中文描述
  String get description {
    switch (this) {
      case MatchQuality.perfect:
        return '完美匹配';
      case MatchQuality.high:
        return '高质量匹配';
      case MatchQuality.medium:
        return '中等匹配';
      case MatchQuality.low:
        return '低质量匹配';
      case MatchQuality.unknown:
        return '未知';
    }
  }

  /// 获取匹配质量对应的图标
  String get icon {
    switch (this) {
      case MatchQuality.perfect:
        return '✨';
      case MatchQuality.high:
        return '⭐';
      case MatchQuality.medium:
        return '🔸';
      case MatchQuality.low:
        return '⚠️';
      case MatchQuality.unknown:
        return '❓';
    }
  }
}
