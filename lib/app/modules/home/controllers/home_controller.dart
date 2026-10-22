import 'package:zhenhe/app/data/movie_info_entity.dart';
import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/data/type_model.dart';
import 'package:zhenhe/app/modules/home/controllers/home_category_controller.dart';
import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:zhenhe/app/utils/performance_util.dart';
import 'package:zhenhe/app/utils/performance_monitor.dart';
import 'package:zhenhe/app/utils/image_preload_util.dart';
import 'package:zhenhe/app/services/douban_proxy_service.dart';
import 'package:zhenhe/app_session.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../routes/app_pages.dart';

class HomeController extends GetxController
    with GetSingleTickerProviderStateMixin {
  static const Duration _continuePromptMaxAge = Duration(days: 7);
  static const Duration _continuePromptEntranceDelay = Duration(
    milliseconds: 420,
  );

  // 使用懒加载和缓存优化数据管理
  late TabController tabController;

  // 响应式数据，支持懒加载
  final RxList<TypeModel> _tabs = <TypeModel>[].obs;
  final RxList<TypeModel> _hotList = <TypeModel>[].obs;
  final RxList<TypeModel> _discoverList = <TypeModel>[].obs;

  // Getters
  List<TypeModel> get tabs => _tabs;
  List<TypeModel> get hotList => _hotList;
  List<TypeModel> get discoverList => _discoverList;

  DateTime? _lastPressedAt;
  bool _isOpeningShortDrama = false;
  final Rxn<MovieDetailEntity> latestContinueRecord = Rxn<MovieDetailEntity>();
  bool isContinuePromptVisible = true;
  bool isContinuePromptMounted = false;
  int refreshVersion = 0;
  bool _hasPlayedContinuePromptEntrance = false;
  bool _hasDismissedContinuePromptForSession = false;
  int _continuePromptEntranceToken = 0;
  Worker? _routeWorker;

  /// 懒加载标签页数据
  void loadTabs() {
    final tabs = [
      TypeModel(typeName: '推荐'),
      TypeModel(typeName: '电视剧'),
      TypeModel(typeName: '电影'),
      TypeModel(typeName: '综艺'),
      TypeModel(typeName: '动漫'),
      TypeModel(typeName: '纪录片'),
    ];
    _tabs.assignAll(tabs);
  }

  /// 懒加载热门列表数据
  void loadHotList() {
    final hotList = [
      TypeModel(typeName: '国产剧'),
      TypeModel(typeName: '综艺'),
      TypeModel(typeName: '美剧'),
      TypeModel(typeName: '日剧'),
      TypeModel(typeName: '韩剧'),
      TypeModel(typeName: '港剧'),
      TypeModel(typeName: '日本动画'),
    ];
    _hotList.assignAll(hotList);
  }

  /// 懒加载发现列表数据
  void loadDiscoverList() {
    final discoverList = [
      TypeModel(typeName: '热门'),
      TypeModel(typeName: '最新'),
      TypeModel(typeName: '豆瓣高分'),
      TypeModel(typeName: '华语'),
      TypeModel(typeName: '欧美'),
      TypeModel(typeName: '韩国'),
      TypeModel(typeName: '日本'),
      TypeModel(typeName: '动作'),
      TypeModel(typeName: '喜剧'),
      TypeModel(typeName: '爱情'),
      TypeModel(typeName: '科幻'),
      TypeModel(typeName: '悬疑'),
      TypeModel(typeName: '恐怖'),
      TypeModel(typeName: '文艺'),
    ];
    _discoverList.assignAll(discoverList);
  }

  /// 优化的类型列表加载（带缓存和性能监控）
  Future<List<MovieInfoEntity>> loadTypeList(
    String type,
    String tag, {
    int limit = 10,
  }) async {
    final cacheKey = 'type_list_${type}_${tag}_$limit';

    return await PerformanceUtil.monitorPerformance(
      'loadTypeList_${type}_$tag',
      () async {
        // 先尝试从缓存获取
        final cached = PerformanceUtil.getCache<List<MovieInfoEntity>>(
          cacheKey,
        );
        if (cached != null) {
          return cached;
        }

        try {
          Map<String, dynamic> params = {
            'type': type,
            'tag': tag,
            'sort': 'recommend',
            'page_start': 0,
            'page_limit': limit,
          };

          // 通过共享缓存请求豆瓣（内部处理缓存查询和降级）
          final resMap =
              await DoubanProxyService.request(
                    '/j/search_subjects',
                    API.dbNewListUrl,
                    params,
                  )
                  as Map?;

          if (resMap == null) return [];

          List resList = resMap['subjects'] ?? [];
          final result = resList
              .map((e) => MovieInfoEntity.fromJson(e as Map<String, dynamic>))
              .toList();

          // 缓存结果
          PerformanceUtil.setCache(
            cacheKey,
            result,
            expiry: const Duration(minutes: 15),
          );

          return result;
        } catch (e) {
          logger.e('加载类型列表失败: $e');
          return [];
        }
      },
    );
  }

  bool willPopScope() {
    if (GetPlatform.isAndroid &&
        (_lastPressedAt == null ||
            DateTime.now().difference(_lastPressedAt!) >
                Duration(seconds: 1))) {
      //两次点击间隔超过1秒则重新计时
      _lastPressedAt = DateTime.now();
      ToastUtil.show('再次操作退出应用');
      return false;
    }
    return true;
  }

  void onJumpProfile() {
    Get.toNamed(Routes.PROFILE);
  }

  void onJumpHomeMore(String type, String tag) {
    Get.toNamed(Routes.HOME_MORE, arguments: {'type': type, 'tag': tag});
  }

  void onJumpHistory() {
    Get.toNamed(Routes.HISTORY);
  }

  void onJumpHomeSift() {
    Get.toNamed(Routes.HOME_SIFT);
  }

  void onJumpSearch([String? name]) {
    Get.toNamed(Routes.SEARCH, arguments: name);
  }

  Future<void> onJumpShortDrama() async {
    if (_isOpeningShortDrama || isClosed) return;
    _isOpeningShortDrama = true;
    try {
      await Get.toNamed(Routes.SHORT_VIDEO);
    } finally {
      _isOpeningShortDrama = false;
    }
  }

  void onJumpLive() {
    Get.toNamed(Routes.LIVE_DETAIL);
  }

  Future<void> loadLatestContinueRecord({bool animateEntrance = false}) async {
    final localHistory = app.historyService.getHistoryList();
    _applyContinueRecord(
      _pickContinueRecord(localHistory),
      animateEntrance: animateEntrance,
    );

    if (app.isLogin()) {
      await app.historyService.refreshHistoryFromRemote();
      final refreshedHistory = app.historyService.getHistoryList();
      _applyContinueRecord(
        _pickContinueRecord(refreshedHistory),
        animateEntrance: animateEntrance,
      );
    }
  }

  void _applyContinueRecord(
    MovieDetailEntity? entity, {
    required bool animateEntrance,
  }) {
    latestContinueRecord.value = entity;

    if (entity == null) {
      _continuePromptEntranceToken++;
      isContinuePromptVisible = false;
      isContinuePromptMounted = false;
      update();
      return;
    }

    if (_hasDismissedContinuePromptForSession) {
      _continuePromptEntranceToken++;
      isContinuePromptVisible = false;
      isContinuePromptMounted = false;
      update();
      return;
    }

    isContinuePromptVisible = true;

    if (animateEntrance && !_hasPlayedContinuePromptEntrance) {
      isContinuePromptMounted = false;
      update();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (isClosed) return;
        final currentToken = ++_continuePromptEntranceToken;
        Future.delayed(_continuePromptEntranceDelay, () {
          if (isClosed) return;
          if (currentToken != _continuePromptEntranceToken) return;
          if (latestContinueRecord.value == null || !isContinuePromptVisible) {
            return;
          }
          isContinuePromptMounted = true;
          _hasPlayedContinuePromptEntrance = true;
          update();
        });
      });
      return;
    }

    _continuePromptEntranceToken++;
    isContinuePromptMounted = true;
    update();
  }

  MovieDetailEntity? _pickContinueRecord(List<MovieDetailEntity> historyList) {
    final now = DateTime.now();

    for (final entity in historyList) {
      if (entity.historyTime <= 0) continue;
      if (entity.getEpisodeList().isEmpty) continue;

      final watchedAt = DateTime.fromMillisecondsSinceEpoch(entity.historyTime);
      if (now.difference(watchedAt) > _continuePromptMaxAge) continue;

      if (_isCompleted(entity)) continue;

      final hasProgress = entity.historyPosition > 0;
      final hasEpisodeProgress = entity.historyPlayIndex > 0;
      if (hasProgress || hasEpisodeProgress) {
        return entity;
      }
    }
    return null;
  }

  bool _isCompleted(MovieDetailEntity entity) {
    final duration = entity.historyDuration;
    if (duration <= 0) {
      return false;
    }

    final progress = entity.historyPosition / duration;
    return entity.historyPosition >= duration - 3 || progress >= 0.95;
  }

  String formatLastWatchTime(MovieDetailEntity entity) {
    return app.historyService.formatLastWatchTime(entity);
  }

  void dismissContinuePrompt() {
    _continuePromptEntranceToken++;
    _hasDismissedContinuePromptForSession = true;
    isContinuePromptVisible = false;
    isContinuePromptMounted = false;
    update();
  }

  void continueWatching(MovieDetailEntity entity) {
    isContinuePromptVisible = false;
    update();

    if (entity.isShortDrama) {
      Get.toNamed(
        Routes.SHORT_DRAMA_EPISODE,
        arguments: {
          'drama': entity,
          'startEpisodeIndex': entity.historyPlayIndex,
          'startPosition': entity.historyPosition,
        },
      );
      return;
    }

    Get.toNamed(Routes.VIDEO_DETAIL, arguments: entity);
  }

  void onTapNotice() {
    app.showNotice(isAuto: false);
  }

  Future<void> refreshHomeData(String currentTabName) async {
    refreshVersion++;

    for (final type in _hotList) {
      type.movieList = [];
    }
    for (final type in _discoverList) {
      type.movieList = [];
    }

    PerformanceUtil.clearAllCache();
    ImagePreloadUtil.clearPreloadCache();

    await loadLatestContinueRecord();

    if (currentTabName == '推荐') {
      update();
      return;
    }

    final tag = currentTabName;
    if (Get.isRegistered<HomeCategoryController>(tag: tag)) {
      await Get.find<HomeCategoryController>(tag: tag).refreshData();
    }
    update();
  }

  @override
  void onInit() {
    super.onInit();

    // 启用性能监控
    PerformanceMonitor.enable();

    // 注册性能监控
    PerformanceUtil.registerController('HomeController', this);

    _routeWorker = ever<String>(app.currentRoute, (route) {
      if (route == Routes.ROOT && !isClosed) {
        loadLatestContinueRecord();
      }
    });

    // 懒加载基础数据
    _initializeData();
    loadLatestContinueRecord(animateEntrance: true);
    update();
  }

  @override
  void onClose() {
    // 打印性能报告
    PerformanceMonitor.printPerformanceReport();

    // 注销性能监控
    PerformanceUtil.unregisterController('HomeController');

    _routeWorker?.dispose();

    // 清理TabController
    tabController.dispose();

    super.onClose();
  }

  /// 初始化数据
  Future<void> _initializeData() async {
    // 并行加载基础数据
    loadTabs();
    loadHotList();
    loadDiscoverList();
    tabController = TabController(length: _tabs.length, vsync: this);

    // 预加载图片
    _preloadImages();
  }

  /// 预加载图片
  Future<void> _preloadImages() async {
    try {
      await ImagePreloadUtil.preloadHomeImages(_hotList, _discoverList);
    } catch (e) {
      logger.w('预加载图片失败: $e');
    }
  }
}
