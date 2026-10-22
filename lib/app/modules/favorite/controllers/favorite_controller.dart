import 'package:zhenhe/app/data/favorite_record.dart';
import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../app_session.dart';
import '../../../routes/app_pages.dart';
import '../../../services/favorite_service.dart';

enum FavoriteViewFilter { all, continuable, unwatched }

enum FavoriteSortOrder { newest, oldest }

class FavoriteController extends GetxController
    with StateMixin<List<FavoriteRecord>> {
  final TextEditingController searchController = TextEditingController();

  List<FavoriteRecord> favoriteList = [];
  FavoriteViewFilter selectedFilter = FavoriteViewFilter.all;
  MediaContentType selectedContentType = MediaContentType.all;
  FavoriteSortOrder sortOrder = FavoriteSortOrder.newest;
  bool isClearing = false;
  Map<String, MovieDetailEntity> _historyByKey = {};

  @override
  void onInit() {
    super.onInit();
    fetchFavoriteList();
  }

  @override
  void onClose() {
    searchController.dispose();
    super.onClose();
  }

  Future<void> fetchFavoriteList() async {
    if (favoriteList.isEmpty) {
      change(favoriteList, status: RxStatus.loading());
    }
    favoriteList = deduplicateRecords(
      await app.favoriteService.getFavoriteList(),
    );
    _refreshHistoryMap();
    _refreshView();
  }

  void onJumpVideoDetailPage(MovieDetailEntity entity) {
    Get.toNamed(Routes.VIDEO_DETAIL, arguments: buildPlaybackEntity(entity));
  }

  void selectFilter(FavoriteViewFilter filter) {
    selectedFilter = filter;
    _refreshView();
  }

  void selectContentType(MediaContentType type) {
    selectedContentType = type;
    _refreshView();
  }

  void selectSortOrder(FavoriteSortOrder order) {
    sortOrder = order;
    _refreshView();
  }

  void updateSearchQuery(String _) => _refreshView();

  void clearSearch() {
    searchController.clear();
    _refreshView();
  }

  Future<void> deleteFavorite(MovieDetailEntity entity) async {
    await app.favoriteService.deleteFavorite(entity);
    await fetchFavoriteList();
  }

  Future<bool> clearAllFavorites() async {
    if (isClearing || favoriteList.isEmpty) return false;

    isClearing = true;
    _refreshView();
    try {
      await app.favoriteService.clearFavorites();
      favoriteList = [];
      ToastUtil.show('已清空全部收藏');
      _refreshView();
      return true;
    } catch (error) {
      logger.w('清空收藏失败: $error');
      ToastUtil.show(error is StateError ? error.message : '清空收藏失败，请稍后重试');
      return false;
    } finally {
      isClearing = false;
      _refreshView();
    }
  }

  List<FavoriteRecord> get visibleFavoriteList => filterRecords(
    records: favoriteList,
    query: searchController.text,
    contentType: selectedContentType,
    viewFilter: selectedFilter,
    sortOrder: sortOrder,
    hasStarted: (record) => hasStarted(record.entity),
    canContinue: (record) => canContinue(record.entity),
  );

  bool get hasActiveFilters =>
      searchController.text.trim().isNotEmpty ||
      selectedContentType != MediaContentType.all ||
      selectedFilter != FavoriteViewFilter.all;

  int get continuableCount =>
      favoriteList.where((record) => canContinue(record.entity)).length;

  int get unwatchedCount =>
      favoriteList.where((record) => !hasStarted(record.entity)).length;

  String filterLabel(FavoriteViewFilter filter) {
    switch (filter) {
      case FavoriteViewFilter.all:
        return '全部';
      case FavoriteViewFilter.continuable:
        return '可继续';
      case FavoriteViewFilter.unwatched:
        return '未开看';
    }
  }

  String filterCountLabel(FavoriteViewFilter filter) {
    switch (filter) {
      case FavoriteViewFilter.all:
        return favoriteList.length.toString();
      case FavoriteViewFilter.continuable:
        return continuableCount.toString();
      case FavoriteViewFilter.unwatched:
        return unwatchedCount.toString();
    }
  }

  String get sortLabel =>
      sortOrder == FavoriteSortOrder.newest ? '最近收藏' : '最早收藏';

  MovieDetailEntity? historyForFavorite(MovieDetailEntity entity) {
    return _historyByKey[app.historyService.buildContentKey(entity)];
  }

  bool hasStarted(MovieDetailEntity entity) {
    final history = historyForFavorite(entity);
    if (history == null || history.historyTime <= 0) return false;
    return history.historyPosition > 0 || history.historyPlayIndex > 0;
  }

  bool canContinue(MovieDetailEntity entity) {
    final history = historyForFavorite(entity);
    return history != null &&
        hasStarted(entity) &&
        !app.historyService.isHistoryCompleted(history);
  }

  MovieDetailEntity buildPlaybackEntity(MovieDetailEntity entity) {
    final history = historyForFavorite(entity);
    if (history == null) return entity;

    final playbackEntity = entity.copy();
    playbackEntity.historyTime = history.historyTime;
    playbackEntity.historyPlayIndex = history.historyPlayIndex;
    playbackEntity.historyPosition = history.historyPosition;
    playbackEntity.historyDuration = history.historyDuration;
    return playbackEntity;
  }

  static List<FavoriteRecord> deduplicateRecords(
    Iterable<FavoriteRecord> records,
  ) {
    final result = <String, FavoriteRecord>{};
    for (final incoming in records) {
      final key = FavoriteService.buildFavoriteKey(incoming.entity);
      final current = result[key];
      if (current == null) {
        result[key] = incoming;
        continue;
      }

      final currentEpisodes = current.entity.getEpisodeList().length;
      final incomingEpisodes = incoming.entity.getEpisodeList().length;
      final representative = incomingEpisodes > currentEpisodes
          ? incoming
          : current;
      final earliest = incoming.favoritedAt.isBefore(current.favoritedAt)
          ? incoming.favoritedAt
          : current.favoritedAt;
      final contentType = representative.contentType == MediaContentType.other
          ? (current.contentType == MediaContentType.other
                ? incoming.contentType
                : current.contentType)
          : representative.contentType;
      result[key] = FavoriteRecord(
        entity: representative.entity,
        favoritedAt: earliest,
        contentType: contentType,
      );
    }
    return result.values.toList();
  }

  static List<FavoriteRecord> filterRecords({
    required Iterable<FavoriteRecord> records,
    required String query,
    required MediaContentType contentType,
    required FavoriteViewFilter viewFilter,
    required FavoriteSortOrder sortOrder,
    required bool Function(FavoriteRecord record) hasStarted,
    required bool Function(FavoriteRecord record) canContinue,
  }) {
    final result = records.where((record) {
      if (!FavoriteRecord.matchesQuery(record, query)) return false;
      if (contentType != MediaContentType.all &&
          record.contentType != contentType) {
        return false;
      }
      switch (viewFilter) {
        case FavoriteViewFilter.all:
          return true;
        case FavoriteViewFilter.continuable:
          return canContinue(record);
        case FavoriteViewFilter.unwatched:
          return !hasStarted(record);
      }
    }).toList();

    result.sort(
      (a, b) => sortOrder == FavoriteSortOrder.newest
          ? b.favoritedAt.compareTo(a.favoritedAt)
          : a.favoritedAt.compareTo(b.favoritedAt),
    );
    return result;
  }

  void _refreshHistoryMap() {
    _historyByKey = {
      for (final entity in app.historyService.getHistoryList())
        app.historyService.buildContentKey(entity): entity,
    };
  }

  void _refreshView() {
    change(
      favoriteList,
      status: favoriteList.isEmpty ? RxStatus.empty() : RxStatus.success(),
    );
    update();
  }
}
