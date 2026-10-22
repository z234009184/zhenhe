import 'dart:convert';
import 'dart:async';

import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/data/movie_info_entity.dart';
import 'package:zhenhe/app/data/movie_suggest_entity.dart';
import 'package:zhenhe/app/data/merged_movie_entity.dart';
import 'package:zhenhe/app/routes/app_pages.dart';
import 'package:zhenhe/app/services/vip_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import '../../../../app_session.dart';
import '../../../data/video_source_entity.dart';

enum SearchResultState { idle, loading, success, empty, noSources, error }

enum _SearchSourceOutcomeType { result, empty, failed, cancelled }

typedef VipSearchValidator = Future<VipAccessDecision> Function();
typedef SearchSourceLoader =
    Future<List<VideoSourceEntity>> Function({required bool allowVip});

class _SearchSourceOutcome {
  const _SearchSourceOutcome._(this.type, this.source, [this.message]);

  const _SearchSourceOutcome.result(VideoSourceEntity source)
    : this._(_SearchSourceOutcomeType.result, source);

  const _SearchSourceOutcome.empty(VideoSourceEntity source)
    : this._(_SearchSourceOutcomeType.empty, source);

  const _SearchSourceOutcome.cancelled(VideoSourceEntity source)
    : this._(_SearchSourceOutcomeType.cancelled, source);

  const _SearchSourceOutcome.failed(VideoSourceEntity source, String message)
    : this._(_SearchSourceOutcomeType.failed, source, message);

  final _SearchSourceOutcomeType type;
  final VideoSourceEntity source;
  final String? message;
}

class SearchXController extends GetxController {
  SearchXController({
    @visibleForTesting
    Duration searchRequestTimeout = const Duration(seconds: 15),
    @visibleForTesting VipSearchValidator? vipSearchValidator,
    @visibleForTesting SearchSourceLoader? searchSourceLoader,
  }) : _searchRequestTimeout = searchRequestTimeout,
       _vipSearchValidator = vipSearchValidator ?? _validateVipAccessForSearch,
       _searchSourceLoader = searchSourceLoader ?? _loadSearchSources;

  // 响应式状态管理
  final RxList<MovieInfoEntity> hotSuggest = <MovieInfoEntity>[].obs;
  final RxList<String> searchHistory = <String>[].obs;
  final RxList<MovieSuggestEntity> maybeSearchSuggest =
      <MovieSuggestEntity>[].obs;
  final RxList<VideoSourceEntity> sources = <VideoSourceEntity>[].obs;
  final RxList<VideoSourceEntity> sourcesResult = <VideoSourceEntity>[].obs;
  final RxList<MovieDetailEntity> searchResult = <MovieDetailEntity>[].obs;

  // 智能合并相关
  final RxList<MergedMovieEntity> mergedSearchResult =
      <MergedMovieEntity>[].obs;
  final RxBool enableSmartMerge = true.obs; // 是否启用智能合并

  final Duration _searchRequestTimeout;
  final VipSearchValidator _vipSearchValidator;
  final SearchSourceLoader _searchSourceLoader;
  static const int _maxConcurrentSourceSearches = 8;

  static Future<VipAccessDecision> _validateVipAccessForSearch() {
    if (!Get.isRegistered<VipService>()) {
      return Future<VipAccessDecision>.value(
        const VipAccessDecision.unavailable(),
      );
    }
    return Get.find<VipService>().validateForSearch();
  }

  static Future<List<VideoSourceEntity>> _loadSearchSources({
    required bool allowVip,
  }) {
    return app.ensureVideoSourcesForSearch(allowVip: allowVip);
  }

  // 状态控制
  final RxBool showResult = false.obs;
  final RxBool isSearchLoading = false.obs;
  final RxBool isSearching = false.obs;
  final Rx<SearchResultState> searchResultState = SearchResultState.idle.obs;
  final RxString searchErrorMessage = ''.obs;
  final RxInt searchTotalCount = 0.obs;
  final RxInt searchCompletedCount = 0.obs;
  final RxInt searchSuccessCount = 0.obs;
  final RxInt searchEmptyCount = 0.obs;
  final RxInt searchFailedCount = 0.obs;
  final RxList<VideoSourceEntity> failedSources = <VideoSourceEntity>[].obs;
  final RxBool isHotSuggestLoading = false.obs;
  final RxString hotSuggestError = ''.obs;

  // UI 控制器
  final ScrollController scrollController = ScrollController();
  final RxString keyWord = ''.obs;
  final TextEditingController textEditingController = TextEditingController();
  final FocusNode focusNode = FocusNode();
  String _activeSearchKeyword = '';

