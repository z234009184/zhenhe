import 'dart:async';

import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/data/short_drama_source_entity.dart';
import 'package:zhenhe/app/modules/short_video/controllers/short_drama_player_controller.dart';
import 'package:zhenhe/app/services/short_drama_follow_service.dart';
import 'package:zhenhe/app/services/short_drama_repository.dart';
import 'package:zhenhe/app_session.dart';
import 'package:dio/dio.dart';
import 'package:get/get.dart';

enum ShortDramaSection { recommend, theater, following }

class ShortVideoController extends GetxController {
  ShortVideoController({
    ShortDramaRepository? repository,
    ShortDramaFollowService? followService,
  }) : repository = repository ?? Get.find<ShortDramaRepository>(),
       followService = followService ?? Get.find<ShortDramaFollowService>();

  static const String _lastIndexKey = 'short_drama_last_index';
  static const int _detailBatchSize = 3;

  final ShortDramaRepository repository;
  final ShortDramaFollowService followService;

  final Rx<ShortDramaSection> selectedSection = ShortDramaSection.recommend.obs;
  final RxList<ShortDramaSummary> summaries = <ShortDramaSummary>[].obs;
  final RxList<MovieDetailEntity> dramas = <MovieDetailEntity>[].obs;
  final RxList<MovieDetailEntity> theaterDramas = <MovieDetailEntity>[].obs;
  final RxList<MovieDetailEntity> todayDramas = <MovieDetailEntity>[].obs;
  final RxList<MovieDetailEntity> searchResults = <MovieDetailEntity>[].obs;
  final RxList<String> genres = <String>[].obs;
  final RxString selectedGenre = '全部'.obs;
  final RxString searchKeyword = ''.obs;

  final RxInt currentIndex = 0.obs;
  final RxBool isLoading = false.obs;
  final RxBool isLoadingMore = false.obs;
  final RxBool isTheaterLoading = false.obs;
  final RxBool isSearching = false.obs;
  final RxBool isPageVisible = true.obs;
  final RxString error = ''.obs;
  final RxString theaterError = ''.obs;

  int _feedPage = 1;
  bool _feedHasMore = true;
  final Set<String> _resolvedSummaryKeys = {};
  int _theaterPage = 1;
  bool _theaterHasMore = true;
  CancelToken? _feedCancelToken;
  CancelToken? _theaterCancelToken;
  CancelToken? _searchCancelToken;
  int _feedGeneration = 0;
  int _theaterGeneration = 0;
  int _searchGeneration = 0;
  ShortDramaPlayerController? _activePlayerController;
  Future<void>? _pageExitFuture;
  bool _isLeavingPage = false;

  @override
  void onInit() {
    super.onInit();
    currentIndex.value = app.storage.read<int>(_lastIndexKey) ?? 0;
    fetchShortDramas();
  }

  Future<void> fetchShortDramas() async {
    if (isLoading.value) return;
    final generation = ++_feedGeneration;
    _feedCancelToken?.cancel('刷新推荐流');
    _feedCancelToken = CancelToken();
    try {
      isLoading.value = true;
      error.value = '';
      await repository.refreshSourceConfigs(force: true);
      if (repository.sources.isEmpty) {
        throw StateError('后台暂未配置可用短剧源');
      }
      final page = await repository.fetchFeedPage(
        1,
        cancelToken: _feedCancelToken,
      );
      if (generation != _feedGeneration) return;
      summaries.assignAll(page.items);
      dramas.clear();
      _resolvedSummaryKeys.clear();
      _feedPage = page.page;
      _feedHasMore = page.hasMore;
      await _loadNextDetailBatch(generation);
      if (dramas.isNotEmpty) {
        currentIndex.value = currentIndex.value.clamp(0, dramas.length - 1);
      }
    } on DioException catch (exception) {
      if (!CancelToken.isCancel(exception)) error.value = '短剧加载失败，请稍后重试';
    } catch (exception) {
      error.value = exception is StateError
          ? exception.message
          : '短剧加载失败，请稍后重试';
      logger.w('短剧推荐流加载失败: ${exception.runtimeType}');
    } finally {
      if (generation == _feedGeneration) isLoading.value = false;
    }
  }

  Future<void> _loadNextDetailBatch(int generation) async {
    final batch = summaries
        .where(
          (item) => !_resolvedSummaryKeys.contains(
            '${item.sourceCode}:${item.vodId}',
          ),
        )
        .take(_detailBatchSize)
        .toList();
    if (batch.isEmpty) return;
    final sourceCode = batch.first.sourceCode;
    final details = await repository.fetchDetails(
      batch.map((item) => item.vodId),
      sourceCode: sourceCode,
      cancelToken: _feedCancelToken,
    );
    if (generation != _feedGeneration) return;
    _resolvedSummaryKeys.addAll(
      batch.map((item) => '${item.sourceCode}:${item.vodId}'),
    );
    final byId = {for (final detail in details) detail.vodId: detail};
    dramas.addAll(
      batch
          .map((summary) => byId[summary.vodId])
          .whereType<MovieDetailEntity>(),
    );
  }

