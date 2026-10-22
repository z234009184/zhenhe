import 'package:zhenhe/app/data/favorite_record.dart';
import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/data/watch_analytics_entity.dart';
import 'package:zhenhe/app/services/watch_analytics_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final service = WatchAnalyticsService();
  final now = DateTime(2026, 8, 16, 15);

  MovieDetailEntity record({
    required int id,
    required String name,
    DateTime? watchedAt,
    int position = 0,
    int duration = 100,
    String? typeName,
    String? actors,
  }) {
    return MovieDetailEntity()
      ..vodId = id
      ..vodName = name
      ..historyTime = watchedAt?.millisecondsSinceEpoch ?? 0
      ..historyPosition = position
      ..historyDuration = duration
      ..typeName = typeName
      ..vodActor = actors;
  }

  WatchAnalytics analyze(
    List<MovieDetailEntity> records, {
    AnalyticsPeriod period = AnalyticsPeriod.month,
  }) {
    return service.analyzeHistory(
      records,
      period: period,
      now: now,
      buildContentKey: (entity) => entity.vodName!,
      isCompleted: (entity) =>
          entity.historyDuration > 0 &&
          entity.historyPosition / entity.historyDuration >= 0.95,
    );
  }

  test('按作品键保留最新记录并计算可信进度指标', () {
    final result = analyze([
      record(
        id: 1,
        name: '同一作品',
        watchedAt: DateTime(2026, 8, 14),
        position: 20,
      ),
      record(
        id: 2,
        name: '同一作品',
        watchedAt: DateTime(2026, 8, 15),
        position: 96,
      ),
      record(
        id: 3,
        name: '可续播',
        watchedAt: DateTime(2026, 8, 16),
        position: 30,
      ),
    ]);

    expect(result.totalRecords, 2);
    expect(result.completedCount, 1);
    expect(result.continuableCount, 1);
  });

  test('近 7 天和近 30 天使用包含今天的自然日边界', () {
    final records = [
      record(id: 1, name: '七天边界', watchedAt: DateTime(2026, 8, 10)),
      record(id: 2, name: '七天之外', watchedAt: DateTime(2026, 8, 9, 23, 59)),
      record(id: 3, name: '三十天边界', watchedAt: DateTime(2026, 7, 18)),
      record(id: 4, name: '三十天之外', watchedAt: DateTime(2026, 7, 17, 23, 59)),
    ];

    expect(analyze(records, period: AnalyticsPeriod.week).totalRecords, 1);
    expect(analyze(records).totalRecords, 3);
  });

  test('近 12 个月从 11 个月前月初开始', () {
    final result = analyze([
      record(id: 1, name: '边界内', watchedAt: DateTime(2025, 9, 1)),
      record(id: 2, name: '边界外', watchedAt: DateTime(2025, 8, 31, 23, 59)),
    ], period: AnalyticsPeriod.year);

    expect(result.totalRecords, 1);
    expect(result.activityBuckets, hasLength(12));
    expect(result.activityBuckets.first.start, DateTime(2025, 9));
  });

  test('全部时间保留无时间记录但不加入趋势', () {
    final result = analyze([
      record(id: 1, name: '旧数据'),
      record(id: 2, name: '有时间', watchedAt: DateTime(2026, 8, 1)),
    ], period: AnalyticsPeriod.all);

    expect(result.totalRecords, 2);
    expect(result.unknownTimeCount, 1);
    expect(
      result.activityBuckets.fold<int>(0, (sum, bucket) => sum + bucket.count),
      1,
    );
  });

  test('内容类型复用统一分类并保留其他类型', () {
    final result = analyze([
      record(id: 1, name: '电影', watchedAt: now, typeName: '动作电影'),
      record(id: 2, name: '动漫', watchedAt: now, typeName: '日本动漫'),
      record(id: 3, name: '未知', watchedAt: now, typeName: '特别内容'),
    ]);

    expect(result.recognizedContentTypeCount, 2);
    expect(
      result.contentTypeStats.map((stat) => stat.type),
      containsAll([
        MediaContentType.movie,
        MediaContentType.anime,
        MediaContentType.other,
      ]),
    );
  });

  test('演员兼容多种分隔符且单部作品内去重', () {
    final result = analyze([
      record(id: 1, name: '甲', watchedAt: now, actors: '张三，李四/张三；王五|赵六、钱七'),
      record(id: 2, name: '乙', watchedAt: now, actors: '张三,孙八'),
    ]);

    expect(result.actorStats.first.actor, '张三');
    expect(result.actorStats.first.count, 2);
    expect(result.actorStats.first.records, hasLength(2));
    expect(
      result.actorStats.where((stat) => stat.actor == '李四').single.count,
      1,
    );
  });

  test('全部时间在 24 个月内按月，超过 24 个月按年', () {
    final monthly = analyze([
      record(id: 1, name: '起点', watchedAt: DateTime(2025, 9, 1)),
      record(id: 2, name: '终点', watchedAt: DateTime(2026, 8, 1)),
    ], period: AnalyticsPeriod.all);
    final yearly = analyze([
      record(id: 3, name: '早期', watchedAt: DateTime(2023, 1, 1)),
      record(id: 4, name: '近期', watchedAt: DateTime(2026, 8, 1)),
    ], period: AnalyticsPeriod.all);

    expect(monthly.bucketGranularity, AnalyticsBucketGranularity.month);
    expect(yearly.bucketGranularity, AnalyticsBucketGranularity.year);
    expect(yearly.activityBuckets.map((bucket) => bucket.start.year), [
      2023,
      2024,
      2025,
      2026,
    ]);
  });
}
