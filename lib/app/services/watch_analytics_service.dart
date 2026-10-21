import '../data/favorite_record.dart';
import '../data/movie_detail_entity.dart';
import '../data/watch_analytics_entity.dart';

typedef AnalyticsContentKeyBuilder = String Function(MovieDetailEntity entity);
typedef AnalyticsCompletionChecker = bool Function(MovieDetailEntity entity);

class WatchAnalyticsService {
  WatchAnalytics analyzeHistory(
    Iterable<MovieDetailEntity> history, {
    required AnalyticsPeriod period,
    required DateTime now,
    required AnalyticsContentKeyBuilder buildContentKey,
    required AnalyticsCompletionChecker isCompleted,
  }) {
    final deduplicated = _deduplicate(history, buildContentKey);
    final range = _rangeFor(period, now);
    final records = deduplicated.where((entity) {
      if (period == AnalyticsPeriod.all) return true;
      if (entity.historyTime <= 0) return false;
      final watchedAt = _watchedAt(entity);
      return !watchedAt.isBefore(range.start!) && !watchedAt.isAfter(range.end);
    }).toList()..sort((a, b) => b.historyTime.compareTo(a.historyTime));

    final completedCount = records.where(isCompleted).length;
    final continuableCount = records.where((entity) {
      final hasStarted =
          entity.historyPosition > 0 || entity.historyPlayIndex > 0;
      return hasStarted && !isCompleted(entity);
    }).length;
    final unknownTimeCount = records
        .where((entity) => entity.historyTime <= 0)
        .length;
    final contentTypeStats = _analyzeContentTypes(records);
    final actorStats = _analyzeActors(records);
    final bucketResult = _buildActivityBuckets(records, period, range);

    return WatchAnalytics(
      period: period,
      records: List.unmodifiable(records),
      totalRecords: records.length,
      continuableCount: continuableCount,
      completedCount: completedCount,
      recognizedContentTypeCount: contentTypeStats
          .where((stat) => stat.type != MediaContentType.other)
          .length,
      unknownTimeCount: unknownTimeCount,
      contentTypeStats: List.unmodifiable(contentTypeStats),
      actorStats: List.unmodifiable(actorStats),
      activityBuckets: List.unmodifiable(bucketResult.buckets),
      bucketGranularity: bucketResult.granularity,
      startDate: range.start,
      endDate: range.end,
    );
  }

  List<MovieDetailEntity> _deduplicate(
    Iterable<MovieDetailEntity> history,
    AnalyticsContentKeyBuilder buildContentKey,
  ) {
    final latestByKey = <String, MovieDetailEntity>{};
    for (final entity in history) {
      final key = buildContentKey(entity);
      final current = latestByKey[key];
      if (current == null || entity.historyTime > current.historyTime) {
        latestByKey[key] = entity;
      }
    }
    return latestByKey.values.toList();
  }

  List<ContentTypeStats> _analyzeContentTypes(List<MovieDetailEntity> records) {
    final grouped = <MediaContentType, List<MovieDetailEntity>>{};
    for (final entity in records) {
      final type = FavoriteRecord.classify(entity);
      grouped.putIfAbsent(type, () => []).add(entity);
    }

    final stats =
        grouped.entries.map((entry) {
          return ContentTypeStats(
            type: entry.key,
            count: entry.value.length,
            percentage: records.isEmpty
                ? 0
                : entry.value.length / records.length,
            records: List.unmodifiable(entry.value),
          );
        }).toList()..sort((a, b) {
          final countCompare = b.count.compareTo(a.count);
          return countCompare != 0
              ? countCompare
              : a.type.index.compareTo(b.type.index);
        });
    return stats;
  }

  List<ActorStats> _analyzeActors(List<MovieDetailEntity> records) {
    final labels = <String, String>{};
    final grouped = <String, List<MovieDetailEntity>>{};
    final separator = RegExp(r'[,，、/|;；]+');

    for (final entity in records) {
      final actors = (entity.vodActor ?? '')
          .split(separator)
          .map((actor) => actor.trim())
          .where((actor) => actor.isNotEmpty);
      final seenInWork = <String>{};
      for (final actor in actors) {
        final normalized = actor.toLowerCase();
        if (!seenInWork.add(normalized)) continue;
        labels.putIfAbsent(normalized, () => actor);
        grouped.putIfAbsent(normalized, () => []).add(entity);
      }
    }

    final stats =
        grouped.entries.map((entry) {
          return ActorStats(
            actor: labels[entry.key]!,
            count: entry.value.length,
            records: List.unmodifiable(entry.value),
          );
        }).toList()..sort((a, b) {
          final countCompare = b.count.compareTo(a.count);
          return countCompare != 0 ? countCompare : a.actor.compareTo(b.actor);
        });
    return stats;
  }

