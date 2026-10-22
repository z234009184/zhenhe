import 'dart:async';
import 'dart:convert';

import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/data/video_source_entity.dart';
import 'package:zhenhe/app/services/favorite_service.dart';
import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:dio/dio.dart';
import 'package:dio_cache_interceptor/dio_cache_interceptor.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import '../../../../app_session.dart';
import '../../../common/video_player/player_controller.dart';
import '../../search/controllers/search_controller.dart';
import 'video_detail_controller.dart';

class SourceQualityBadge {
  const SourceQualityBadge({required this.label, required this.tone});

  final String label;
  final SourceQualityTone tone;
}

enum SourceQualityTone { primary, success, warning, error, neutral }

/// 多源搜索控制器
/// 负责在影视详情页搜索同一影视的其他播放源
class MultiSourceController extends GetxController {
  static const Duration _sourceSearchTimeout = Duration(seconds: 15);
  static const int _slowSourceThresholdMs = 8000;
  static const int _fastSourceThresholdMs = 2500;

  // 当前影视信息
  late MovieDetailEntity currentMovie;

  // 搜索结果
  final RxList<MovieDetailEntity> alternativeSources =
      <MovieDetailEntity>[].obs;

  // 搜索状态
  final RxBool isSearching = false.obs;
  final RxBool hasSearched = false.obs;
  final RxString searchError = ''.obs;

  // 搜索进度
  final RxInt completedSources = 0.obs;
  final RxInt totalSources = 0.obs;

  // 播放源质量状态
  final RxMap<String, int> sourceResponseMs = <String, int>{}.obs;
  final RxMap<String, bool> sourcePlaybackFailed = <String, bool>{}.obs;
  final RxMap<String, bool> sourceAutoSkipped = <String, bool>{}.obs;

  // 缓存搜索结果 (避免重复搜索)
  static final Map<String, List<MovieDetailEntity>> _searchCache = {};

  Worker? _searchResultWorker;
  Worker? _searchLoadingWorker;

  @override
  void onInit() {
    super.onInit();
    configureFromArguments(_movieFromRouteArguments());
  }

  MovieDetailEntity _movieFromRouteArguments() {
    final routeArguments = Get.arguments;
    if (routeArguments is Map && routeArguments['movie'] is MovieDetailEntity) {
      return routeArguments['movie'] as MovieDetailEntity;
    }
    if (routeArguments is MovieDetailEntity) {
      return routeArguments;
    }
    return MovieDetailEntity();
  }

  void configureFromArguments(
    MovieDetailEntity fallbackMovie, {
    dynamic arguments,
  }) {
    _disposeSearchResultBindings();
    alternativeSources.clear();
    hasSearched.value = false;
    isSearching.value = false;
    searchError.value = '';
    completedSources.value = 0;
    totalSources.value = 0;
    sourceResponseMs.clear();
    sourcePlaybackFailed.clear();
    sourceAutoSkipped.clear();

    final routeArguments = arguments ?? Get.arguments;

    // 检查是否从搜索页传递了完整的源列表
    if (routeArguments is Map && routeArguments.containsKey('allSources')) {
      // 从搜索页传递的参数
      currentMovie = routeArguments['movie'] is MovieDetailEntity
          ? routeArguments['movie'] as MovieDetailEntity
          : fallbackMovie;
      final presetSources = (routeArguments['allSources'] as List)
          .whereType<MovieDetailEntity>()
          .toList();

      logger.i('🔥 从搜索页接收到${presetSources.length}个预设源');
      _applySourceCandidates(presetSources);
      final searchMergeKey = routeArguments['searchMergeKey'] is String
          ? routeArguments['searchMergeKey'] as String
          : null;
      _bindSearchResultUpdates(searchMergeKey);
      hasSearched.value = true; // 标记已搜索,避免重复
    } else {
      // 普通跳转,单个影片数据
      currentMovie = routeArguments is MovieDetailEntity
          ? routeArguments
          : fallbackMovie;
    }
  }

  void _applySourceCandidates(List<MovieDetailEntity> sourceCandidates) {
    alternativeSources.value = _sortMovieSources(
      _mergeMovieSources([currentMovie, ...sourceCandidates]),
    );
    _syncPlayerSourceCandidates();
  }