  Future<void> loadMore() async {
    final hasPendingDetails = _resolvedSummaryKeys.length < summaries.length;
    if (isLoadingMore.value || (!_feedHasMore && !hasPendingDetails)) {
      return;
    }
    final generation = _feedGeneration;
    try {
      isLoadingMore.value = true;
      if (!hasPendingDetails && _feedHasMore) {
        final page = await repository.fetchFeedPage(
          _feedPage + 1,
          cancelToken: _feedCancelToken,
        );
        if (generation != _feedGeneration) return;
        _feedPage = page.page;
        _feedHasMore = page.hasMore;
        final existing = summaries
            .map((item) => '${item.sourceCode}:${item.vodId}')
            .toSet();
        summaries.addAll(
          page.items.where(
            (item) => existing.add('${item.sourceCode}:${item.vodId}'),
          ),
        );
      }
      await _loadNextDetailBatch(generation);
    } catch (exception) {
      if (exception is! DioException || !CancelToken.isCancel(exception)) {
        logger.w('短剧推荐流预取失败: ${exception.runtimeType}');
      }
    } finally {
      isLoadingMore.value = false;
    }
  }

  Future<void> selectSection(ShortDramaSection section) async {
    if (_isLeavingPage || isClosed || selectedSection.value == section) return;
    selectedSection.value = section;
    if (section == ShortDramaSection.recommend) {
      isPageVisible.value = true;
      resumeCurrentPlayer();
      return;
    }
    isPageVisible.value = false;
    pauseCurrentPlayer();
    if (section == ShortDramaSection.theater && theaterDramas.isEmpty) {
      await loadTheater(refresh: true);
    } else if (section == ShortDramaSection.following) {
      await followService.loadFollows();
    }
  }

  Future<void> loadTheater({bool refresh = false}) async {
    if (isTheaterLoading.value) return;
    if (!refresh && !_theaterHasMore) return;
    if (refresh) {
      _theaterCancelToken?.cancel('刷新剧场');
      _theaterCancelToken = CancelToken();
      _theaterPage = 1;
      _theaterHasMore = true;
      theaterDramas.clear();
    }
    _theaterCancelToken ??= CancelToken();
    final generation = refresh ? ++_theaterGeneration : _theaterGeneration;
    try {
      isTheaterLoading.value = true;
      theaterError.value = '';
      final targetPage = refresh ? 1 : _theaterPage + 1;
      final results = await Future.wait([
        repository.fetchTheaterPage(
          targetPage,
          cancelToken: _theaterCancelToken,
        ),
        if (refresh)
          repository.fetchTodayUpdates(1, cancelToken: _theaterCancelToken),
      ]);
      if (generation != _theaterGeneration) return;
      final page = results.first;
      final existing = theaterDramas
          .map((item) => '${item.shortDramaSourceCode}:${item.vodId}')
          .toSet();
      theaterDramas.addAll(
        page.items.where(
          (item) => existing.add('${item.shortDramaSourceCode}:${item.vodId}'),
        ),
      );
      _theaterPage = page.page;
      _theaterHasMore = page.hasMore;
      if (refresh && results.length > 1) {
        todayDramas.assignAll(results[1].items);
      }
      _refreshGenres();
    } catch (exception) {
      if (exception is! DioException || !CancelToken.isCancel(exception)) {
        theaterError.value = '剧场加载失败，请稍后重试';
      }
    } finally {
      if (generation == _theaterGeneration) isTheaterLoading.value = false;
    }
  }