  // 存储
  late final GetStorage storage;

  final List<CancelToken> _activeSearchCancelTokens = <CancelToken>[];
  final List<MovieDetailEntity> _pendingSearchResults = <MovieDetailEntity>[];
  Timer? _resultPublishTimer;
  int _searchSessionId = 0;
  int _maybeSearchRequestId = 0;
  late final Worker _suggestDebounceWorker;
  Stopwatch? _activeSearchStopwatch;
  bool _didLogFirstResult = false;

  Options _buildNoCacheOptions() {
    return app.http.buildUncachedOptions();
  }

  void _cancelActiveSearchRequests() {
    for (final cancelToken in _activeSearchCancelTokens) {
      if (!cancelToken.isCancelled) {
        cancelToken.cancel('Search request has been replaced.');
      }
    }
    _activeSearchCancelTokens.clear();
  }

  void _clearPendingSearchResults() {
    _resultPublishTimer?.cancel();
    _resultPublishTimer = null;
    _pendingSearchResults.clear();
  }

  void _resetSourceSearchState(Iterable<VideoSourceEntity> sourceList) {
    for (final source in sourceList) {
      source.searchResult = [];
      source.available = false;
      source.customScrollIndex = 0;
      source.resultCount = 0;
    }
  }

  void _resetSearchCounters({required int totalSources}) {
    searchTotalCount.value = totalSources;
    searchCompletedCount.value = 0;
    searchSuccessCount.value = 0;
    searchEmptyCount.value = 0;
    searchFailedCount.value = 0;
  }

  void _resetSearchOutputs() {
    searchErrorMessage.value = '';
    failedSources.clear();
    _clearPendingSearchResults();
    searchResult.clear();
    sourcesResult.clear();
    mergedSearchResult.clear();
    _resetSourceSearchState(sources);
  }

  void _stopSearchWithState(
    SearchResultState state, {
    bool showResults = true,
    bool notifyCompletion = false,
  }) {
    final wasLoading = searchResultState.value == SearchResultState.loading;
    showResult.value = showResults;
    isSearchLoading.value = false;
    isSearching.value = false;
    searchResultState.value = state;
    if (notifyCompletion && wasLoading && state != SearchResultState.loading) {
      HapticFeedback.mediumImpact();
    }
  }

  void _cancelAndInvalidateCurrentSearch() {
    _maybeSearchRequestId++;
    _searchSessionId++;
    _cancelActiveSearchRequests();
    _clearPendingSearchResults();
    _stopSearchWithState(
      showResult.value ? SearchResultState.empty : SearchResultState.idle,
      showResults: showResult.value,
    );
  }

  void _recordSearchOutcome(int searchSessionId, _SearchSourceOutcome outcome) {
    if (searchSessionId != _searchSessionId) {
      return;
    }

    searchCompletedCount.value++;

    switch (outcome.type) {
      case _SearchSourceOutcomeType.result:
        searchSuccessCount.value++;
        break;
      case _SearchSourceOutcomeType.empty:
        searchEmptyCount.value++;
        break;
      case _SearchSourceOutcomeType.failed:
        searchFailedCount.value++;
        break;
      case _SearchSourceOutcomeType.cancelled:
        break;
    }
  }

  String _buildAggregateErrorMessage(List<_SearchSourceOutcome> outcomes) {
    final messages = outcomes
        .where((outcome) => outcome.type == _SearchSourceOutcomeType.failed)
        .map((outcome) => outcome.message)
        .whereType<String>()
        .toList();

    if (messages.isEmpty) {
      return '当前搜索请求失败，请稍后重试';
    }

    // 聚合展示所有失败源的错误信息
    if (messages.length == 1) {
      return messages.first;
    }

    final totalSources = outcomes.length;
    final failedCount = messages.length;
    final cancelledCount = outcomes
        .where((o) => o.type == _SearchSourceOutcomeType.cancelled)
        .length;

    final parts = <String>['$failedCount 个源请求失败'];
    if (cancelledCount > 0) {
      parts.add('$cancelledCount 个源已取消');
    }
    parts.add('共 $totalSources 个源');

    return '${parts.join('，')}\n${messages.first}';
  }

