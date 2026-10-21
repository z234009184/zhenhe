import 'shortplay_models.dart';

/// 只保存内容身份与进度，不含播放地址或解密参数。
class ShortplayPlaybackRecord {
  const ShortplayPlaybackRecord({
    required this.series,
    required this.episodeId,
    required this.episodeIndex,
    required this.episodeCount,
    required this.positionMs,
    required this.durationMs,
    required this.updatedAtMs,
  });
  final ShortplaySeries series;
  final String episodeId;
  final int episodeIndex, episodeCount, positionMs, durationMs, updatedAtMs;

  /// 已落盘的记录身份，保持旧值以免历史与续播失效；与当前数据源无关。
  static const source = 'weeou_shortplay';
  Map<String, dynamic> toJson() => {
    'source': source,
    'series': series.toJson(),
    'episodeId': episodeId,
    'episodeIndex': episodeIndex,
    'episodeCount': episodeCount,
    'positionMs': positionMs,
    'durationMs': durationMs,
    'updatedAtMs': updatedAtMs,
  };
  factory ShortplayPlaybackRecord.fromJson(Map<String, dynamic> json) {
    int number(String key) => int.tryParse('${json[key]}') ?? 0;
    final index = number('episodeIndex'), count = number('episodeCount');
    final id = '${json['episodeId'] ?? ''}';
    if (json['source'] != source ||
        id.isEmpty ||
        index < 0 ||
        count <= 0 ||
        index >= count ||
        json['series'] is! Map) {
      throw const FormatException('短剧记录字段无效');
    }
    final duration = number('durationMs').clamp(0, 0x7fffffff);
    return ShortplayPlaybackRecord(
      series: ShortplaySeries.fromJson(
        Map<String, dynamic>.from(json['series'] as Map),
      ),
      episodeId: id,
      episodeIndex: index,
      episodeCount: count,
      positionMs: number(
        'positionMs',
      ).clamp(0, duration > 0 ? duration : 0x7fffffff),
      durationMs: duration,
      updatedAtMs: number('updatedAtMs').clamp(0, 0x7fffffffffffffff),
    );
  }
}

class ShortplayPlayerRequest {
  const ShortplayPlayerRequest({
    required this.series,
    this.episodeId,
    this.episodeIndex,
    this.initialPositionMs,
    this.resumeRecord,
    this.offlineOnly = false,
    this.cachedDefinition,
  });
  final ShortplaySeries series;
  final String? episodeId;
  final int? episodeIndex, initialPositionMs;
  final ShortplayPlaybackRecord? resumeRecord;
  final bool offlineOnly;
  final String? cachedDefinition;
}

class ShortplayResumeTarget {
  const ShortplayResumeTarget(this.index, this.positionMs);
  final int index, positionMs;
}

ShortplayResumeTarget resolveShortplayResume(
  List<ShortplayEpisode> episodes, {
  ShortplayPlaybackRecord? record,
  String? episodeId,
  int? episodeIndex,
  int? initialPositionMs,
}) {
  if (episodes.isEmpty) return const ShortplayResumeTarget(-1, 0);
  final explicit = episodeId != null || episodeIndex != null;
  final saved = record != null && record.series.id == episodes.first.seriesId
      ? record
      : null;
  final id = explicit ? episodeId : saved?.episodeId;
  final found = id == null ? -1 : episodes.indexWhere((e) => e.videoId == id);
  final fallback = (explicit ? episodeIndex : saved?.episodeIndex) ?? 0;
  var index = found >= 0 ? found : fallback.clamp(0, episodes.length - 1);
  var position = explicit
      ? (initialPositionMs ?? 0).clamp(0, 0x7fffffff)
      : found >= 0
      ? saved!.positionMs
      : 0;
  if (!explicit &&
      found >= 0 &&
      saved!.durationMs > 0 &&
      position >= saved.durationMs) {
    if (index < episodes.length - 1) index++;
    position = 0;
  }
  return ShortplayResumeTarget(index, position);
}