  void _refreshGenres() {
    final values =
        theaterDramas
            .expand(repository.genresFor)
            .where((item) => item.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    genres.assignAll(['全部', ...values]);
    if (!genres.contains(selectedGenre.value)) selectedGenre.value = '全部';
  }

  Future<void> selectGenre(String genre) async {
    selectedGenre.value = genre;
    if (genre == '全部') return;
    while (filteredTheaterDramas.length < 20 &&
        _theaterHasMore &&
        _theaterPage < 3) {
      final previousPage = _theaterPage;
      await loadTheater();
      if (_theaterPage == previousPage) break;
    }
  }

  List<MovieDetailEntity> get filteredTheaterDramas {
    if (searchKeyword.value.trim().isNotEmpty) return searchResults;
    if (selectedGenre.value == '全部') return theaterDramas;
    return theaterDramas
        .where(
          (item) => repository.genresFor(item).contains(selectedGenre.value),
        )
        .toList();
  }

  Future<void> search(String keyword) async {
    final normalized = keyword.trim();
    searchKeyword.value = normalized;
    _searchCancelToken?.cancel('开始新的短剧搜索');
    if (normalized.isEmpty) {
      searchResults.clear();
      isSearching.value = false;
      return;
    }
    final generation = ++_searchGeneration;
    _searchCancelToken = CancelToken();
    try {
      isSearching.value = true;
      final page = await repository.search(
        normalized,
        cancelToken: _searchCancelToken,
      );
      if (generation == _searchGeneration) searchResults.assignAll(page.items);
    } on DioException catch (exception) {
      if (!CancelToken.isCancel(exception)) searchResults.clear();
    } catch (_) {
      searchResults.clear();
    } finally {
      if (generation == _searchGeneration) isSearching.value = false;
    }
  }

  List<MovieDetailEntity> get continueWatching => app.historyService
      .getHistoryList()
      .where((item) => item.isShortDrama && item.historyDuration > 0)
      .toList();

  List<MovieDetailEntity> get completedFollows =>
      followService.follows.map((item) => item.drama).where((item) {
        final episodes = item.getEpisodeList();
        return episodes.isNotEmpty &&
            item.historyPlayIndex >= episodes.length - 1 &&
            item.historyDuration > 0 &&
            item.historyPosition >= item.historyDuration - 5;
      }).toList();

  Future<MovieDetailEntity> preparePlaybackDrama(
    MovieDetailEntity drama,
  ) async {
    if (drama.shortDramaSourceCode.isNotEmpty &&
        drama.getEpisodeList().isNotEmpty) {
      return drama;
    }
    final name = drama.vodName?.trim() ?? '';
    if (name.isEmpty) return drama;
    try {
      final page = await repository.search(name);
      final normalizedName = normalizeShortDramaText(name);
      final latest = page.items
          .where(
            (item) =>
                normalizeShortDramaText(item.vodName ?? '') == normalizedName,
          )
          .firstOrNull;
      if (latest == null) return drama;
      return mergeMovieDetailWithLatest(
        currentEntity: drama,
        latestEntity: latest,
        currentPlayIndex: drama.historyPlayIndex,
      ).movieEntity;
    } catch (_) {
      return drama;
    }
  }

  Future<void> refreshCurrentSection() async {
    switch (selectedSection.value) {
      case ShortDramaSection.recommend:
        await fetchShortDramas();
      case ShortDramaSection.theater:
        await loadTheater(refresh: true);
      case ShortDramaSection.following:
        await followService.loadFollows();
    }
  }

  void onPageChanged(int index) {
    currentIndex.value = index;
    app.storage.write(_lastIndexKey, index);
    if (index >= dramas.length - 2) loadMore();
  }

  MovieDetailEntity? get currentDrama =>
      currentIndex.value >= 0 && currentIndex.value < dramas.length
      ? dramas[currentIndex.value]
      : null;

  void registerPlayerController(ShortDramaPlayerController controller) {
    _activePlayerController = controller;
  }

  void unregisterPlayerController() => _activePlayerController = null;
  void pauseCurrentPlayer() => _activePlayerController?.pause();
  void resumeCurrentPlayer() => _activePlayerController?.play();

  /// 页面返回与系统返回共用清理，防止退出途中重新开始播放。
  Future<void> prepareToLeavePage() {
    _isLeavingPage = true;
    isPageVisible.value = false;
    return _pageExitFuture ??= _releasePagePlayer();
  }

  Future<void> _releasePagePlayer() async {
    try {
      await _activePlayerController?.prepareToLeaveTab();
    } catch (_) {
      _pageExitFuture = null;
      rethrow;
    }
  }

  void setPageVisible(bool visible) {
    isPageVisible.value =
        !_isLeavingPage &&
        !isClosed &&
        visible &&
        selectedSection.value == ShortDramaSection.recommend;
    if (isPageVisible.value) {
      resumeCurrentPlayer();
    } else {
      pauseCurrentPlayer();
    }
  }

  @override
  void onClose() {
    _isLeavingPage = true;
    isPageVisible.value = false;
    _feedGeneration++;
    _theaterGeneration++;
    _searchGeneration++;
    _feedCancelToken?.cancel('短剧页面销毁');
    _theaterCancelToken?.cancel('短剧页面销毁');
    _searchCancelToken?.cancel('短剧页面销毁');
    pauseCurrentPlayer();
    super.onClose();
  }
}