  /// 热门搜索
  Future<void> requestHotSuggest() async {
    isHotSuggestLoading.value = true;
    hotSuggestError.value = '';
    try {
      Map<String, dynamic> params = {
        'tag': '热门',
        'sort': 'recommend', // 默认最热播放
        'page_limit': 10,
      };

      final resMap = await app.http.get<dynamic>(
        API.dbNewListUrl,
        params: params,
        options: _buildNoCacheOptions(),
      );

      if (resMap is! Map) return;

      final List resList = resMap['subjects'] is List
          ? resMap['subjects'] as List
          : <dynamic>[];

      // 只有在不显示搜索结果时才更新热门搜索
      if (!showResult.value) {
        hotSuggest.value = resList
            .map((e) => MovieInfoEntity.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (e) {
      hotSuggestError.value = '热门内容加载失败，请稍后重试';
      logger.w('热门搜索加载失败: ${e.runtimeType}');
    } finally {
      isHotSuggestLoading.value = false;
    }
  }

  /// 你可能在找
  Future<void> requestMaybeSearch(String kw) async {
    final requestId = ++_maybeSearchRequestId;
    if (kw.trim().isEmpty) {
      maybeSearchSuggest.clear();
      _cancelAndInvalidateCurrentSearch();
      _resetSearchOutputs();
      _resetSearchCounters(totalSources: 0);
      showResult.value = false;
      searchResultState.value = SearchResultState.idle;
      return;
    }

    // 只有在不显示搜索结果时才处理推荐搜索
    if (!showResult.value) {
      try {
        Map<String, dynamic> params = {'q': kw};

        final resList = await app.http.get<dynamic>(
          API.maybeSearch,
          params: params,
          options: _buildNoCacheOptions(),
        );

        if (resList is! List) return;

        // 再次检查是否仍在显示推荐搜索状态
        if (requestId == _maybeSearchRequestId && !showResult.value) {
          maybeSearchSuggest.value = resList
              .map(
                (e) =>
                    MovieSuggestEntity.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList();
        }
      } catch (e) {
        logger.w('搜索联想加载失败: ${e.runtimeType}');
      }
    }
  }

  /// 搜索结果
  Future<void> requestResult(String keyword) async {
    focusNode.unfocus();
    keyword = _normalizeSearchKeyword(keyword);
    if (keyword.isEmpty) {
      clearSearch();
      return;
    }
    if (textEditingController.text != keyword) {
      textEditingController.text = keyword;
    }
    keyWord.value = keyword;
    _activeSearchKeyword = keyword;

    // 添加搜索历史
    _addToSearchHistory(keyword);
    _maybeSearchRequestId++;
    _cancelActiveSearchRequests();
    final searchSessionId = ++_searchSessionId;
    _activeSearchStopwatch = Stopwatch()..start();
    _didLogFirstResult = false;

    showResult.value = true;
    isSearchLoading.value = true;
    isSearching.value = true;
    searchResultState.value = SearchResultState.loading;
    searchErrorMessage.value = '';
    maybeSearchSuggest.clear();
    _resetSearchOutputs();

    List<VideoSourceEntity>? authorizedSources;
    try {
      authorizedSources = await _prepareAuthorizedSources(searchSessionId);
    } catch (e) {
      if (searchSessionId != _searchSessionId) return;
      searchErrorMessage.value = '影视源加载失败，请检查网络后重试';
      logger.w('搜索资源准备失败: ${e.runtimeType}');
      _stopSearchWithState(SearchResultState.error);
      return;
    }

    if (searchSessionId != _searchSessionId) return;
    if (authorizedSources == null) return;

    sources.value = _getEnabledSources(authorizedSources);
    _resetSourceSearchState(sources);
    if (sources.isEmpty) {
      _resetSearchCounters(totalSources: 0);
      _stopSearchWithState(SearchResultState.noSources);
      return;
    }

    // 立即触发 UI 更新，显示加载状态
    searchResult.refresh();
    sourcesResult.refresh();

    Map<String, dynamic> params = {'ac': 'detail', 'wd': keyword};

    final searchableSources =
        sources.where((source) => source.flag >= 0).toList()
          ..sort((a, b) => b.flag.compareTo(a.flag));

    final totalSearches = searchableSources.length;
    _resetSearchCounters(totalSources: totalSearches);
    if (kDebugMode) {
      logger.i('搜索开始: sources=$totalSearches');
    }

    // 如果没有需要搜索的源，直接结束加载
    if (totalSearches == 0) {
      _finishSearch(searchSessionId, const <_SearchSourceOutcome>[]);
      return;
    }

    final outcomes = await _searchSourcesWithLimit(
      searchableSources,
      params,
      searchSessionId: searchSessionId,
    );
    _finishSearch(searchSessionId, outcomes);
  }

  Future<void> retryFailedSources() async {
    if (isSearching.value || failedSources.isEmpty) return;

    final failedCandidates = failedSources.toList();
    _cancelActiveSearchRequests();
    final searchSessionId = ++_searchSessionId;
    _activeSearchStopwatch = Stopwatch()..start();
    _didLogFirstResult = searchResult.isNotEmpty;

    failedSources.clear();
    searchErrorMessage.value = '';
    showResult.value = true;
    isSearchLoading.value = true;
    isSearching.value = true;
    searchResultState.value = SearchResultState.loading;

    List<VideoSourceEntity>? authorizedSources;
    try {
      authorizedSources = await _prepareAuthorizedSources(searchSessionId);
    } catch (e) {
      if (searchSessionId != _searchSessionId) return;
      searchErrorMessage.value = '影视源加载失败，请检查网络后重试';
      logger.w('重试搜索资源准备失败: ${e.runtimeType}');
      _stopSearchWithState(SearchResultState.error);
      return;
    }

    if (searchSessionId != _searchSessionId || authorizedSources == null) {
      return;
    }

    final authorizedKeys = authorizedSources.map(_sourceIdentity).toSet();
    final retrySources =
        failedCandidates
            .where((source) => authorizedKeys.contains(_sourceIdentity(source)))
            .toList()
          ..sort((a, b) => b.flag.compareTo(a.flag));

    _resetSearchCounters(totalSources: retrySources.length);
    if (retrySources.isEmpty) {
      _finishSearch(searchSessionId, const <_SearchSourceOutcome>[]);
      return;
    }

    final outcomes = await _searchSourcesWithLimit(
      retrySources,
      <String, dynamic>{'ac': 'detail', 'wd': _activeSearchKeyword},
      searchSessionId: searchSessionId,
    );
    _finishSearch(searchSessionId, outcomes);
  }

  Future<List<VideoSourceEntity>?> _prepareAuthorizedSources(
    int searchSessionId,
  ) async {
    final decision = await _vipSearchValidator();
    if (searchSessionId != _searchSessionId) return null;

    if (decision.isUnavailable) {
      logger.w('VIP 服务端校验不可用，本次搜索仅使用普通资源');
    }

    final loadedSources = await _searchSourceLoader(
      allowVip: decision.grantsVip,
    );
    if (searchSessionId != _searchSessionId) return null;
    return loadedSources;
  }

  String _sourceIdentity(VideoSourceEntity source) {
    return '${source.url}|${source.flag}';
  }

  Future<List<_SearchSourceOutcome>> _searchSourcesWithLimit(
    List<VideoSourceEntity> searchableSources,
    Map<String, dynamic> params, {
    required int searchSessionId,
  }) async {
    final outcomes = List<_SearchSourceOutcome>.generate(
      searchableSources.length,
      (index) => _SearchSourceOutcome.cancelled(searchableSources[index]),
    );
    var nextIndex = 0;
    final workerCount = searchableSources.length < _maxConcurrentSourceSearches
        ? searchableSources.length
        : _maxConcurrentSourceSearches;

    Future<void> worker() async {
      while (true) {
        if (searchSessionId != _searchSessionId) return;

        final index = nextIndex++;
        if (index >= searchableSources.length) return;

        final cancelToken = CancelToken();
        _activeSearchCancelTokens.add(cancelToken);
        outcomes[index] = await _searchSourceRealtime(
          searchableSources[index],
          params,
          searchSessionId: searchSessionId,
          cancelToken: cancelToken,
        );
      }
    }

    await Future.wait(
      List<Future<void>>.generate(workerCount, (_) => worker()),
    );
    return outcomes;
  }

  /// 实时搜索单个源（立即显示结果）
  Future<_SearchSourceOutcome> _searchSourceRealtime(
    VideoSourceEntity source,
    Map<String, dynamic> params, {
    required int searchSessionId,
    required CancelToken cancelToken,
  }) async {
    var outcome = _SearchSourceOutcome.cancelled(source);

    try {
      dynamic res = await app.http
          .get(
            source.url,
            params: params,
            options: _buildNoCacheOptions(),
            cancelToken: cancelToken,
          )
          .timeout(
            _searchRequestTimeout,
            onTimeout: () {
              if (!cancelToken.isCancelled) {
                cancelToken.cancel('Search source timed out.');
              }
              throw TimeoutException('Search source timed out.');
            },
          );

      if (searchSessionId != _searchSessionId) {
        return outcome;
      }

      Map<String, dynamic> resMap;
      if (res is String) {
        final decoded = jsonDecode(res);
        if (decoded is! Map) {
          throw const FormatException('Search response is not an object.');
        }
        resMap = Map<String, dynamic>.from(decoded);
      } else if (res is Map) {
        resMap = Map<String, dynamic>.from(res);
      } else {
        throw const FormatException('Search response is not an object.');
      }

      final dynamic nestedData = resMap['data'];
      final List resList = resMap['list'] is List
          ? resMap['list'] as List
          : nestedData is Map && nestedData['list'] is List
          ? nestedData['list'] as List
          : <dynamic>[];

      source.searchResult = _parseSourceMovies(source, resList);
      source.available = source.searchResult.isNotEmpty;
      source.resultCount = source.searchResult.length;

      if (source.searchResult.isEmpty) {
        outcome = _SearchSourceOutcome.empty(source);
        if (kDebugMode) {
          logger.i('搜索源完成: results=0');
        }
        return outcome;
      }

      _queueSearchResults(
        source,
        source.searchResult,
        searchSessionId: searchSessionId,
      );
      if (kDebugMode) {
        logger.i('搜索源完成: results=${source.searchResult.length}');
      }
      if (!sourcesResult.contains(source)) {
        sourcesResult.add(source);
        _sortSourcesResult();
      }
      outcome = _SearchSourceOutcome.result(source);
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        if (kDebugMode) {
          logger.i('搜索源已取消');
        }
        outcome = _SearchSourceOutcome.cancelled(source);
      } else {
        if (kDebugMode) {
          logger.w('搜索源失败: type=${e.type.name}');
        }
        outcome = _SearchSourceOutcome.failed(
          source,
          _describeDioSearchFailure(source, e),
        );
      }
    } on TimeoutException {
      if (kDebugMode) {
        logger.w('搜索源超时');
      }
      outcome = _SearchSourceOutcome.failed(
        source,
        '资源源 ${source.name} 请求超时，请稍后重试',
      );
    } on FormatException {
      if (kDebugMode) {
        logger.w('搜索源格式异常');
      }
      source.available = false;
      source.resultCount = 0;
      outcome = _SearchSourceOutcome.failed(
        source,
        '资源源 ${source.name} 返回格式异常，请稍后重试',
      );
    } catch (e) {
      if (kDebugMode) {
        logger.w('搜索源异常: type=${e.runtimeType}');
      }
      outcome = _SearchSourceOutcome.failed(
        source,
        '资源源 ${source.name} 返回异常，请稍后重试',
      );
    } finally {
      _activeSearchCancelTokens.remove(cancelToken);
      _recordSearchOutcome(searchSessionId, outcome);
    }

    return outcome;
  }

  List<MovieDetailEntity> _parseSourceMovies(
    VideoSourceEntity source,
    List<dynamic> rawItems,
  ) {
    final movies = <MovieDetailEntity>[];
    var skippedCount = 0;

    for (final item in rawItems) {
      if (item is! Map) {
        skippedCount++;
        continue;
      }

      try {
        final movie = MovieDetailEntity.fromJson(
          Map<String, dynamic>.from(item),
        );
        movie.sourceName = source.name;
        movie.sourceUrl = source.url;
        movie.flag = source.flag;
        movie.jxUrl = source.jx_url;
        movie.danmakuApiUrl = source.danmakuApiUrl;
        movie.vodReurl = source.json_parse;
        movies.add(movie);
      } catch (_) {
        skippedCount++;
      }
    }

    if (skippedCount > 0) {
      if (kDebugMode) {
        logger.w('搜索源跳过异常条目: count=$skippedCount');
      }
    }
    return movies;
  }

  void _queueSearchResults(
    VideoSourceEntity source,
    List<MovieDetailEntity> movies, {
    required int searchSessionId,
  }) {
    if (searchSessionId != _searchSessionId || movies.isEmpty) return;

    source.customScrollIndex =
        searchResult.length + _pendingSearchResults.length;
    _pendingSearchResults.addAll(movies);

    if (!_didLogFirstResult) {
      _didLogFirstResult = true;
      if (kDebugMode) {
        logger.i(
          '搜索首批结果: elapsedMs='
          '${_activeSearchStopwatch?.elapsedMilliseconds ?? 0}, '
          'count=${movies.length}',
        );
      }
    }

    _resultPublishTimer ??= Timer(
      Duration.zero,
      () => _flushPendingSearchResults(searchSessionId),
    );
  }

  void _flushPendingSearchResults(int searchSessionId) {
    _resultPublishTimer?.cancel();
    _resultPublishTimer = null;
    if (searchSessionId != _searchSessionId) {
      _pendingSearchResults.clear();
      return;
    }
    if (_pendingSearchResults.isEmpty) return;

    searchResult.addAll(_pendingSearchResults);
    _pendingSearchResults.clear();
    _sortSearchResult();
    if (enableSmartMerge.value) {
      _refreshMergedSearchResults();
    }
  }

  String _describeDioSearchFailure(VideoSourceEntity source, DioException e) {
    // Dio 5.10.0 新增了 transformTimeout；按名称兼容旧锁文件中的
    // Dio 5.9.2，同时让使用新版依赖的构建将其归类为超时。
    if (e.type.name == 'transformTimeout') {
      return '资源源 ${source.name} 请求超时，请稍后重试';
    }

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return '资源源 ${source.name} 请求超时，请稍后重试';
      case DioExceptionType.badCertificate:
        return '资源源 ${source.name} 证书校验失败，请稍后重试';
      case DioExceptionType.connectionError:
        return '资源源 ${source.name} 网络连接失败，请稍后重试';
      case DioExceptionType.badResponse:
      case DioExceptionType.cancel:
      case DioExceptionType.unknown:
        return '资源源 ${source.name} 请求失败，请稍后重试';
      // Dio 5.9.2 下已穷尽，保留兜底以兼容新增枚举值的 Dio 版本。
      // ignore: unreachable_switch_default
      default:
        return '资源源 ${source.name} 请求失败，请稍后重试';
    }
  }

  /// 对来源结果进行排序：按 flag 从大到小排序，越大的越靠前，优先级越高
  void _sortSourcesResult() {
    sourcesResult.sort((a, b) => b.flag.compareTo(a.flag));
  }

  /// 对搜索结果进行排序：标题匹配度优先，其次源优先级
  void _sortSearchResult() {
    searchResult.sort((a, b) {
      final ma = _getTitleMatchWeight(a);
      final mb = _getTitleMatchWeight(b);
      if (ma != mb) return ma.compareTo(mb);

      final sourcePriority = _compareSourcePriority(a.flag, b.flag);
      if (sourcePriority != 0) return sourcePriority;

      final nameLengthCompare = (a.vodName ?? '').length.compareTo(
        (b.vodName ?? '').length,
      );
      if (nameLengthCompare != 0) return nameLengthCompare;

      return (a.vodName ?? '').compareTo(b.vodName ?? '');
    });
  }

  /// 比较源优先级：按 flag 从大到小，越大优先级越高
  int _compareSourcePriority(int aFlag, int bFlag) {
    return bFlag.compareTo(aFlag);
  }

  String _normalizeSearchKeyword(String keyword) {
    return keyword.trim().replaceAll(RegExp(r'\s+'), '');
  }

  String _normalizeTitleForMatch(String value) {
    return value.toLowerCase().replaceAll(RegExp(r'\s+'), '').trim();
  }

  int _getTitleMatchWeight(MovieDetailEntity movie) {
    final keyword = _normalizeTitleForMatch(_activeSearchKeyword);
    final title = _normalizeTitleForMatch(movie.vodName ?? '');
    if (keyword.isEmpty || title.isEmpty) return 4;
    if (title == keyword) return 0;
    if (title.startsWith(keyword)) return 1;
    if (title.contains(keyword)) return 2;
    return 3;
  }

  /// 获取启用的源列表
  List<VideoSourceEntity> _getEnabledSources(
    Iterable<VideoSourceEntity> candidateSources,
  ) {
    final GetStorage storage = GetStorage('SourceFilter');
    final List<VideoSourceEntity> enabledSources = [];

    for (var source in candidateSources) {
      String key = 'source_${source.url}_${source.flag}';
      bool isEnabled = storage.read(key) ?? true; // 默认为启用

      if (isEnabled) {
        enabledSources.add(source);
      }
    }

    return enabledSources;
  }

  /// 添加搜索历史
  void _addToSearchHistory(String keyword) {
    if (searchHistory.contains(keyword)) {
      searchHistory.remove(keyword);
    }
    if (searchHistory.length >= 10) {
      searchHistory.removeLast();
    }
    searchHistory.insert(0, keyword);
    storage.write('history', searchHistory.toList());
  }

  void _finishSearch(int searchSessionId, List<_SearchSourceOutcome> outcomes) {
    if (searchSessionId != _searchSessionId) {
      return;
    }

    _flushPendingSearchResults(searchSessionId);
    failedSources.assignAll(
      outcomes
          .where((outcome) => outcome.type == _SearchSourceOutcomeType.failed)
          .map((outcome) => outcome.source),
    );

    final useMerged = enableSmartMerge.value;
    final hasResults = useMerged
        ? mergedSearchResult.isNotEmpty
        : searchResult.isNotEmpty;
    final hasSuccessfulResponse = outcomes.any(
      (outcome) =>
          outcome.type == _SearchSourceOutcomeType.result ||
          outcome.type == _SearchSourceOutcomeType.empty,
    );
    final hasFailure = outcomes.any(
      (outcome) => outcome.type == _SearchSourceOutcomeType.failed,
    );
    final cancelledCount = outcomes
        .where((o) => o.type == _SearchSourceOutcomeType.cancelled)
        .length;
    if (kDebugMode) {
      logger.i(
        '搜索完成: elapsedMs='
        '${_activeSearchStopwatch?.elapsedMilliseconds ?? 0}, '
        'total=${outcomes.length}, success=${searchSuccessCount.value}, '
        'empty=${searchEmptyCount.value}, failed=${searchFailedCount.value}, '
        'cancelled=$cancelledCount',
      );
    }
    _activeSearchStopwatch?.stop();

    if (hasResults) {
      searchErrorMessage.value = '';
      _stopSearchWithState(SearchResultState.success, notifyCompletion: true);
      return;
    }

    if (hasSuccessfulResponse || !hasFailure) {
      searchErrorMessage.value = '';
      _stopSearchWithState(SearchResultState.empty, notifyCompletion: true);
      return;
    }

    // 如果有取消的源且失败源不足一半，说明搜索被中断而非全部失败，
    // 此时应显示空状态而非错误，避免误导用户
    if (cancelledCount > 0 &&
        searchFailedCount.value <= (searchTotalCount.value / 2).ceil()) {
      logger.w(
        '搜索被中断: failed=${searchFailedCount.value}, '
        'cancelled=$cancelledCount, total=${searchTotalCount.value}',
      );
      searchErrorMessage.value = '';
      _stopSearchWithState(SearchResultState.empty, notifyCompletion: true);
      return;
    }

    searchErrorMessage.value = _buildAggregateErrorMessage(outcomes);
    _stopSearchWithState(SearchResultState.error, notifyCompletion: true);
  }

  void clearSearch() {
    focusNode.unfocus();
    textEditingController.clear();
    keyWord.value = '';
    _activeSearchKeyword = '';
    maybeSearchSuggest.clear();
    _cancelAndInvalidateCurrentSearch();
    _resetSearchOutputs();
    _resetSearchCounters(totalSources: 0);
    showResult.value = false;
    searchResultState.value = SearchResultState.idle;
  }

  void onTapHistory(int index) {
    HapticFeedback.lightImpact();
    String keyword = searchHistory[index];
    requestResult(keyword);
  }

  void onTapRemoveHistory(int index) {
    HapticFeedback.lightImpact();
    searchHistory.removeAt(index);
    storage.write('history', searchHistory.toList());
  }

  void onTapRemoveAllHistory() {
    HapticFeedback.lightImpact();
    searchHistory.clear();
    storage.write('history', searchHistory.toList());
  }

  void onJumpVideoDetail(
    MovieDetailEntity detailEntity, {
    MergedMovieEntity? mergedMovie,
  }) {
    HapticFeedback.lightImpact();
    focusNode.unfocus();

    // 如果有mergedMovie,传递所有源信息
    final arguments = mergedMovie != null
        ? {
            'movie': detailEntity,
            'allSources': mergedMovie.allSources,
            'searchMergeKey': mergeKeyForMovie(detailEntity),
          }
        : detailEntity;

    Get.toNamed(Routes.VIDEO_DETAIL, arguments: arguments);
  }

  String mergeKeyForMovie(MovieDetailEntity movie) {
    return _generateMergeKey(movie);
  }

  List<MovieDetailEntity>? sourcesForMergeKey(String mergeKey) {
    for (final mergedMovie in mergedSearchResult) {
      final source =
          mergedMovie.primarySource ??
          (mergedMovie.sources.isEmpty ? null : mergedMovie.sources.first);
      if (source != null && _generateMergeKey(source) == mergeKey) {
        return mergedMovie.allSources;
      }
    }
    return null;
  }

  void onJumpVip() {
    if (!Get.find<VipService>().showVipCenterEntry) return;
    HapticFeedback.lightImpact();
    Get.offAndToNamed(Routes.VIP);
  }

  @override
  void onInit() {
    super.onInit();

    // 初始化存储
    storage = GetStorage('SearchHistory');

    // 安全地初始化sources
    try {
      if (app.sources.isNotEmpty) {
        sources.value = app.sources;
      }
    } catch (e) {
      logger.e('Error initializing sources: $e');
      sources.value = [];
    }

    _loadSearchHistory();

    unawaited(requestHotSuggest());
    _suggestDebounceWorker = debounce<String>(
      keyWord,
      (kw) => requestMaybeSearch(kw),
      time: const Duration(milliseconds: 200),
    );

    final passValue = Get.arguments is String ? Get.arguments as String : '';
    if (passValue.isNotEmpty) {
      textEditingController.text = passValue;
      keyWord.value = passValue;
      unawaited(requestResult(passValue));
    }
  }

  @override
  void onReady() {
    super.onReady();
    if (textEditingController.text.isEmpty) {
      focusNode.requestFocus();
    }
  }

  void _loadSearchHistory() {
    try {
      List<dynamic> history = storage.read('history') ?? [];
      searchHistory.value = history.whereType<String>().take(10).toList();

      logger.i('搜索历史加载成功: ${searchHistory.length} 条记录');
    } catch (e) {
      logger.e('Error loading search history: $e');
      searchHistory.value = [];
    }
  }

  // ==================== 智能合并相关方法 ====================

  /// 合并搜索结果
  ///
  /// 将同一影片的多个播放源合并为一个MergedMovieEntity
  void _refreshMergedSearchResults() {
    try {
      if (searchResult.isEmpty) {
        mergedSearchResult.clear();
        return;
      }

      Map<String, MergedMovieEntity> mergedMap = {};

      for (var movie in searchResult) {
        String mergeKey = _generateMergeKey(movie);

        if (mergedMap.containsKey(mergeKey)) {
          // 已存在,添加到sources
          mergedMap[mergeKey]!.sources.add(movie);
          mergedMap[mergeKey]!.totalSources++;
        } else {
          // 新建合并实体
          MergedMovieEntity merged = MergedMovieEntity();
          merged.sources.add(movie);
          merged.totalSources = 1;
          merged.matchQuality = _evaluateMatchQuality(movie);
          mergedMap[mergeKey] = merged;
        }
      }

      // 为每个合并实体选择主源
      for (var merged in mergedMap.values) {
        merged.selectPrimarySource();
      }

      // 按优先级排序: 标题匹配度优先,然后按源数量和剧集数
      final mergedList = mergedMap.values.toList();
      mergedList.sort((a, b) {
        final aPrimary =
            a.primarySource ?? (a.sources.isEmpty ? null : a.sources.first);
        final bPrimary =
            b.primarySource ?? (b.sources.isEmpty ? null : b.sources.first);
        if (aPrimary != null && bPrimary != null) {
          final ma = _getTitleMatchWeight(aPrimary);
          final mb = _getTitleMatchWeight(bPrimary);
          if (ma != mb) return ma.compareTo(mb);
        }

        // 2. 源数量多的优先
        if (a.totalSources != b.totalSources) {
          return b.totalSources.compareTo(a.totalSources);
        }

        // 3. 剧集数多的优先
        if (a.maxEpisodes != b.maxEpisodes) {
          return b.maxEpisodes.compareTo(a.maxEpisodes);
        }

        if (aPrimary != null && bPrimary != null) {
          return _compareSourcePriority(aPrimary.flag, bPrimary.flag);
        }

        return 0;
      });

      mergedSearchResult.value = mergedList;
    } catch (e) {
      logger.w('搜索结果合并失败: ${e.runtimeType}');
      mergedSearchResult.value = searchResult
          .map(_buildFallbackMergedMovie)
          .toList();
    }
  }

  MergedMovieEntity _buildFallbackMergedMovie(MovieDetailEntity movie) {
    final mergedMovie = MergedMovieEntity()..sources = [movie];
    mergedMovie.selectPrimarySource();
    return mergedMovie;
  }

  /// 生成合并键
  ///
  /// 使用严格片名合并，避免正片和解说等相似标题被误合并
  String _generateMergeKey(MovieDetailEntity movie) {
    final strictName = _strictMergeName(movie.vodName ?? '');
    if (strictName.isEmpty) {
      return 'source_${movie.sourceUrl}_${movie.vodId ?? movie.hashCode}';
    }

    // 加入年份信息避免同名不同年份的影片被合并
    String year = movie.vodYear ?? '';
    if (year.isNotEmpty) {
      return 'name_${strictName}_$year';
    }

    return 'name_$strictName';
  }

  String _strictMergeName(String name) {
    return name.trim().toLowerCase();
  }

  /// 评估匹配质量
  MatchQuality _evaluateMatchQuality(MovieDetailEntity movie) {
    // 如果有豆瓣ID,至少是高质量匹配
    if (movie.vodDoubanId != null && movie.vodDoubanId! > 0) {
      return MatchQuality.high;
    }

    // 其他情况默认为中等匹配
    return MatchQuality.medium;
  }

  @override
  void onClose() {
    _maybeSearchRequestId++;
    _searchSessionId++;
    _suggestDebounceWorker.dispose();
    _cancelActiveSearchRequests();
    _clearPendingSearchResults();
    textEditingController.dispose();
    focusNode.dispose();
    scrollController.dispose();
    super.onClose();
  }
}