  _BucketResult _buildActivityBuckets(
    List<MovieDetailEntity> records,
    AnalyticsPeriod period,
    _DateRange range,
  ) {
    final datedRecords = records
        .where((entity) => entity.historyTime > 0)
        .toList();
    if (datedRecords.isEmpty) {
      return const _BucketResult(
        granularity: AnalyticsBucketGranularity.day,
        buckets: [],
      );
    }

    late final AnalyticsBucketGranularity granularity;
    late DateTime cursor;
    late DateTime endExclusive;

    switch (period) {
      case AnalyticsPeriod.week:
      case AnalyticsPeriod.month:
        granularity = AnalyticsBucketGranularity.day;
        cursor = range.start!;
        endExclusive = _startOfDay(range.end).add(const Duration(days: 1));
        break;
      case AnalyticsPeriod.year:
        granularity = AnalyticsBucketGranularity.month;
        cursor = DateTime(range.start!.year, range.start!.month);
        endExclusive = _addMonths(DateTime(range.end.year, range.end.month), 1);
        break;
      case AnalyticsPeriod.all:
        final dates = datedRecords.map(_watchedAt).toList()..sort();
        final firstMonth = DateTime(dates.first.year, dates.first.month);
        final lastMonth = DateTime(dates.last.year, dates.last.month);
        final monthSpan =
            (lastMonth.year - firstMonth.year) * 12 +
            lastMonth.month -
            firstMonth.month +
            1;
        if (monthSpan <= 24) {
          granularity = AnalyticsBucketGranularity.month;
          cursor = firstMonth;
          endExclusive = _addMonths(lastMonth, 1);
        } else {
          granularity = AnalyticsBucketGranularity.year;
          cursor = DateTime(dates.first.year);
          endExclusive = DateTime(dates.last.year + 1);
        }
        break;
    }

    final buckets = <ActivityBucket>[];
    while (cursor.isBefore(endExclusive)) {
      final next = _nextBucket(cursor, granularity);
      final bucketStart = cursor;
      final matches = datedRecords.where((entity) {
        final watchedAt = _watchedAt(entity);
        return !watchedAt.isBefore(bucketStart) && watchedAt.isBefore(next);
      }).toList()..sort((a, b) => b.historyTime.compareTo(a.historyTime));
      buckets.add(
        ActivityBucket(
          start: bucketStart,
          endExclusive: next,
          label: _bucketLabel(bucketStart, granularity),
          records: List.unmodifiable(matches),
        ),
      );
      cursor = next;
    }
    return _BucketResult(granularity: granularity, buckets: buckets);
  }

  _DateRange _rangeFor(AnalyticsPeriod period, DateTime now) {
    final today = _startOfDay(now);
    switch (period) {
      case AnalyticsPeriod.week:
        return _DateRange(
          start: today.subtract(const Duration(days: 6)),
          end: now,
        );
      case AnalyticsPeriod.month:
        return _DateRange(
          start: today.subtract(const Duration(days: 29)),
          end: now,
        );
      case AnalyticsPeriod.year:
        return _DateRange(
          start: _addMonths(DateTime(now.year, now.month), -11),
          end: now,
        );
      case AnalyticsPeriod.all:
        return _DateRange(start: null, end: now);
    }
  }

  DateTime _watchedAt(MovieDetailEntity entity) =>
      DateTime.fromMillisecondsSinceEpoch(entity.historyTime);

  DateTime _startOfDay(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  DateTime _addMonths(DateTime date, int months) =>
      DateTime(date.year, date.month + months, 1);

  DateTime _nextBucket(DateTime date, AnalyticsBucketGranularity granularity) {
    switch (granularity) {
      case AnalyticsBucketGranularity.day:
        return date.add(const Duration(days: 1));
      case AnalyticsBucketGranularity.month:
        return _addMonths(date, 1);
      case AnalyticsBucketGranularity.year:
        return DateTime(date.year + 1);
    }
  }

  String _bucketLabel(DateTime date, AnalyticsBucketGranularity granularity) {
    switch (granularity) {
      case AnalyticsBucketGranularity.day:
        return '${date.month}/${date.day}';
      case AnalyticsBucketGranularity.month:
        return '${date.year}/${date.month}';
      case AnalyticsBucketGranularity.year:
        return '${date.year}';
    }
  }
}

class _DateRange {
  const _DateRange({required this.start, required this.end});

  final DateTime? start;
  final DateTime end;
}

class _BucketResult {
  const _BucketResult({required this.granularity, required this.buckets});

  final AnalyticsBucketGranularity granularity;
  final List<ActivityBucket> buckets;
}