  void _bindSearchResultUpdates(String? searchMergeKey) {
    if (searchMergeKey == null || !Get.isRegistered<SearchXController>()) {
      return;
    }

    final searchController = Get.find<SearchXController>();

    void syncFromSearch() {
      final latestSources = searchController.sourcesForMergeKey(searchMergeKey);
      if (latestSources != null && latestSources.isNotEmpty) {
        _applySourceCandidates(latestSources);
      }
      isSearching.value = searchController.isSearchLoading.value;
    }

    _searchResultWorker = ever(searchController.mergedSearchResult, (_) {
      syncFromSearch();
    });
    _searchLoadingWorker = ever<bool>(searchController.isSearchLoading, (
      searching,
    ) {
      isSearching.value = searching;
    });

    syncFromSearch();
  }

  void _disposeSearchResultBindings() {
    _searchResultWorker?.dispose();
    _searchResultWorker = null;
    _searchLoadingWorker?.dispose();
    _searchLoadingWorker = null;
  }

  /// 开始搜索其他播放源
  Future<void> searchAlternativeSources() async {
    if (hasSearched.value) {
      logger.i('已搜索过，直接返回缓存结果');
      return;
    }

    if (isSearching.value) {
      logger.w('正在搜索中，跳过重复请求');
      return;
    }

    logger.i('🎬 开始多源搜索');
    logger.i('📋 当前影视: ${currentMovie.vodName}');
    logger.i('📋 当前源: ${currentMovie.sourceName}');

    isSearching.value = true;
    searchError.value = '';
    alternativeSources.clear();

    try {
      alternativeSources.add(currentMovie);
      _syncPlayerSourceCandidates();
      logger.i(
        '✅ 添加当前源: ${currentMovie.sourceName} (flag=${currentMovie.flag})',
      );

      final sourceList = _getSearchableSources();
      if (sourceList.isEmpty) {
        logger.w('⚠️ 当前没有可搜索的播放源，仅保留当前源');
        hasSearched.value = true;
        _syncPlayerSourceCandidates();
        return;
      }

      totalSources.value = sourceList.length;
      completedSources.value = 0;

      final results = await Future.wait(
        sourceList.map(_searchMatchingMovieFromSource),
      );

      final mergedSources = _sortMovieSources(
        _mergeMovieSources([
          currentMovie,
          ...results.whereType<MovieDetailEntity>(),
        ]),
      );
      alternativeSources.value = mergedSources;
      hasSearched.value = true;
      _syncPlayerSourceCandidates();

      logger.i('✅ 多源搜索完成，找到 ${alternativeSources.length} 个播放源');
    } catch (e) {
      logger.e('❌ 多源搜索失败: $e');
      searchError.value = '搜索失败: ${e.toString()}';
    } finally {
      isSearching.value = false;
    }
  }

  Future<MovieDetailEntity?> _searchMatchingMovieFromSource(
    VideoSourceEntity source,
  ) async {
    final stopwatch = Stopwatch()..start();
    try {
      logger.i('🔍 开始搜索源: ${source.name} (${source.url})');
      final searchKeyword = _getSearchKeyword();
      final params = {'ac': 'detail', 'wd': searchKeyword};

      final res = await app.http
          .get(source.url, params: params, options: _buildNoCacheOptions())
          .timeout(_sourceSearchTimeout);
      final resMap = _parseResponse(res);
      final resList = _extractResultList(resMap);
      if (resList.isEmpty) {
        logger.w('⚠️ 源 ${source.name} 未返回任何搜索结果');
        return null;
      }

      final matchedMovie = _findMatchedMovie(resList, source);
      if (matchedMovie == null) {
        logger.i('ℹ️ 源 ${source.name} 未找到严格匹配的同名影片');
        return null;
      }

      if (matchedMovie.getEpisodeList().isEmpty && matchedMovie.vodId != null) {
        final detailMovie = await _fetchDetailById(source, matchedMovie.vodId!);
        if (detailMovie != null) {
          _markSourceResponse(detailMovie, stopwatch.elapsedMilliseconds);
        }
        return detailMovie;
      }

      _markSourceResponse(matchedMovie, stopwatch.elapsedMilliseconds);
      return matchedMovie;
    } catch (e) {
      logger.w('搜索源 ${source.name} 失败: $e');
    } finally {
      stopwatch.stop();
      completedSources.value++;
    }

    return null;
  }

