import 'favorite_record.dart';
import 'movie_detail_entity.dart';

enum AnalyticsPeriod {
  week('近 7 天'),
  month('近 30 天'),
  year('近 12 个月'),
  all('全部');

  const AnalyticsPeriod(this.label);

  final String label;
}

enum AnalyticsBucketGranularity { day, month, year }

class WatchAnalytics {
  const WatchAnalytics({
    required this.period,
    required this.records,
    required this.totalRecords,
    required this.continuableCount,
    required this.completedCount,
    required this.recognizedContentTypeCount,
    required this.unknownTimeCount,
    required this.contentTypeStats,
    required this.actorStats,
    required this.activityBuckets,
    required this.bucketGranularity,
    required this.startDate,
    required this.endDate,
  });

  final AnalyticsPeriod period;
  final List<MovieDetailEntity> records;
  final int totalRecords;
  final int continuableCount;
  final int completedCount;
  final int recognizedContentTypeCount;
  final int unknownTimeCount;
  final List<ContentTypeStats> contentTypeStats;
  final List<ActorStats> actorStats;
  final List<ActivityBucket> activityBuckets;
  final AnalyticsBucketGranularity bucketGranularity;
  final DateTime? startDate;
  final DateTime endDate;

  bool get isEmpty => totalRecords == 0;

  String get summary {
    if (isEmpty) return '${period.label}暂无可分析的观看记录';
    final topType = contentTypeStats.isEmpty
        ? null
        : contentTypeStats.first.type.label;
    final typeText = topType == null ? '' : '，以$topType为主';
    return '${period.label}有 $totalRecords 部作品的最近观看记录$typeText，'
        '$continuableCount 部可继续播放';
  }
}

class ContentTypeStats {
  const ContentTypeStats({
    required this.type,
    required this.count,
    required this.percentage,
    required this.records,
  });

  final MediaContentType type;
  final int count;
  final double percentage;
  final List<MovieDetailEntity> records;
}

class ActorStats {
  const ActorStats({
    required this.actor,
    required this.count,
    required this.records,
  });

  final String actor;
  final int count;
  final List<MovieDetailEntity> records;
}

class ActivityBucket {
  const ActivityBucket({
    required this.start,
    required this.endExclusive,
    required this.label,
    required this.records,
  });

  final DateTime start;
  final DateTime endExclusive;
  final String label;
  final List<MovieDetailEntity> records;

  int get count => records.length;
}
