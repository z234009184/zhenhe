import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../app_session.dart';
import '../../../data/movie_detail_entity.dart';
import '../../../routes/app_pages.dart';

class HistoryController extends GetxController {
  final TextEditingController searchController = TextEditingController();

  List<MovieDetailEntity> historyList = [];
  bool isClearing = false;

  List<MovieDetailEntity> get visibleHistoryList => filterHistory(
    deduplicateHistory(historyList, app.historyService.buildContentKey),
    searchController.text,
  );

  MovieDetailEntity? get latestPlayableHistory {
    for (final entity in visibleHistoryList) {
      if (entity.getEpisodeList().isNotEmpty) return entity;
    }
    return null;
  }

  int get unfinishedCount {
    return app.historyService.countUnfinishedHistory(historyList);
  }

  Future<void> fetchHistoryList() async {
    historyList = app.historyService.getHistoryList();
    update();

    if (app.isLogin()) {
      await app.historyService.refreshHistoryFromRemote();
      historyList = app.historyService.getHistoryList();
      update();
    }
  }

  void updateSearchQuery(String _) => update();

  void clearSearch() {
    searchController.clear();
    update();
  }

  void jumpVideoDetail(MovieDetailEntity entity) {
    if (entity.isShortDrama) {
      Get.toNamed(
        Routes.SHORT_DRAMA_EPISODE,
        arguments: {
          'drama': entity,
          'startEpisodeIndex': entity.historyPlayIndex,
          'startPosition': entity.historyPosition,
        },
      );
    } else {
      Get.toNamed(Routes.VIDEO_DETAIL, arguments: entity);
    }
  }

  Future<void> clearAllHistory() async {
    if (isClearing) return;

    try {
      isClearing = true;
      update();
      await app.historyService.clearHistory();
      historyList = [];
      update();
    } finally {
      isClearing = false;
      update();
    }
  }

  static List<MovieDetailEntity> deduplicateHistory(
    Iterable<MovieDetailEntity> records,
    String Function(MovieDetailEntity entity) buildKey,
  ) {
    final grouped = <String, MovieDetailEntity>{};
    for (final entity in records) {
      final key = buildKey(entity);
      final current = grouped[key];
      if (current == null || entity.historyTime > current.historyTime) {
        grouped[key] = entity;
      }
    }
    final result = grouped.values.toList()
      ..sort((a, b) => b.historyTime.compareTo(a.historyTime));
    return result;
  }

  static List<MovieDetailEntity> filterHistory(
    Iterable<MovieDetailEntity> records,
    String query,
  ) {
    final normalized = query.trim().toLowerCase();
    final result = records.where((entity) {
      if (normalized.isEmpty) return true;
      final episodes = entity.getEpisodeList();
      final safeIndex = entity.historyPlayIndex.clamp(
        0,
        episodes.isEmpty ? 0 : episodes.length - 1,
      );
      final episodeName = episodes.isEmpty ? '' : episodes[safeIndex].name;
      final searchable = [
        entity.vodName,
        entity.vodSub,
        entity.vodYear,
        entity.typeName,
        entity.vodClass,
        episodeName,
      ].whereType<String>().join(' ').toLowerCase();
      return searchable.contains(normalized);
    }).toList()..sort((a, b) => b.historyTime.compareTo(a.historyTime));
    return result;
  }

  @override
  void onReady() {
    super.onReady();
    _checkLock();
  }

  @override
  void onClose() {
    searchController.dispose();
    super.onClose();
  }

  Future<void> _checkLock() async {
    if (app.isPrivacyLockEnabled.value && app.isRequireLockOnHistory.value) {
      final res = await Get.toNamed(
        Routes.APP_LOCK,
        arguments: {'mode': 'unlock', 'canPop': true},
      );
      if (res != true) {
        Get.back();
        return;
      }
    }
    await fetchHistoryList();
  }
}
