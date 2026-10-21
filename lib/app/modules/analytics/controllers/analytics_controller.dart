import 'dart:async';

import 'package:get/get.dart';

import '../../../../app_session.dart';
import '../../../data/movie_detail_entity.dart';
import '../../../data/watch_analytics_entity.dart';
import '../../../routes/app_pages.dart';
import '../../../services/history_service.dart';
import '../../../services/watch_analytics_service.dart';

typedef AnalyticsNavigator =
    Future<dynamic> Function(String route, {Object? arguments});

class AnalyticsController extends GetxController {
  AnalyticsController({
    required this.analyticsService,
    required this.historyService,
    required this.isLoggedIn,
    required this.requiresPrivacyUnlock,
    required this.requestPrivacyUnlock,
    required this.closePage,
    required this.navigate,
    this.accessAlreadyGranted = false,
    DateTime Function()? now,
  }) : now = now ?? DateTime.now;

  final WatchAnalyticsService analyticsService;
  final HistoryService historyService;
  final bool Function() isLoggedIn;
  final bool Function() requiresPrivacyUnlock;
  final Future<bool> Function() requestPrivacyUnlock;
  final void Function() closePage;
  final AnalyticsNavigator navigate;
  final bool accessAlreadyGranted;
  final DateTime Function() now;

  final Rx<WatchAnalytics?> analytics = Rx<WatchAnalytics?>(null);
  final Rx<AnalyticsPeriod> selectedPeriod = AnalyticsPeriod.month.obs;
  final RxBool isInitialLoading = true.obs;
  final RxBool isRefreshing = false.obs;
  final RxBool accessDenied = false.obs;

  List<MovieDetailEntity> _history = [];
  int _refreshGeneration = 0;
  bool _initialized = false;
  bool _closed = false;

  bool get hasAnyHistory => _history.isNotEmpty;

  @override
  void onReady() {
    super.onReady();
    unawaited(initialize());
  }

  Future<void> initialize() async {
    if (_initialized || _closed) return;
    _initialized = true;

    if (!accessAlreadyGranted && requiresPrivacyUnlock()) {
      final unlocked = await requestPrivacyUnlock();
      if (_closed) return;
      if (!unlocked) {
        accessDenied.value = true;
        isInitialLoading.value = false;
        closePage();
        return;
      }
    }

    _history = historyService.getHistoryList();
    _recalculate();
    isInitialLoading.value = false;

    if (isLoggedIn()) {
      await refreshFromRemote();
    }
  }

  Future<void> refreshFromRemote() async {
    final generation = ++_refreshGeneration;
    isRefreshing.value = true;
    try {
      await historyService.refreshHistoryFromRemote();
      if (_closed || generation != _refreshGeneration) return;
      _history = historyService.getHistoryList();
      _recalculate();
    } catch (error) {
      logger.w('刷新观影分析数据失败: $error');
    } finally {
      if (!_closed && generation == _refreshGeneration) {
        isRefreshing.value = false;
      }
    }
  }

  void changePeriod(AnalyticsPeriod period) {
    if (selectedPeriod.value == period) return;
    selectedPeriod.value = period;
    _recalculate();
  }

  void showAllPeriod() => changePeriod(AnalyticsPeriod.all);

  Future<void> openRecord(MovieDetailEntity entity) async {
    if (entity.isShortDrama) {
      await navigate(
        Routes.SHORT_DRAMA_EPISODE,
        arguments: {
          'drama': entity,
          'startEpisodeIndex': entity.historyPlayIndex,
          'startPosition': entity.historyPosition,
        },
      );
      return;
    }
    await navigate(Routes.VIDEO_DETAIL, arguments: entity);
  }

  String episodeLabel(MovieDetailEntity entity) =>
      historyService.formatHistoryEpisodeLabel(entity);

  String progressLabel(MovieDetailEntity entity) =>
      historyService.formatHistoryProgressSummary(entity);

  String lastWatchLabel(MovieDetailEntity entity) =>
      historyService.formatLastWatchTime(entity);

  double progressPercent(MovieDetailEntity entity) =>
      historyService.calculateWatchProgressPercent(entity);

  void _recalculate() {
    if (_closed) return;
    analytics.value = analyticsService.analyzeHistory(
      _history,
      period: selectedPeriod.value,
      now: now(),
      buildContentKey: historyService.buildContentKey,
      isCompleted: historyService.isHistoryCompleted,
    );
  }

  @override
  void onClose() {
    _closed = true;
    _refreshGeneration++;
    super.onClose();
  }
}