  Future<MovieDetailEntity?> _fetchDetailById(
    VideoSourceEntity source,
    int vodId,
  ) async {
    try {
      final res = await app.http
          .get(
            source.url,
            params: {'ac': 'detail', 'ids': vodId.toString()},
            options: _buildNoCacheOptions(),
          )
          .timeout(_sourceSearchTimeout);
      final resMap = _parseResponse(res);
      final resList = _extractResultList(resMap);
      if (resList.isEmpty || resList.first is! Map) {
        return null;
      }

      return _movieFromSource(
        Map<String, dynamic>.from(resList.first as Map),
        source,
      );
    } catch (e) {
      logger.w('源 ${source.name} 获取详情失败: $e');
      return null;
    }
  }

  /// 获取搜索关键词
  String _getSearchKeyword() {
    // 优先使用影视名称
    if (currentMovie.vodName != null && currentMovie.vodName!.isNotEmpty) {
      return currentMovie.vodName!;
    }

    // 备用：使用英文名
    if (currentMovie.vodEn != null && currentMovie.vodEn!.isNotEmpty) {
      return currentMovie.vodEn!;
    }

    // 最后备用：使用副标题
    if (currentMovie.vodSub != null && currentMovie.vodSub!.isNotEmpty) {
      return currentMovie.vodSub!;
    }

    throw Exception('无法获取有效的搜索关键词');
  }

  /// 获取启用的源
  List<VideoSourceEntity> _getSearchableSources() {
    final allSources = app.sources.isNotEmpty
        ? app.sources
        : [...app.defaultSources, ...app.customSources];
    final storage = GetStorage('SourceFilter');
    final sourceEnabledMap = <String, bool>{};
    for (final source in allSources) {
      final key = 'source_${source.url}_${source.flag}';
      sourceEnabledMap[source.url] = storage.read(key) ?? true;
    }

    final searchableSources = FavoriteService.filterSearchableSources(
      allSources: allSources,
      sourceEnabledMap: sourceEnabledMap,
      sensitiveOn: app.sensitiveIsOn.value,
      isVipUser: app.isVipUser.value,
    );

    logger.i('过滤后的可搜索源数量: ${searchableSources.length}');
    return searchableSources;
  }

  /// 解析响应数据
  Map<String, dynamic> _parseResponse(dynamic res) {
    if (res is String) {
      final decoded = jsonDecode(res);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    }
    if (res is Map) {
      return Map<String, dynamic>.from(res);
    }
    return <String, dynamic>{};
  }

  Options _buildNoCacheOptions() {
    return app.http.cacheOptions
        .copyWith(policy: CachePolicy.noCache)
        .toOptions();
  }

  List<dynamic> _extractResultList(Map<String, dynamic> resMap) {
    final dynamic nestedData = resMap['data'];
    if (resMap['list'] is List) {
      return resMap['list'] as List<dynamic>;
    }
    if (nestedData is Map && nestedData['list'] is List) {
      return nestedData['list'] as List<dynamic>;
    }
    if (resMap['results'] is List) {
      return resMap['results'] as List<dynamic>;
    }
    if (resMap['items'] is List) {
      return resMap['items'] as List<dynamic>;
    }
    return <dynamic>[];
  }

  MovieDetailEntity? _findMatchedMovie(
    List<dynamic> resList,
    VideoSourceEntity source,
  ) {
    for (final item in resList) {
      if (item is! Map) continue;
      final movie = _movieFromSource(Map<String, dynamic>.from(item), source);
      if (_isStrictSameMovie(movie)) {
        return movie;
      }
    }
    return null;
  }

  MovieDetailEntity _movieFromSource(
    Map<String, dynamic> json,
    VideoSourceEntity source,
  ) {
    final movie = MovieDetailEntity.fromJson(json);
    movie.sourceName = source.name;
    movie.sourceUrl = source.url;
    movie.flag = source.flag;
    movie.jxUrl = source.jx_url;
    movie.danmakuApiUrl = source.danmakuApiUrl;
    movie.vodReurl = source.json_parse;
    return movie;
  }

  void _markSourceResponse(MovieDetailEntity source, int elapsedMs) {
    final key = _sourceStatusKey(source);
    if (key.isEmpty) return;
    sourceResponseMs[key] = elapsedMs;
  }

