import 'dart:async';

import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/data/watch_analytics_entity.dart';
import 'package:zhenhe/app/modules/analytics/controllers/analytics_controller.dart';
import 'package:zhenhe/app/routes/app_pages.dart';
import 'package:zhenhe/app/services/history_service.dart';
import 'package:zhenhe/app/services/watch_analytics_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 8, 16, 12);

  MovieDetailEntity record({
    required int id,
    required DateTime watchedAt,
    bool isShortDrama = false,
  }) {
    return MovieDetailEntity()
      ..vodId = id
      ..vodName = '作品$id'
      ..historyTime = watchedAt.millisecondsSinceEpoch
      ..historyPosition = 20
      ..historyDuration = 100
      ..historyPlayIndex = 2
      ..isShortDrama = isShortDrama;
  }

  AnalyticsController buildController({
    required _FakeHistoryService historyService,
    bool loggedIn = false,
    bool privacyRequired = false,
    bool accessAlreadyGranted = true,
    Future<bool> Function()? requestUnlock,
    void Function()? closePage,
    AnalyticsNavigator? navigate,
  }) {
    return AnalyticsController(
      analyticsService: WatchAnalyticsService(),
      historyService: historyService,
      isLoggedIn: () => loggedIn,
      requiresPrivacyUnlock: () => privacyRequired,
      requestPrivacyUnlock: requestUnlock ?? () async => true,
      closePage: closePage ?? () {},
      navigate: navigate ?? (route, {arguments}) async => null,
      accessAlreadyGranted: accessAlreadyGranted,
      now: () => now,
    );
  }

  test('默认近 30 天并优先展示本地记录', () async {
    final refreshCompleter = Completer<void>();
    final historyService = _FakeHistoryService(
      records: [record(id: 1, watchedAt: DateTime(2026, 8, 15))],
      refreshCompleter: refreshCompleter,
      refreshedRecords: [
        record(id: 1, watchedAt: DateTime(2026, 8, 15)),
        record(id: 2, watchedAt: DateTime(2026, 8, 16)),
      ],
    );
    final controller = buildController(
      historyService: historyService,
      loggedIn: true,
    );

    final initializeFuture = controller.initialize();
    await Future<void>.delayed(Duration.zero);

    expect(controller.selectedPeriod.value, AnalyticsPeriod.month);
    expect(controller.analytics.value?.totalRecords, 1);
    expect(controller.isInitialLoading.value, isFalse);
    expect(controller.isRefreshing.value, isTrue);

    refreshCompleter.complete();
    await initializeFuture;
    expect(controller.analytics.value?.totalRecords, 2);
    expect(controller.isRefreshing.value, isFalse);
  });

  test('远端刷新期间切换周期后只展示当前周期', () async {
    final refreshCompleter = Completer<void>();
    final historyService = _FakeHistoryService(
      records: [record(id: 1, watchedAt: DateTime(2026, 8, 1))],
      refreshCompleter: refreshCompleter,
      refreshedRecords: [record(id: 2, watchedAt: DateTime(2026, 8, 16))],
    );
    final controller = buildController(
      historyService: historyService,
      loggedIn: true,
    );

    final initializeFuture = controller.initialize();
    await Future<void>.delayed(Duration.zero);
    controller.changePeriod(AnalyticsPeriod.week);
    expect(controller.analytics.value?.totalRecords, 0);

    refreshCompleter.complete();
    await initializeFuture;
    expect(controller.selectedPeriod.value, AnalyticsPeriod.week);
    expect(controller.analytics.value?.period, AnalyticsPeriod.week);
    expect(controller.analytics.value?.totalRecords, 1);
  });

  test('直接入口解锁失败时不读取历史并关闭页面', () async {
    final historyService = _FakeHistoryService(
      records: [record(id: 1, watchedAt: now)],
    );
    var closed = false;
    final controller = buildController(
      historyService: historyService,
      privacyRequired: true,
      accessAlreadyGranted: false,
      requestUnlock: () async => false,
      closePage: () => closed = true,
    );

    await controller.initialize();

    expect(historyService.readCount, 0);
    expect(controller.accessDenied.value, isTrue);
    expect(closed, isTrue);
  });

  test('历史页已授权入口不会重复请求解锁', () async {
    final historyService = _FakeHistoryService(records: []);
    var unlockRequests = 0;
    final controller = buildController(
      historyService: historyService,
      privacyRequired: true,
      accessAlreadyGranted: true,
      requestUnlock: () async {
        unlockRequests++;
        return true;
      },
    );

    await controller.initialize();

    expect(unlockRequests, 0);
    expect(historyService.readCount, 1);
  });

  test('普通影视和短剧沿用各自续播路由参数', () async {
    final historyService = _FakeHistoryService(records: []);
    final navigations = <({String route, Object? arguments})>[];
    final controller = buildController(
      historyService: historyService,
      navigate: (route, {arguments}) async {
        navigations.add((route: route, arguments: arguments));
      },
    );
    final movie = record(id: 1, watchedAt: now);
    final drama = record(id: 2, watchedAt: now, isShortDrama: true);

    await controller.openRecord(movie);
    await controller.openRecord(drama);

    expect(navigations.first.route, Routes.VIDEO_DETAIL);
    expect(navigations.first.arguments, same(movie));
    expect(navigations.last.route, Routes.SHORT_DRAMA_EPISODE);
    final dramaArguments = navigations.last.arguments! as Map;
    expect(dramaArguments['drama'], same(drama));
    expect(dramaArguments['startEpisodeIndex'], 2);
    expect(dramaArguments['startPosition'], 20);
  });
}

class _FakeHistoryService extends HistoryService {
  _FakeHistoryService({
    required List<MovieDetailEntity> records,
    this.refreshCompleter,
    this.refreshedRecords,
  }) : _records = records;

  List<MovieDetailEntity> _records;
  final Completer<void>? refreshCompleter;
  final List<MovieDetailEntity>? refreshedRecords;
  int readCount = 0;

  @override
  List<MovieDetailEntity> getHistoryList() {
    readCount++;
    return List.of(_records);
  }

  @override
  Future<void> refreshHistoryFromRemote() async {
    await refreshCompleter?.future;
    if (refreshedRecords != null) {
      _records = List.of(refreshedRecords!);
    }
  }

  @override
  String buildContentKey(MovieDetailEntity entity) => entity.vodName!;

  @override
  bool isHistoryCompleted(MovieDetailEntity entity) =>
      entity.historyDuration > 0 &&
      entity.historyPosition / entity.historyDuration >= 0.95;
}
