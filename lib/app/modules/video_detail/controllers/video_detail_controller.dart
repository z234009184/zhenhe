import 'dart:convert';
import 'dart:async';

import 'package:zhenhe/app/common/video_player/player_controller.dart';
import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:zhenhe/app/utils/extension.dart';
import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:zhenhe/app/utils/downloader/download_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../app_session.dart';
import '../../../common/douban_id_mixin.dart';
import 'multi_source_controller.dart';

class VideoDetailController extends GetxController
    with ScrollMixin, DoubanIdMixin {
  final PlayerController playerController = Get.put(PlayerController());
  DateTime? _lastCallbackTime;
  bool _isRefreshingLatestDetail = false;
  bool _hasHandledPlaybackCompleted = false;
  int? _lastPlaybackEpisodeIndex;
  int? _lastPlaybackGeneration;
  final RxBool isFavorited = false.obs;
  final Rxn<Widget> detailOverlay = Rxn<Widget>();

  @override
  MovieDetailEntity movieEntity = _getArguments();

  static MovieDetailEntity _getArguments() {
    final args = Get.arguments;
    if (args is Map && args.containsKey('movie')) {
      return args['movie'] as MovieDetailEntity;
    }
    return args as MovieDetailEntity;
  }

  List<MovieEpisodeEntity> episodes = [];
  static const int episodeSegmentSize = 30;
  int selectedEpisodeSegment = 0;

  final multiSourceController = Get.put(MultiSourceController());

  @override
  void onInit() {
    super.onInit();

    multiSourceController.configureFromArguments(
      movieEntity,
      arguments: Get.arguments,
    );
    fetchIsFavorite();

    episodes = movieEntity.getEpisodeList();
    // 收藏中的旧记录可能没有保存剧集列表。播放器组件会在详情刷新完成前
    // 立即构建，因此必须先设置影片对象，避免读取未初始化的 late 字段。
    setupPlayerControllerData();
    if (episodes.isNotEmpty) {
      playWithIndex(
        movieEntity.historyPlayIndex,
        position: Duration(seconds: movieEntity.historyPosition),
      );
    } else {
      playerController.update();
    }

    _refreshLatestMovieDetail();

    // 自动检查并获取豆瓣ID，然后加载完整详情
    checkAndFetchDoubanId().then((_) {
      loadDoubanMovieDetail();
    });

    // 启动多源搜索（异步，不阻塞当前播放）
    _startMultiSourceSearch();
  }

  @override
  void updateMovieEntityDoubanId(String doubanId) {
    // 更新影视实体的豆瓣ID
    movieEntity.vodDoubanId = int.tryParse(doubanId);
    update();
  }

  /// 启动多源搜索
  void _startMultiSourceSearch() {
    // 延迟启动，避免影响当前播放
    Future.delayed(const Duration(seconds: 2), () {
      multiSourceController.searchAlternativeSources();
    });
  }

  /// 初始化设置播放器相关
  void setupPlayerControllerData() {
    playerController.videoListener = videoStateListener;
    playerController.setDataSource(movieEntity: movieEntity);
  }

  void syncFailoverSource(MovieDetailEntity targetMovie, int episodeIndex) {
    movieEntity = targetMovie;
    episodes = targetMovie.getEpisodeList();
    multiSourceController.currentMovie = targetMovie;

    playerController.movieEntity = targetMovie;
    playerController.episodes = episodes;
    playerController.name = targetMovie.vodName ?? '';
    if (targetMovie.jxUrl.isNotEmpty) {
      playerController.webParseUrl = targetMovie.jxUrl;
    }
    if (episodes.isNotEmpty) {
      final safeIndex = _clampEpisodeIndex(episodeIndex, episodes.length);
      playerController.curEpisodeIndex.value = safeIndex;
      playerController.title.value = episodes[safeIndex].name;
      syncEpisodeSegmentWithIndex(safeIndex);
    }

    update();
  }

  Future<void> _refreshLatestMovieDetail() async {
    if (_isRefreshingLatestDetail ||
        movieEntity.vodId == null ||
        movieEntity.sourceUrl.isEmpty) {
      return;
    }

    _isRefreshingLatestDetail = true;
    try {
      final res = await app.http.get(
        movieEntity.sourceUrl,
        params: {'ac': 'detail', 'ids': movieEntity.vodId.toString()},
      );
      final latestMovieEntity = _parseLatestMovieEntity(res);
      if (latestMovieEntity == null) {
        return;
      }

      final latestEpisodes = latestMovieEntity.getEpisodeList();
      if (episodes.isNotEmpty && latestEpisodes.isEmpty) {
        logger.w('详情刷新返回空剧集，继续使用本地缓存');
        return;
      }

      final refreshResult = mergeMovieDetailWithLatest(
        currentEntity: movieEntity,
        latestEntity: latestMovieEntity,
        currentPlayIndex: playerController.curEpisodeIndex.value,
      );
      _applyLatestMovieEntity(refreshResult, hadEpisodes: episodes.isNotEmpty);
      _syncHistoryCache();

      logger.i('详情页已刷新最新详情: ${movieEntity.vodName}，最新剧集数 ${episodes.length}');
    } catch (e, stackTrace) {
      logger.w('详情页刷新最新详情失败，继续使用本地缓存: $e');
      logger.d(stackTrace.toString());
    } finally {
      _isRefreshingLatestDetail = false;
    }
  }

  MovieDetailEntity? _parseLatestMovieEntity(dynamic res) {
    Map<String, dynamic> resMap = {};
    if (res is String) {
      resMap = Map<String, dynamic>.from(jsonDecode(res) as Map);
    } else if (res is Map) {
      resMap = Map<String, dynamic>.from(res);
    } else {
      return null;
    }

    List<dynamic> resList = [];
    if (resMap['list'] is List) {
      resList = resMap['list'] as List<dynamic>;
    } else if (resMap['data'] is Map &&
        (resMap['data'] as Map)['list'] is List) {
      resList = (resMap['data'] as Map)['list'] as List<dynamic>;
    }

    if (resList.isEmpty || resList.first is! Map) {
      logger.w('详情刷新响应缺少有效 list 数据');
      return null;
    }

    return MovieDetailEntity.fromJson(
      Map<String, dynamic>.from(resList.first as Map),
    );
  }

  void _applyLatestMovieEntity(
    MovieDetailRefreshResult refreshResult, {
    required bool hadEpisodes,
  }) {
    movieEntity = refreshResult.movieEntity;
    episodes = movieEntity.getEpisodeList();

    multiSourceController.currentMovie = movieEntity;
    final sourceIndex = multiSourceController.alternativeSources.indexWhere(
      (source) =>
          source.sourceUrl == movieEntity.sourceUrl &&
          source.vodId == movieEntity.vodId,
    );
    if (sourceIndex != -1) {
      multiSourceController.alternativeSources[sourceIndex] = movieEntity;
    }
    playerController.setSourceCandidates(
      multiSourceController.alternativeSources.isEmpty
          ? [movieEntity]
          : multiSourceController.alternativeSources.toList(),
      activeMovie: movieEntity,
    );

    if (!hadEpisodes && episodes.isNotEmpty) {
      setupPlayerControllerData();
      playWithIndex(
        movieEntity.historyPlayIndex,
        position: Duration(seconds: movieEntity.historyPosition),
      );
      return;
    }

    playerController.videoListener = videoStateListener;
    playerController.movieEntity = movieEntity;
    playerController.episodes = episodes;
    playerController.name = movieEntity.vodName ?? '';
    if (movieEntity.jxUrl.isNotEmpty) {
      playerController.webParseUrl = movieEntity.jxUrl;
    }

    if (episodes.isNotEmpty) {
      final safeIndex = _clampEpisodeIndex(
        refreshResult.activeEpisodeIndex,
        episodes.length,
      );
      playerController.curEpisodeIndex.value = safeIndex;
      playerController.title.value = episodes[safeIndex].name;
      syncEpisodeSegmentWithIndex(safeIndex);
    }

    playerController.update();
    update();
  }

  void _syncHistoryCache() {
    if (movieEntity.vodId == null || movieEntity.historyTime <= 0) {
      return;
    }

    Future<void>.delayed(Duration.zero, () {
      try {
        unawaited(playerController.savePlaybackHistory(movieEntity));
      } catch (e) {
        logger.w('同步本地历史失败: $e');
      }
    });
  }

  int _clampEpisodeIndex(int index, int length) {
    if (length <= 0) {
      return 0;
    }
    if (index < 0) {
      return 0;
    }
    if (index >= length) {
      return length - 1;
    }
    return index;
  }

  int get episodeSegmentCount {
    if (episodes.isEmpty) {
      return 0;
    }
    return ((episodes.length - 1) ~/ episodeSegmentSize) + 1;
  }

  List<int> get visibleEpisodeIndexes {
    if (episodes.isEmpty) {
      return [];
    }
    final segment = selectedEpisodeSegment.clamp(0, episodeSegmentCount - 1);
    final start = segment * episodeSegmentSize;
    final end = (start + episodeSegmentSize).clamp(0, episodes.length);
    return List<int>.generate(end - start, (offset) => start + offset);
  }

  String episodeSegmentLabel(int segment) {
    final start = segment * episodeSegmentSize + 1;
    final end = ((segment + 1) * episodeSegmentSize).clamp(0, episodes.length);
    return '$start-$end';
  }

  void selectEpisodeSegment(int segment) {
    if (episodeSegmentCount == 0) {
      selectedEpisodeSegment = 0;
      update();
      return;
    }
    selectedEpisodeSegment = segment.clamp(0, episodeSegmentCount - 1);
    update();
  }

  void syncEpisodeSegmentWithIndex(int index) {
    if (episodeSegmentCount == 0) {
      selectedEpisodeSegment = 0;
      return;
    }
    final safeIndex = _clampEpisodeIndex(index, episodes.length);
    selectedEpisodeSegment = (safeIndex ~/ episodeSegmentSize).clamp(
      0,
      episodeSegmentCount - 1,
    );
  }

  void fetchIsFavorite() {
    app.favoriteService.isFavorited(movieEntity).then((value) {
      isFavorited.value = value;
    });
  }

  void onTapFavorite() async {
    if (isFavorited.isTrue) {
      await app.favoriteService.deleteFavorite(movieEntity);
    } else {
      await app.favoriteService.saveFavorite(movieEntity);
    }
    fetchIsFavorite();
  }

  void onTapDownload() {
    showDetailOverlay(_buildDownloadSheet());
  }

  String buildDownloadTaskId(int episodeIndex) {
    return '${movieEntity.sourceName}_${movieEntity.vodId}_$episodeIndex';
  }

  DownloadTask? downloadTaskForEpisode(int episodeIndex) {
    if (!Get.isRegistered<DownloadManager>()) {
      return null;
    }
    final taskId = buildDownloadTaskId(episodeIndex);
    final tasks = Get.find<DownloadManager>().downloadTasks;
    return tasks.firstWhereOrNull((task) => task.id == taskId);
  }

  DownloadStatus? downloadStatusForEpisode(int episodeIndex) {
    return downloadTaskForEpisode(episodeIndex)?.status;
  }

  bool isEpisodeDownloadActive(int episodeIndex) {
    final status = downloadStatusForEpisode(episodeIndex);
    return status == DownloadStatus.completed ||
        status == DownloadStatus.downloading ||
        status == DownloadStatus.paused ||
        status == DownloadStatus.waiting;
  }

  String compactDownloadStatusLabel(DownloadStatus status) {
    switch (status) {
      case DownloadStatus.notStarted:
        return '';
      case DownloadStatus.downloading:
        return '下载';
      case DownloadStatus.paused:
        return '暂停';
      case DownloadStatus.completed:
        return '已下';
      case DownloadStatus.failed:
        return '失败';
      case DownloadStatus.waiting:
        return '等待';
    }
  }

  void showDetailOverlay(Widget child) {
    detailOverlay.value = child;
  }

  void closeDetailOverlay() {
    detailOverlay.value = null;
  }

  Widget _buildDownloadSheet() {
    final episodes = movieEntity.getEpisodeList();
    return Container(
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          Container(
            width: 60.pt,
            height: 6,
            margin: const EdgeInsets.only(top: 15),
            decoration: BoxDecoration(
              color: AppColors.textSecondary,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15),
            child: Row(
              children: [
                Text('选集下载', style: AppTextStyle.xiHeadlineSmall),
                const Spacer(),
                IconButton(
                  tooltip: '关闭',
                  onPressed: closeDetailOverlay,
                  icon: Icon(
                    Icons.close_rounded,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: GetBuilder<DownloadManager>(
              builder: (downloadManager) {
                final tasks = downloadManager.downloadTasks;

                return GridView.builder(
                  padding: const EdgeInsets.all(15),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 100,
                    childAspectRatio: 2,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: episodes.length,
                  itemBuilder: (ctx, index) {
                    final name = episodes[index].name;
                    DownloadStatus? downloadStatus;
                    var isSelected = false;

                    try {
                      final taskId = buildDownloadTaskId(index);
                      final existingTask = tasks.firstWhereOrNull(
                        (task) => task.id == taskId,
                      );

                      if (existingTask != null) {
                        downloadStatus = existingTask.status;
                        isSelected =
                            existingTask.status == DownloadStatus.completed ||
                            existingTask.status == DownloadStatus.downloading ||
                            existingTask.status == DownloadStatus.paused ||
                            existingTask.status == DownloadStatus.waiting;
                      }
                    } catch (_) {
                      downloadStatus = null;
                      isSelected = false;
                    }

                    return Container(
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.primary.withValues(alpha: 0.1)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.textTertiary,
                          width: 1,
                        ),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () async {
                            try {
                              final currentManager =
                                  Get.find<DownloadManager>();
                              final currentTasks = currentManager.downloadTasks;
                              final taskId = buildDownloadTaskId(index);
                              final existingTask = currentTasks
                                  .firstWhereOrNull(
                                    (task) => task.id == taskId,
                                  );

                              if (existingTask != null) {
                                if (existingTask.status ==
                                    DownloadStatus.completed) {
                                  ToastUtil.show('已下载完成');
                                  return;
                                }
                                if (existingTask.status ==
                                    DownloadStatus.downloading) {
                                  ToastUtil.show('正在下载中');
                                  return;
                                }
                                if (existingTask.status ==
                                    DownloadStatus.paused) {
                                  ToastUtil.show('恢复下载');
                                  await currentManager.resumeDownload(taskId);
                                  return;
                                }
                                if (existingTask.status ==
                                    DownloadStatus.failed) {
                                  ToastUtil.show('重新开始下载');
                                  await currentManager.startDownload(taskId);
                                  return;
                                }

                                ToastUtil.show('开始下载');
                                await currentManager.startDownload(taskId);
                                return;
                              }

                              final task = await currentManager
                                  .createDownloadTask(movieEntity, index);
                              if (task == null) {
                                ToastUtil.show('创建下载任务失败');
                                return;
                              }

                              ToastUtil.show('开始下载');
                              await currentManager.startDownload(task.id);
                            } catch (e) {
                              ToastUtil.show('下载操作失败: $e');
                            }
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (downloadStatus != null) ...[
                                  Icon(
                                    _getDownloadStatusIcon(downloadStatus),
                                    size: 16,
                                    color: _getDownloadStatusColor(
                                      downloadStatus,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                Expanded(
                                  child: Text(
                                    name,
                                    style: AppTextStyle.bodySmall.copyWith(
                                      color: isSelected
                                          ? AppColors.primary
                                          : AppColors.textPrimary,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                    ),
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  IconData _getDownloadStatusIcon(DownloadStatus status) {
    switch (status) {
      case DownloadStatus.notStarted:
        return Icons.play_circle_outline;
      case DownloadStatus.downloading:
        return Icons.downloading;
      case DownloadStatus.paused:
        return Icons.pause_circle_outline;
      case DownloadStatus.completed:
        return Icons.check_circle;
      case DownloadStatus.failed:
        return Icons.error_outline;
      case DownloadStatus.waiting:
        return Icons.schedule;
    }
  }

  Color _getDownloadStatusColor(DownloadStatus status) {
    switch (status) {
      case DownloadStatus.notStarted:
        return AppColors.textSecondary;
      case DownloadStatus.downloading:
        return Colors.blue;
      case DownloadStatus.paused:
        return Colors.orange;
      case DownloadStatus.completed:
        return Colors.green;
      case DownloadStatus.failed:
        return Colors.red;
      case DownloadStatus.waiting:
        return Colors.amber;
    }
  }

  /// 播放器回调监听
  void videoStateListener(DateTime currentTime, int playbackGeneration) async {
    if (playbackGeneration != playerController.playbackGeneration) {
      return;
    }
    final playerValue = playerController.playerValue;
    if (playerValue == null ||
        !playerValue.isInitialized ||
        !playerController.canPublishPlaybackProgress) {
      return;
    }

    final currentEpisodeIndex = playerController.curEpisodeIndex.value;
    if (_lastPlaybackEpisodeIndex != currentEpisodeIndex ||
        _lastPlaybackGeneration != playbackGeneration) {
      _lastPlaybackEpisodeIndex = currentEpisodeIndex;
      _lastPlaybackGeneration = playbackGeneration;
      _hasHandledPlaybackCompleted = false;
    }

    final isCompleted = _isPlaybackCompleted(
      position: playerValue.position,
      duration: playerValue.duration,
    );

    final shouldSaveHistory =
        app.isOpenHistory.value &&
        (_lastCallbackTime == null ||
            currentTime.difference(_lastCallbackTime!).inSeconds >= 5 ||
            isCompleted);

    if (shouldSaveHistory) {
      final curSecond = DateTime.now().millisecondsSinceEpoch;
      movieEntity.historyTime = curSecond;
      movieEntity.historyPlayIndex = currentEpisodeIndex;
      movieEntity.historyPosition = playerController.historyPosition.inSeconds;
      movieEntity.historyDuration = playerController.historyDuration.inSeconds;
      unawaited(playerController.savePlaybackHistory(movieEntity));
      _lastCallbackTime = currentTime;
      unawaited(playerController.prepareResumeCard());
    }

    if (!isCompleted || _hasHandledPlaybackCompleted) return;
    _hasHandledPlaybackCompleted = true;

    final sleepConsumed = await playerController.consumeSleepEpisodeCompletion(
      playbackGeneration: playbackGeneration,
    );
    if (playbackGeneration != playerController.playbackGeneration) {
      return;
    }
    if (sleepConsumed) {
      update();
      return;
    }

    if (app.isAutoPlayNext.value) {
      if (app.isOpenHistory.value) {
        movieEntity.historyPosition = 0;
        unawaited(playerController.savePlaybackHistory(movieEntity));
      }
      await playerController.playNext();
      update();
    }
  }

  bool _isPlaybackCompleted({
    required Duration position,
    required Duration duration,
  }) {
    if (duration == Duration.zero) {
      return false;
    }

    const completionTolerance = Duration(milliseconds: 800);
    return position >= duration - completionTolerance;
  }

  // 播放(index 表示剧集)
  void playWithIndex(int index, {Duration position = Duration.zero}) {
    syncEpisodeSegmentWithIndex(index);
    _lastCallbackTime = null;
    _hasHandledPlaybackCompleted = false;
    _lastPlaybackEpisodeIndex = index;
    playerController.playChange(index: index, position: position);
    _lastPlaybackGeneration = playerController.playbackGeneration;
    update();
  }

  /// 显示分享对话框
  void onTapShare() {
    showDetailOverlay(_buildShareBottomSheet());
  }

  /// 构建分享底部弹窗
  Widget _buildShareBottomSheet() {
    final shareContent = _generateShareContent();

    return Container(
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 拖拽指示器
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              decoration: BoxDecoration(
                color: AppColors.textSecondary.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // 标题
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppColors.primary.withValues(alpha: 0.2),
                          AppColors.primary.withValues(alpha: 0.1),
                        ],
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.share_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '分享影视',
                          style: AppTextStyle.xiHeadlineSmall.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          movieEntity.vodName ?? '未知影视',
                          style: AppTextStyle.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: '关闭',
                    onPressed: closeDetailOverlay,
                    icon: Icon(
                      Icons.close_rounded,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),

            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: Column(
                  children: [
                    // 系统分享
                    _buildShareOption(
                      icon: Icons.ios_share_rounded,
                      title: '系统分享',
                      subtitle: '使用系统分享功能',
                      gradient: LinearGradient(
                        colors: [Colors.blue.shade400, Colors.blue.shade600],
                      ),
                      onTap: () => _shareViaSystem(shareContent),
                    ),
                    const SizedBox(height: 12),

                    // 复制链接
                    _buildShareOption(
                      icon: Icons.content_copy_rounded,
                      title: '复制信息',
                      subtitle: '复制影视信息和播放链接',
                      gradient: LinearGradient(
                        colors: [
                          Colors.purple.shade400,
                          Colors.purple.shade600,
                        ],
                      ),
                      onTap: () => _copyToClipboard(shareContent),
                    ),
                    const SizedBox(height: 12),

                    // 仅复制链接
                    _buildShareOption(
                      icon: Icons.link_rounded,
                      title: '仅复制链接',
                      subtitle: '只复制当前播放链接',
                      gradient: LinearGradient(
                        colors: [
                          Colors.orange.shade400,
                          Colors.orange.shade600,
                        ],
                      ),
                      onTap: () => _copyToClipboard(
                        playerController.curPlayUrlForShotScreen,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建分享选项
  Widget _buildShareOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required Gradient gradient,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.textSecondary.withValues(alpha: 0.1),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: gradient,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: gradient.colors.first.withValues(alpha: 0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(icon, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyle.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTextStyle.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                color: AppColors.textTertiary,
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 生成分享内容
  String _generateShareContent() {
    final buffer = StringBuffer();

    // 影视名称
    buffer.writeln('📺 ${movieEntity.vodName ?? "未知影视"}');

    // 当前播放集数
    if (episodes.isNotEmpty && playerController.curEpisodeIndex.value >= 0) {
      final episodeName = episodes[playerController.curEpisodeIndex.value].name;
      buffer.writeln('📖 当前播放: $episodeName');
    }

    // 影视信息
    if (movieEntity.vodArea != null && movieEntity.vodArea!.isNotEmpty) {
      buffer.write('🌍 地区: ${movieEntity.vodArea}  ');
    }
    if (movieEntity.vodYear != null && movieEntity.vodYear!.isNotEmpty) {
      buffer.write('📅 年份: ${movieEntity.vodYear}');
    }
    if ((movieEntity.vodArea?.isNotEmpty ?? false) ||
        (movieEntity.vodYear?.isNotEmpty ?? false)) {
      buffer.writeln();
    }

    // 播放链接
    final playUrl = playerController.curPlayUrlForShotScreen;
    if (playUrl.isNotEmpty) {
      buffer.writeln('\n🔗 播放链接:');
      buffer.writeln(playUrl);
    }

    return buffer.toString();
  }

  /// 通过系统分享
  Future<void> _shareViaSystem(String content) async {
    try {
      closeDetailOverlay();

      // 在大屏设备上，需要提供分享位置
      if (app.isLargeScreenDevice) {
        // 获取屏幕中心位置
        final box = Get.context?.findRenderObject() as RenderBox?;
        final sharePositionOrigin =
            box?.localToGlobal(Offset.zero) ?? Offset.zero;
        final sharePositionBounds = box?.size ?? Size.zero;

        await Share.share(
          content,
          sharePositionOrigin: Rect.fromLTWH(
            sharePositionOrigin.dx + sharePositionBounds.width / 2,
            sharePositionOrigin.dy + sharePositionBounds.height / 2,
            0,
            0,
          ),
        );
      } else {
        await Share.share(content);
      }
    } catch (e) {
      logger.e('系统分享失败: $e');
      ToastUtil.show('分享失败');
    }
  }

  /// 复制到剪贴板
  Future<void> _copyToClipboard(String content) async {
    try {
      await Clipboard.setData(ClipboardData(text: content));
      closeDetailOverlay();
      ToastUtil.show('已复制到剪贴板');
    } catch (e) {
      logger.e('复制失败: $e');
      ToastUtil.show('复制失败');
    }
  }

  /// 显示多源选择
  void showSourceSelector() {
    Get.bottomSheet(
      Container(
        height: Get.height * 0.6,
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            Container(
              width: 60.pt,
              height: 6,
              margin: const EdgeInsets.only(top: 15),
              decoration: BoxDecoration(
                color: AppColors.textSecondary,
                borderRadius: BorderRadius.circular(3),
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
              child: Row(
                children: [
                  Text('切换播放源', style: AppTextStyle.xiHeadlineSmall),
                  const Spacer(),
                  Obx(() {
                    if (multiSourceController.isSearching.value) {
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                AppColors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '搜索中...',
                            style: AppTextStyle.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      );
                    }
                    return const SizedBox.shrink();
                  }),
                ],
              ),
            ),

            Expanded(
              child: Obx(() {
                if (multiSourceController.isSearching.value &&
                    multiSourceController.alternativeSources.isEmpty) {
                  return _buildSearchingView();
                }

                if (multiSourceController.searchError.isNotEmpty) {
                  return _buildErrorView();
                }

                if (multiSourceController.alternativeSources.isEmpty) {
                  return _buildEmptyView();
                }

                return _buildSourceList();
              }),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建搜索中视图
  Widget _buildSearchingView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
          ),
          const SizedBox(height: 16),
          Text(
            '正在搜索其他播放源...',
            style: AppTextStyle.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Obx(() {
            final progress = multiSourceController.searchProgress;
            return Text(
              '${(progress * 100).toInt()}%',
              style: AppTextStyle.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            );
          }),
        ],
      ),
    );
  }

  /// 构建错误视图
  Widget _buildErrorView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 48, color: AppColors.textSecondary),
          const SizedBox(height: 16),
          Text(
            multiSourceController.searchError.value,
            style: AppTextStyle.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () {
              multiSourceController.clearResults();
              multiSourceController.searchAlternativeSources();
            },
            child: Text('重试'),
          ),
        ],
      ),
    );
  }

  /// 构建空视图
  Widget _buildEmptyView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off, size: 48, color: AppColors.textSecondary),
          const SizedBox(height: 16),
          Text(
            '未找到其他播放源',
            style: AppTextStyle.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '当前影视可能只在当前源中可用',
            style: AppTextStyle.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  /// 构建源列表
  Widget _buildSourceList() {
    return ListView.builder(
      padding: const EdgeInsets.all(15),
      itemCount: multiSourceController.alternativeSources.length,
      itemBuilder: (context, index) {
        final source = multiSourceController.alternativeSources[index];
        final isCurrentSource = source.sourceName == movieEntity.sourceName;
        final matchType = _getMatchType(source);

        return Card(
          color: AppColors.cardBackground,
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            leading: CircleAvatar(
              backgroundColor: _getMatchColor(matchType, isCurrentSource),
              child: Text(
                source.sourceName.isNotEmpty
                    ? source.sourceName[0].toUpperCase()
                    : '?',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    source.sourceName,
                    style: AppTextStyle.bodyMedium.copyWith(
                      color: isCurrentSource
                          ? AppColors.primary
                          : AppColors.textPrimary,
                      fontWeight: isCurrentSource
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ),
                _buildMatchBadge(matchType),
              ],
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  source.vodName ?? '未知影视',
                  style: AppTextStyle.bodySmall.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                if (source.vodRemarks != null && source.vodRemarks!.isNotEmpty)
                  Text(
                    source.vodRemarks!,
                    style: AppTextStyle.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                Row(
                  children: [
                    Text(
                      '剧集: ${source.getEpisodeList().length}',
                      style: AppTextStyle.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (source.vodDoubanId != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        '豆瓣ID: ${source.vodDoubanId}',
                        style: AppTextStyle.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            trailing: isCurrentSource
                ? Icon(Icons.check_circle, color: AppColors.primary)
                : Icon(Icons.play_arrow, color: AppColors.textSecondary),
            onTap: isCurrentSource
                ? null
                : () {
                    multiSourceController.switchToSource(source);
                    Get.back();
                  },
          ),
        );
      },
    );
  }

  /// 获取匹配类型
  String _getMatchType(MovieDetailEntity source) {
    // 检查是否是当前源
    final isCurrentSource = source.sourceName == movieEntity.sourceName;
    if (isCurrentSource) {
      return 'current';
    }

    final sourceName = source.vodName?.toLowerCase() ?? '';
    final currentName = movieEntity.vodName?.toLowerCase() ?? '';
    final matchesDoubanId = source.vodDoubanId == movieEntity.vodDoubanId;

    // 检查名称相似度
    final isNameMatch = _isNameSimilar(sourceName, currentName);

    if (isNameMatch && matchesDoubanId) {
      return 'perfect';
    } else if (matchesDoubanId) {
      return 'douban';
    } else if (isNameMatch) {
      return 'name';
    } else {
      return 'search'; // 改为search，表示这是搜索结果
    }
  }

  /// 获取匹配颜色
  Color _getMatchColor(String matchType, bool isCurrent) {
    switch (matchType) {
      case 'current':
        return AppColors.primary;
      case 'perfect':
        return Colors.green;
      case 'douban':
        return Colors.blue;
      case 'name':
        return Colors.orange;
      case 'search':
        return Colors.purple;
      default:
        return AppColors.background;
    }
  }

  /// 构建匹配标识
  Widget _buildMatchBadge(String matchType) {
    String text;
    Color color;

    switch (matchType) {
      case 'current':
        text = '当前源';
        color = AppColors.primary;
        break;
      case 'perfect':
        text = '完美匹配';
        color = Colors.green;
        break;
      case 'douban':
        text = '豆瓣匹配';
        color = Colors.blue;
        break;
      case 'name':
        text = '名称匹配';
        color = Colors.orange;
        break;
      case 'search':
        text = '搜索结果';
        color = Colors.purple;
        break;
      default:
        text = '未知';
        color = Colors.grey;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        text,
        style: AppTextStyle.bodySmall.copyWith(color: color, fontSize: 10),
      ),
    );
  }

  /// 检查影视名称是否相似（复用多源控制器的逻辑）
  bool _isNameSimilar(String name1, String name2) {
    if (name1.isEmpty || name2.isEmpty) return false;

    // 完全匹配
    if (name1 == name2) return true;

    // 包含关系
    if (name1.contains(name2) || name2.contains(name1)) return true;

    // 移除常见的后缀和前缀进行比较
    final cleanName1 = _cleanMovieName(name1);
    final cleanName2 = _cleanMovieName(name2);

    if (cleanName1 == cleanName2) return true;
    if (cleanName1.contains(cleanName2) || cleanName2.contains(cleanName1)) {
      return true;
    }

    return false; // 简化版本，只做基本匹配
  }

  /// 清理影视名称
  String _cleanMovieName(String name) {
    return name
        .replaceAll(RegExp(r'\s*\(.*?\)'), '') // 移除括号内容
        .replaceAll(RegExp(r'\s*\[.*?\]'), '') // 移除方括号内容
        .replaceAll(RegExp(r'\s*第.*?季'), '') // 移除季数
        .replaceAll(RegExp(r'\s*第.*?部'), '') // 移除部数
        .replaceAll(RegExp(r'\s*[0-9]+'), '') // 移除数字
        .replaceAll(RegExp(r'\s*[：:].*'), '') // 移除冒号后的内容
        .trim();
  }

  void showEpisodes() {
    // 默认从 第01集 开始排序
    bool aesc = true;

    showDetailOverlay(
      StatefulBuilder(
        builder: (ctx, state) {
          return Container(
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Column(
              children: [
                Container(
                  width: 60.pt,
                  height: 6,
                  margin: const EdgeInsets.only(top: 15),
                  decoration: BoxDecoration(
                    color: AppColors.textSecondary,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  child: Row(
                    children: [
                      Text('选集播放', style: AppTextStyle.xiHeadlineSmall),
                      const Spacer(),
                      IconButton(
                        tooltip: aesc ? '切换为正序' : '切换为倒序',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () {
                          aesc = !aesc;
                          state(() {});
                        },
                        icon: Icon(Icons.sort_rounded),
                      ),
                      const SizedBox(width: 12),
                      IconButton(
                        tooltip: '关闭',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: closeDetailOverlay,
                        icon: Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: GridView.builder(
                    controller: scroll,
                    padding: const EdgeInsets.all(15),
                    gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 100,
                      childAspectRatio: 2,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                    ),
                    itemBuilder: (ctx, i) {
                      var index = i;
                      if (!aesc) {
                        index = episodes.length - 1 - i;
                      }
                      String name = episodes[index].name;
                      bool isSelected =
                          playerController.curEpisodeIndex.value == index;

                      return OutlinedButton(
                        onPressed: () {
                          playWithIndex(index);
                          closeDetailOverlay();
                        },
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          textStyle: isSelected
                              ? AppTextStyle.bodySmall.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.bold,
                                )
                              : AppTextStyle.bodySmall,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          side: BorderSide(
                            width: 1,
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.white,
                          ),
                        ),
                        child: Text(
                          name,
                          style: isSelected
                              ? AppTextStyle.bodySmall.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.bold,
                                )
                              : AppTextStyle.bodySmall,
                        ),
                      );
                    },
                    itemCount: episodes.length,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// 播放器销毁
  void onPlayerDispose() {
    _saveCurrentHistory();
    playerController.onExitFullScreen();
    if (Get.isRegistered<PlayerController>() &&
        identical(Get.find<PlayerController>(), playerController)) {
      Get.delete<PlayerController>(force: true);
    } else {
      playerController.dispose();
    }
  }

  void _saveCurrentHistory() {
    if (!app.isOpenHistory.value) return;
    if (movieEntity.vodId == null) return;
    if (playerController.playerValue == null) return;

    movieEntity.historyTime = DateTime.now().millisecondsSinceEpoch;
    movieEntity.historyPlayIndex = playerController.curEpisodeIndex.value;
    movieEntity.historyPosition = playerController.historyPosition.inSeconds;
    if (playerController.historyDuration > Duration.zero) {
      movieEntity.historyDuration = playerController.historyDuration.inSeconds;
    }
    unawaited(playerController.savePlaybackHistory(movieEntity));
  }

  @override
  void onClose() {
    disposeDoubanLoading();
    onPlayerDispose();
    super.onClose();
  }

  @override
  Future<void> onEndScroll() async {}

  @override
  Future<void> onTopScroll() async {}
}