  bool _isStrictSameMovie(MovieDetailEntity movie) {
    final currentDoubanId = currentMovie.vodDoubanId;
    final movieDoubanId = movie.vodDoubanId;
    if (currentDoubanId != null &&
        currentDoubanId > 0 &&
        movieDoubanId != null &&
        movieDoubanId > 0) {
      return currentDoubanId == movieDoubanId;
    }

    final currentTitle = _normalizeTitle(currentMovie.vodName ?? '');
    final movieTitle = _normalizeTitle(movie.vodName ?? '');
    if (currentTitle.isEmpty || movieTitle.isEmpty) {
      return false;
    }
    if (currentTitle != movieTitle) {
      return false;
    }

    final currentYear = (currentMovie.vodYear ?? '').trim();
    final movieYear = (movie.vodYear ?? '').trim();
    if (currentYear.isNotEmpty &&
        movieYear.isNotEmpty &&
        currentYear != movieYear) {
      return false;
    }

    return true;
  }

  String _normalizeTitle(String value) {
    final buffer = StringBuffer();
    for (final codeUnit in value.toLowerCase().codeUnits) {
      final char = String.fromCharCode(codeUnit);
      if (char.trim().isEmpty) {
        continue;
      }
      buffer.write(char);
    }
    return buffer.toString();
  }

  List<MovieDetailEntity> _mergeMovieSources(List<MovieDetailEntity> sources) {
    final uniqueSources = <String, MovieDetailEntity>{};

    for (final source in sources) {
      if (source.sourceUrl.isEmpty && source.vodId == null) {
        continue;
      }
      final key = '${source.sourceUrl}|${source.vodId ?? ''}';
      final current = uniqueSources[key];
      if (current == null) {
        uniqueSources[key] = source;
        continue;
      }

      if (source.getEpisodeList().length > current.getEpisodeList().length) {
        uniqueSources[key] = source;
      }
    }

    return uniqueSources.values.toList();
  }

  List<MovieDetailEntity> _sortMovieSources(List<MovieDetailEntity> sources) {
    final sorted = [...sources];
    sorted.sort((a, b) {
      final currentCompare = _compareCurrentSourceFirst(a, b);
      if (currentCompare != 0) {
        return currentCompare;
      }

      if (isVipSmartSourceEnabled) {
        final failureCompare = _compareFailureState(a, b);
        if (failureCompare != 0) {
          return failureCompare;
        }

        final sourcePriority = _compareSourcePriority(a.flag, b.flag);
        if (sourcePriority != 0) {
          return sourcePriority;
        }

        final responseCompare = _compareSourceResponse(a, b);
        if (responseCompare != 0) {
          return responseCompare;
        }

        final episodeCompare = b.getEpisodeList().length.compareTo(
          a.getEpisodeList().length,
        );
        if (episodeCompare != 0) {
          return episodeCompare;
        }

        return a.sourceName.compareTo(b.sourceName);
      }

      final sourcePriority = _compareSourcePriority(a.flag, b.flag);
      if (sourcePriority != 0) {
        return sourcePriority;
      }

      final episodeCompare = b.getEpisodeList().length.compareTo(
        a.getEpisodeList().length,
      );
      if (episodeCompare != 0) {
        return episodeCompare;
      }

      return a.sourceName.compareTo(b.sourceName);
    });
    return sorted;
  }

  bool get isVipSmartSourceEnabled {
    try {
      return app.isVipUser.value;
    } catch (_) {
      return false;
    }
  }

  @visibleForTesting
  List<MovieDetailEntity> sortMovieSourcesForTesting(
    List<MovieDetailEntity> sources,
  ) {
    return _sortMovieSources(sources);
  }

  int _compareCurrentSourceFirst(MovieDetailEntity a, MovieDetailEntity b) {
    final aIsCurrent =
        a.sourceUrl == currentMovie.sourceUrl && a.vodId == currentMovie.vodId;
    final bIsCurrent =
        b.sourceUrl == currentMovie.sourceUrl && b.vodId == currentMovie.vodId;
    if (aIsCurrent == bIsCurrent) {
      return 0;
    }
    return aIsCurrent ? -1 : 1;
  }

  /// 比较源优先级：按 flag 从大到小，越大优先级越高
  int _compareSourcePriority(int aFlag, int bFlag) {
    return bFlag.compareTo(aFlag);
  }

  int _compareFailureState(MovieDetailEntity a, MovieDetailEntity b) {
    return _sourceFailureScore(a).compareTo(_sourceFailureScore(b));
  }

  int _sourceFailureScore(MovieDetailEntity source) {
    final key = _sourceStatusKey(source);
    if (key.isEmpty) return 0;
    if (sourceAutoSkipped[key] == true) return 2;
    if (sourcePlaybackFailed[key] == true) return 1;
    return 0;
  }

  int _compareSourceResponse(MovieDetailEntity a, MovieDetailEntity b) {
    final aKey = _sourceStatusKey(a);
    final bKey = _sourceStatusKey(b);
    final aMs = aKey.isEmpty ? null : sourceResponseMs[aKey];
    final bMs = bKey.isEmpty ? null : sourceResponseMs[bKey];
    final responseScoreCompare = _sourceResponseScore(
      aMs,
    ).compareTo(_sourceResponseScore(bMs));
    if (responseScoreCompare != 0) {
      return responseScoreCompare;
    }
    if (aMs != null && bMs != null) {
      return aMs.compareTo(bMs);
    }
    return 0;
  }

  int _sourceResponseScore(int? responseMs) {
    if (responseMs == null) return 1;
    if (responseMs <= _fastSourceThresholdMs) return 0;
    if (responseMs >= _slowSourceThresholdMs) return 2;
    return 1;
  }

  /// 切换到指定源
  Future<void> switchToSource(MovieDetailEntity targetMovie) async {
    try {
      logger.i('切换到源: ${targetMovie.sourceName}');

      // 获取视频详情控制器
      final videoDetailController = Get.find<VideoDetailController>();
      final playerController = videoDetailController.playerController;
      final currentEpisodes = videoDetailController.episodes.isNotEmpty
          ? videoDetailController.episodes
          : videoDetailController.movieEntity.getEpisodeList();
      final currentEpisodeIndex = playerController.curEpisodeIndex.value;
      final targetEpisodes = targetMovie.getEpisodeList();
      final targetEpisodeIndex = resolveSwitchEpisodeIndex(
        currentEpisodes: currentEpisodes,
        targetEpisodes: targetEpisodes,
        currentIndex: currentEpisodeIndex,
      );
      final resumePosition = _resolveSwitchResumePosition(
        playerController,
        videoDetailController.movieEntity,
      );
      final currentDuration =
          playerController.playerValue?.duration.inSeconds ??
          videoDetailController.movieEntity.historyDuration;

      // 先暂停当前播放器，确保旧播放器停止播放
      try {
        await playerController.pause();
        logger.d('已暂停当前播放器');
      } catch (e) {
        logger.w('暂停播放器失败: $e');
      }

      targetMovie.historyPlayIndex = targetEpisodeIndex;
      targetMovie.historyPosition = resumePosition.inSeconds;
      targetMovie.historyDuration = currentDuration;
      markSourcePlaybackHealthy(targetMovie);

      videoDetailController.syncFailoverSource(targetMovie, targetEpisodeIndex);

      // 保留当前观看上下文：优先映射同名剧集，匹配不到再按索引兜底。
      if (targetEpisodes.isNotEmpty) {
        videoDetailController.playWithIndex(
          targetEpisodeIndex,
          position: resumePosition,
        );
      }

      // 更新当前影视引用
      currentMovie = targetMovie;

      final episodeText = targetEpisodes.isEmpty
          ? ''
          : '，继续第 ${targetEpisodeIndex + 1} 集';
      ToastUtil.show('已切换到 ${targetMovie.sourceName}$episodeText');
    } catch (e) {
      logger.e('切换播放源失败: $e');
      ToastUtil.show('切换播放源失败');
    }
  }

  @visibleForTesting
  int resolveSwitchEpisodeIndex({
    required List<MovieEpisodeEntity> currentEpisodes,
    required List<MovieEpisodeEntity> targetEpisodes,
    required int currentIndex,
  }) {
    return mapMovieEpisodeIndex(
      currentEpisodes: currentEpisodes,
      latestEpisodes: targetEpisodes,
      previousIndex: currentIndex,
    );
  }

  Duration _resolveSwitchResumePosition(
    PlayerController playerController,
    MovieDetailEntity currentMovie,
  ) {
    final playerValue = playerController.playerValue;
    if (playerValue != null && playerValue.isInitialized) {
      return playerValue.position;
    }
    return Duration(seconds: currentMovie.historyPosition);
  }

  void markSourcePlaybackFailure(
    MovieDetailEntity source, {
    bool autoSkipped = false,
  }) {
    final key = _sourceStatusKey(source);
    if (key.isEmpty) return;
    sourcePlaybackFailed[key] = true;
    if (autoSkipped) {
      sourceAutoSkipped[key] = true;
    }
  }

  bool isSourcePlaybackFailed(MovieDetailEntity source) {
    final key = _sourceStatusKey(source);
    if (key.isEmpty) return false;
    return sourcePlaybackFailed[key] == true || sourceAutoSkipped[key] == true;
  }

  void markSourcePlaybackHealthy(MovieDetailEntity source) {
    final key = _sourceStatusKey(source);
    if (key.isEmpty) return;
    sourcePlaybackFailed.remove(key);
    sourceAutoSkipped.remove(key);
  }

  List<SourceQualityBadge> buildSourceQualityBadges(
    MovieDetailEntity source, {
    required bool isCurrent,
    bool isSmartRecommended = false,
  }) {
    final key = _sourceStatusKey(source);
    final badges = <SourceQualityBadge>[];

    if (isCurrent) {
      badges.add(
        const SourceQualityBadge(label: '当前', tone: SourceQualityTone.primary),
      );
    }

    if (isSmartRecommended) {
      badges.add(
        const SourceQualityBadge(
          label: '智能推荐',
          tone: SourceQualityTone.primary,
        ),
      );
    }

    if (key.isNotEmpty && sourceAutoSkipped[key] == true) {
      badges.add(
        const SourceQualityBadge(label: '已自动避开', tone: SourceQualityTone.error),
      );
    } else if (key.isNotEmpty && sourcePlaybackFailed[key] == true) {
      badges.add(
        const SourceQualityBadge(label: '失败过', tone: SourceQualityTone.warning),
      );
    }

    if (source.flag >= 100) {
      badges.add(
        const SourceQualityBadge(label: '推荐', tone: SourceQualityTone.success),
      );
    }

    final responseMs = key.isEmpty ? null : sourceResponseMs[key];
    if (responseMs != null) {
      if (responseMs >= _slowSourceThresholdMs) {
        badges.add(
          const SourceQualityBadge(
            label: '响应慢',
            tone: SourceQualityTone.warning,
          ),
        );
      } else if (responseMs <= _fastSourceThresholdMs) {
        badges.add(
          const SourceQualityBadge(
            label: '响应快',
            tone: SourceQualityTone.success,
          ),
        );
      }
    }

    if (badges.isEmpty) {
      badges.add(
        const SourceQualityBadge(label: '可播放', tone: SourceQualityTone.neutral),
      );
    }
    return badges;
  }

  bool isSmartRecommendedSource(MovieDetailEntity source) {
    if (!isVipSmartSourceEnabled || alternativeSources.length <= 1) {
      return false;
    }

    MovieDetailEntity? recommended;
    for (final candidate in alternativeSources) {
      if (!_isCurrentSource(candidate) &&
          candidate.getEpisodeList().isNotEmpty &&
          !isSourcePlaybackFailed(candidate)) {
        recommended = candidate;
        break;
      }
    }
    return recommended != null && _isSameSource(recommended, source);
  }

  bool _isCurrentSource(MovieDetailEntity source) {
    return _isSameSource(source, currentMovie);
  }

  bool _isSameSource(MovieDetailEntity a, MovieDetailEntity b) {
    return a.sourceUrl == b.sourceUrl && a.vodId == b.vodId;
  }

  String _sourceStatusKey(MovieDetailEntity source) {
    if (source.sourceUrl.isNotEmpty) {
      return source.sourceUrl;
    }
    if (source.sourceName.isNotEmpty) {
      return source.sourceName;
    }
    return source.vodId?.toString() ?? '';
  }

  void _syncPlayerSourceCandidates({MovieDetailEntity? activeMovie}) {
    if (!Get.isRegistered<PlayerController>()) {
      return;
    }

    final sources = alternativeSources.isEmpty
        ? [activeMovie ?? currentMovie]
        : alternativeSources.toList();

    Get.find<PlayerController>().setSourceCandidates(
      sources,
      activeMovie: activeMovie ?? currentMovie,
    );
  }

  /// 获取搜索进度百分比
  double get searchProgress {
    if (totalSources.value == 0) return 0.0;
    return completedSources.value / totalSources.value;
  }

  /// 清除缓存
  static void clearCache() {
    _searchCache.clear();
    logger.i('多源搜索缓存已清除');
  }

  /// 清除当前搜索结果
  void clearResults() {
    _disposeSearchResultBindings();
    alternativeSources.clear();
    hasSearched.value = false;
    searchError.value = '';
    completedSources.value = 0;
    totalSources.value = 0;
  }

  @override
  void onClose() {
    _disposeSearchResultBindings();
    super.onClose();
  }
}
