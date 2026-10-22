import 'dart:async';
import 'package:zhenhe/app/common/video_player/playback_sleep_timer.dart';
import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/services/short_drama_repository.dart';
import 'package:zhenhe/app/services/media_playback_coordinator.dart';
import 'package:zhenhe/app/services/screen_awake_service.dart';
import 'package:zhenhe/app/utils/video_request_headers.dart';
import 'package:zhenhe/app_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:video_player/video_player.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// 短剧播放器状态
enum ShortDramaPlayerState { idle, loading, playing, paused, error }

/// 短剧播放器控制器
/// 采用任务 ID 机制确保异步初始化过程中的隔离，防止资源泄漏和声音重叠
class ShortDramaPlayerController extends GetxController
    with WidgetsBindingObserver {
  ShortDramaPlayerController({
    MediaPlaybackCoordinator? mediaPlaybackCoordinator,
    ShortDramaRepository? repository,
    ScreenAwakeService? screenAwakeService,
  }) : _mediaPlaybackCoordinatorOverride = mediaPlaybackCoordinator,
       _repositoryOverride = repository,
       _screenAwakeServiceOverride = screenAwakeService {
    sleepTimer = PlaybackSleepTimer(onExpired: _handleSleepTimerExpired);
    _mediaDelegate = _ShortDramaVideoMediaDelegate(this);
  }

  final MediaPlaybackCoordinator? _mediaPlaybackCoordinatorOverride;
  final ShortDramaRepository? _repositoryOverride;
  final ScreenAwakeService? _screenAwakeServiceOverride;
  late final PlaybackSleepTimer sleepTimer;
  late final _ShortDramaVideoMediaDelegate _mediaDelegate;
  late final String _mediaOwnerId = 'short-drama-${identityHashCode(this)}';
  late final String _screenAwakeOwnerId =
      'short-drama-screen-${identityHashCode(this)}';
  bool _isAppForeground = true;
  bool _resumeAfterBackground = false;
  CancelToken? _resolveCancelToken;

  void _cancelPlaybackResolution(String reason) {
    final token = _resolveCancelToken;
    // 退出前清理和 onClose 会先后执行，同一请求只取消一次。
    // 保留已取消的 token，让尚未退出的初始化任务仍能感知取消。
    if (token != null && !token.isCancelled) {
      token.cancel(reason);
    }
  }

  ShortDramaRepository get _repository =>
      _repositoryOverride ?? Get.find<ShortDramaRepository>();

  MediaPlaybackCoordinator? get _mediaPlaybackCoordinator {
    if (_mediaPlaybackCoordinatorOverride != null) {
      return _mediaPlaybackCoordinatorOverride;
    }
    if (Get.isRegistered<MediaPlaybackCoordinator>()) {
      return Get.find<MediaPlaybackCoordinator>();
    }
    return null;
  }

  ScreenAwakeService? get _screenAwakeService {
    if (_screenAwakeServiceOverride != null) {
      return _screenAwakeServiceOverride;
    }
    if (Get.isRegistered<ScreenAwakeService>()) {
      return Get.find<ScreenAwakeService>();
    }
    return null;
  }

  // 播放器控制器
  VideoPlayerController? _videoController;
  VideoPlayerController? get videoController => _videoController;

  // 播放状态
  final Rx<ShortDramaPlayerState> playerState = ShortDramaPlayerState.idle.obs;

  // 当前播放的短剧
  Rx<MovieDetailEntity?> currentDrama = Rx<MovieDetailEntity?>(null);

  // 当前播放的剧集索引
  final RxInt currentEpisodeIndex = 0.obs;

  // 播放进度
  final Rx<Duration> position = Duration.zero.obs;
  final Rx<Duration> duration = Duration.zero.obs;

  // 缓冲进度
  final RxDouble buffered = 0.0.obs;
  final RxBool isBuffering = false.obs;

  // 是否正在拖拽进度条
  final RxBool isDragging = false.obs;

  // 拖拽时的临时位置
  final Rx<Duration> dragPosition = Duration.zero.obs;

  // 是否2倍速播放（长按时）
  final RxBool isSpeedUp = false.obs;

  final RxDouble playbackSpeed = 1.0.obs;

  // 正常播放速度
  // 长按时的播放速度
  static const double _speedUpRate = 2.0;
  static const Duration _historySaveInterval = Duration(seconds: 5);

  // 进度更新定时器
  Timer? _progressTimer;

  // 错误信息
  final RxString errorMessage = ''.obs;

  // 当前初始化任务 ID，用于防止异步操作重入
  int _initTaskId = 0;

  // 初始化互斥锁：确保同一时间只有一个初始化任务在执行
  Completer<void>? _initLock;
  final Set<Completer<void>> _initializationLocks = {};

  // 标记控制器是否已关闭
  bool _isClosed = false;

  // 播放完成后回调
  VoidCallback? onVideoFinished;

  // 防止完成回调被播放器 listener 重复触发
  bool _hasNotifiedFinished = false;

  DateTime? _lastHistorySaveTime;

  // 页面可见性检查函数（由外部注入）
  bool Function()? isPageVisible;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    sleepTimer.addListener(_onSleepTimerChanged);
  }

  @override
  void onClose() {
    _isClosed = true;
    _initTaskId++; // 中断任何正在进行的初始化
    _cancelPlaybackResolution('短剧播放器销毁');
    WidgetsBinding.instance.removeObserver(this);
    sleepTimer.removeListener(_onSleepTimerChanged);
    sleepTimer.dispose();
    unawaited(
      _mediaPlaybackCoordinator?.deactivateVideo(_mediaOwnerId) ??
          Future<void>.value(),
    );
    unawaited(_setScreenAwake(false));
    _progressTimer?.cancel();
    _progressTimer = null;
    unawaited(_disposeCurrentPlayer(resetState: false));
    super.onClose();
  }

  /// 离开页面前等待初始化退出并释放播放器，避免先拆掉原生画面。
  Future<void> prepareToLeaveTab() async {
    if (_isClosed) return;
    final taskId = ++_initTaskId;
    _cancelPlaybackResolution('离开短剧页面');
    sleepTimer.updatePlaybackGeneration(taskId);
    await Future.wait(_initializationLocks.map((lock) => lock.future));
    await _disposeCurrentPlayer(resetState: false);
    await _mediaPlaybackCoordinator?.deactivateVideo(_mediaOwnerId);
    await _setScreenAwake(false);
  }

  Future<bool> startSleepDuration(Duration duration) async {
    if (!await _activateSleepMediaSession()) return false;
    try {
      sleepTimer.startDuration(duration, playbackGeneration: _initTaskId);
      return true;
    } on RangeError {
      await _mediaPlaybackCoordinator?.deactivateVideo(_mediaOwnerId);
      return false;
    }
  }

  Future<bool> startSleepAtEpisodeEnd() async {
    if (!await _activateSleepMediaSession()) return false;
    sleepTimer.startEndOfEpisode(playbackGeneration: _initTaskId);
    return true;
  }

  Future<void> cancelSleepTimer() async {
    if (!sleepTimer.isActive) return;
    sleepTimer.cancel();
    await _mediaPlaybackCoordinator?.deactivateVideo(_mediaOwnerId);
    if (!_isAppForeground) {
      _resumeAfterBackground = false;
      await _forcePauseForSleep();
    }
  }

  Future<bool> _activateSleepMediaSession() async {
    if (!GetPlatform.isMobile) return true;
    final coordinator = _mediaPlaybackCoordinator;
    if (coordinator == null) return false;
    return coordinator.activateVideo(_mediaDelegate);
  }

  Future<void> _handleSleepTimerExpired(PlaybackSleepTrigger _) async {
    if (_isClosed) return;
    _resumeAfterBackground = false;
    await _forcePauseForSleep();
    await _setScreenAwake(false);
    await _mediaPlaybackCoordinator?.deactivateVideo(_mediaOwnerId);
  }

  Future<void> _forcePauseForSleep() async {
    final controller = _videoController;
    if (controller == null) return;
    _stopProgressTimer(saveHistory: true);
    try {
      await controller.pause();
      if (!_isClosed) {
        playerState.value = ShortDramaPlayerState.paused;
      }
    } catch (error) {
      logger.w('短剧自动睡眠暂停失败: $error');
    }
  }

  void _onSleepTimerChanged() {
    if (_isClosed) return;
    _mediaPlaybackCoordinator?.syncVideo(_mediaOwnerId);
    update(['sleepTimer']);
  }

  Future<void> _syncScreenAwake() async {
    if (_isClosed ||
        !_isAppForeground ||
        _videoController?.value.isPlaying != true) {
      await _setScreenAwake(false);
      return;
    }
    await _setScreenAwake(true);
  }

  Future<void> _setScreenAwake(bool enabled) async {
    final service = _screenAwakeService;
    if (service != null) {
      await service.setOwner(_screenAwakeOwnerId, enabled: enabled);
      return;
    }
    try {
      await WakelockPlus.toggle(enable: enabled);
    } catch (error) {
      logger.w('更新短剧屏幕常亮状态失败: $error');
    }
  }

  Future<void> _reconcileScreenAwake() async {
    final service = _screenAwakeService;
    if (service != null) {
      await service.reconcile();
      return;
    }
    await _syncScreenAwake();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_isClosed) return;
    if (state != AppLifecycleState.resumed) {
      _isAppForeground = false;
      _stopProgressTimer(saveHistory: true);
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _resumeAfterBackground = _videoController?.value.isPlaying == true;
      unawaited(_setScreenAwake(false));
      if (!(sleepTimer.isActive && GetPlatform.isMobile)) {
        unawaited(_forcePauseForSleep());
      }
      return;
    }
    if (state != AppLifecycleState.resumed) return;

    _isAppForeground = true;
    unawaited(() async {
      await sleepTimer.reconcile();
      if (_resumeAfterBackground && _videoController?.value.isPlaying != true) {
        await play();
      }
      _resumeAfterBackground = false;
      if (_videoController?.value.isPlaying == true) {
        _startProgressTimer();
      }
      await _syncScreenAwake();
    }());
  }

  /// 初始化播放器
  /// 使用互斥锁确保同一时间只有一个初始化任务在执行，避免快速滑动时的资源竞态
  Future<void> initialize({
    required MovieDetailEntity drama,
    int episodeIndex = 0,
    VideoPlayerController? preloadedController,
  }) async {
    if (_isClosed) return;

    final taskId = ++_initTaskId;
    _cancelPlaybackResolution('切换短剧或剧集');
    _resolveCancelToken = CancelToken();
    sleepTimer.updatePlaybackGeneration(taskId);

    // 等待前一个初始化任务完成（如果有）
    if (_initLock != null) {
      try {
        await _initLock!.future.timeout(
          const Duration(milliseconds: 500),
          onTimeout: () {},
        );
      } catch (_) {
        // 忽略超时错误，继续执行
      }
    }

    // 检查任务是否已过期
    if (taskId != _initTaskId || _isClosed) return;

    // 创建新的互斥锁
    final initializationLock = Completer<void>();
    _initLock = initializationLock;
    _initializationLocks.add(initializationLock);

    try {
      // 释放旧播放器，确保原生资源完全释放
      await _disposeCurrentPlayer();

      drama.isShortDrama = true;
      currentDrama.value = drama;
      currentEpisodeIndex.value = episodeIndex;
      _lastHistorySaveTime = null;
      _hasNotifiedFinished = false;
      playerState.value = ShortDramaPlayerState.loading;
      errorMessage.value = '';

      // 如果有预加载的播放器（虽然目前已被移除逻辑，但保留参数支持以防万一）
      if (preloadedController != null &&
          preloadedController.value.isInitialized) {
        await _usePreloadedPlayer(preloadedController, taskId);
        return;
      }

      await _initializePlayer(drama, episodeIndex, taskId);
    } finally {
      // 释放互斥锁
      if (!initializationLock.isCompleted) initializationLock.complete();
      _initializationLocks.remove(initializationLock);
      if (identical(_initLock, initializationLock)) _initLock = null;
    }
  }

  /// 使用预加载的播放器
  Future<void> _usePreloadedPlayer(
    VideoPlayerController controller,
    int taskId,
  ) async {
    try {
      if (taskId != _initTaskId) {
        await _disposeControllerSafely(controller);
        return;
      }

      _videoController = controller;
      _setupPlayerListener();

      duration.value = controller.value.duration;
      position.value = controller.value.position;

      // 只有页面可见时才自动播放
      if (isPageVisible?.call() ?? true) {
        await controller.play();
      }

      if (taskId != _initTaskId) return;

      final isPlaying = controller.value.isPlaying;
      playerState.value = isPlaying
          ? ShortDramaPlayerState.playing
          : ShortDramaPlayerState.paused;
      await _syncScreenAwake();
      _mediaPlaybackCoordinator?.syncVideo(_mediaOwnerId);
      if (isPlaying) {
        _startProgressTimer();
      }
    } catch (e) {
      if (taskId == _initTaskId) {
        logger.e('使用预加载播放器失败: $e');
        errorMessage.value = '播放失败';
        playerState.value = ShortDramaPlayerState.error;
      } else {
        await _disposeControllerSafely(controller);
      }
    }
  }

  /// 内部初始化逻辑
  Future<void> _initializePlayer(
    MovieDetailEntity drama,
    int episodeIndex,
    int taskId,
  ) async {
    try {
      // 1. 获取播放地址（耗时操作）
      final playUrl = await _repository.resolveEpisode(
        drama,
        episodeIndex,
        cancelToken: _resolveCancelToken,
      );

      if (taskId != _initTaskId) return;

      if (playUrl.isEmpty || playUrl.contains('.html')) {
        errorMessage.value = '无法解析播放地址';
        playerState.value = ShortDramaPlayerState.error;
        return;
      }

      // 2. 创建播放器实例
      final controller = VideoPlayerController.networkUrl(
        Uri.parse(playUrl),
        httpHeaders: VideoRequestHeaders.forUrl(playUrl),
        videoPlayerOptions: VideoPlayerOptions(
          allowBackgroundPlayback: true,
          preventsDisplaySleepDuringVideoPlayback: false,
        ),
      );

      // 检查任务 ID，如果已过期则立即释放
      if (taskId != _initTaskId) {
        await _disposeControllerSafely(controller);
        return;
      }

      // 绑定到当前控制器
      _videoController = controller;
      _setupPlayerListener();

      // 3. 初始化播放器（耗时操作）
      await controller.initialize();

      if (taskId != _initTaskId) {
        // 如果在初始化期间任务已失效，dispose 工作会由于它是 _videoController 而在下一次 _disposePlayer 中处理
        // 或者我们手动处理以求稳健
        if (_videoController == controller) {
          await _disposeCurrentPlayer();
        } else {
          await _disposeControllerSafely(controller);
        }
        return;
      }

      duration.value = controller.value.duration;
      await controller.setPlaybackSpeed(playbackSpeed.value);

      // 4. 开始播放（只有页面可见时）
      if (isPageVisible?.call() ?? true) {
        await controller.play();
      }

      if (taskId != _initTaskId) return;

      final isPlaying = controller.value.isPlaying;
      playerState.value = isPlaying
          ? ShortDramaPlayerState.playing
          : ShortDramaPlayerState.paused;
      await _syncScreenAwake();
      _mediaPlaybackCoordinator?.syncVideo(_mediaOwnerId);
      if (isPlaying) {
        _startProgressTimer();
      }
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) return;
      if (taskId == _initTaskId) {
        logger.e('初始化播放器失败: ${e.type}');
        errorMessage.value = '加载失败';
        playerState.value = ShortDramaPlayerState.error;
      }
    } catch (e) {
      if (taskId == _initTaskId) {
        logger.e('初始化播放器失败: $e');
        errorMessage.value = '加载失败';
        playerState.value = ShortDramaPlayerState.error;
      }
    }
  }

  /// 设置播放器监听器
  void _setupPlayerListener() {
    _videoController?.addListener(_onPlayerStateChanged);
  }

  /// 播放器状态变化回调
  void _onPlayerStateChanged() {
    if (_videoController == null) return;

    final value = _videoController!.value;
    isBuffering.value = value.isBuffering;

    // 更新播放状态
    if (value.hasError) {
      _stopProgressTimer(saveHistory: true);
      errorMessage.value = '播放出错';
      playerState.value = ShortDramaPlayerState.error;
    }

    // 检测播放完成
    if (value.isInitialized &&
        value.position >= value.duration &&
        value.duration > Duration.zero &&
        !value.isPlaying &&
        !_hasNotifiedFinished) {
      // 视频播放完成
      _hasNotifiedFinished = true;
      _stopProgressTimer(saveHistory: true);
      unawaited(_handleVideoFinished(_initTaskId));
    }

    // 更新缓冲进度
    if (value.buffered.isNotEmpty) {
      final bufferedEnd = value.buffered.last.end;
      final total = value.duration;
      if (total.inMilliseconds > 0) {
        buffered.value = bufferedEnd.inMilliseconds / total.inMilliseconds;
      }
    }
  }

  Future<void> _handleVideoFinished(int playbackGeneration) async {
    final sleepConsumed = await sleepTimer.consumeEpisodeCompletion(
      playbackGeneration: playbackGeneration,
    );
    if (sleepConsumed || playbackGeneration != _initTaskId || _isClosed) {
      return;
    }
    onVideoFinished?.call();
  }

  @visibleForTesting
  Future<void> handleVideoFinishedForTesting(int playbackGeneration) {
    return _handleVideoFinished(playbackGeneration);
  }

  /// 启动进度更新定时器
  void _startProgressTimer() {
    if (_isClosed ||
        !_isAppForeground ||
        _videoController?.value.isPlaying != true) {
      return;
    }
    _progressTimer?.cancel();
    _progressTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (_videoController?.value.isPlaying != true) {
        _stopProgressTimer(saveHistory: true);
        return;
      }
      _reconcileScreenAwakeIfNeeded();
      if (!isDragging.value) {
        position.value = _videoController!.value.position;
        _saveCurrentHistory();
      }
    });
  }

  static const Duration _screenAwakeReconcileInterval = Duration(minutes: 1);
  DateTime? _lastScreenAwakeReconcileAt;

  void _reconcileScreenAwakeIfNeeded() {
    final now = DateTime.now();
    final lastReconcileAt = _lastScreenAwakeReconcileAt;
    if (lastReconcileAt != null &&
        now.difference(lastReconcileAt) < _screenAwakeReconcileInterval) {
      return;
    }
    _lastScreenAwakeReconcileAt = now;
    unawaited(_reconcileScreenAwake());
  }

  /// 播放
  Future<void> play() async {
    if (_videoController == null) return;
    try {
      await _videoController!.play();
      playerState.value = ShortDramaPlayerState.playing;
      _startProgressTimer();
      await _syncScreenAwake();
      _mediaPlaybackCoordinator?.syncVideo(_mediaOwnerId);
    } catch (e) {
      logger.e('播放失败: $e');
    }
  }

  /// 暂停
  Future<void> pause() async {
    if (_videoController == null) return;
    _stopProgressTimer(saveHistory: true);
    try {
      await _videoController!.pause();
      playerState.value = ShortDramaPlayerState.paused;
      await _syncScreenAwake();
      _mediaPlaybackCoordinator?.syncVideo(_mediaOwnerId);
    } catch (e) {
      logger.e('暂停失败: $e');
    }
  }

  void _stopProgressTimer({bool saveHistory = false}) {
    _progressTimer?.cancel();
    _progressTimer = null;
    if (saveHistory) {
      _saveCurrentHistory(force: true);
    }
  }

  @visibleForTesting
  bool get hasActiveProgressTimer => _progressTimer?.isActive ?? false;

  /// 播放/暂停切换
  Future<void> togglePlayPause() async {
    HapticFeedback.lightImpact();
    if (playerState.value == ShortDramaPlayerState.playing) {
      await pause();
    } else if (playerState.value == ShortDramaPlayerState.paused) {
      await play();
    }
  }

  /// 跳转到指定位置
  Future<void> seekTo(Duration position) async {
    if (_videoController == null) return;
    try {
      await _videoController!.seekTo(position);
      this.position.value = position;
    } catch (e) {
      logger.e('跳转失败: $e');
    }
  }

  /// 开始拖拽进度条
  void onDragStart(double progress) {
    isDragging.value = true;
    dragPosition.value = Duration(
      milliseconds: (progress * duration.value.inMilliseconds).toInt(),
    );
  }

  /// 拖拽进度条中
  void onDragUpdate(double progress) {
    dragPosition.value = Duration(
      milliseconds: (progress * duration.value.inMilliseconds).toInt(),
    );
  }

  /// 结束拖拽进度条
  Future<void> onDragEnd(double progress) async {
    final targetPosition = Duration(
      milliseconds: (progress * duration.value.inMilliseconds).toInt(),
    );
    isDragging.value = false;
    await seekTo(targetPosition);
    _saveCurrentHistory(force: true);
  }

  /// 开始长按（2倍速）
  void onLongPressStart() {
    HapticFeedback.mediumImpact();
    isSpeedUp.value = true;
    _videoController?.setPlaybackSpeed(_speedUpRate);
  }

  /// 结束长按（恢复正常速度）
  void onLongPressEnd() {
    isSpeedUp.value = false;
    _videoController?.setPlaybackSpeed(playbackSpeed.value);
  }

  Future<void> setPlaybackSpeed(double speed) async {
    if (!<double>{0.5, 0.75, 1, 1.25, 1.5, 2}.contains(speed)) return;
    playbackSpeed.value = speed;
    if (!isSpeedUp.value) await _videoController?.setPlaybackSpeed(speed);
    _mediaPlaybackCoordinator?.syncVideo(_mediaOwnerId);
  }

  /// 切换剧集
  Future<void> changeEpisode(int episodeIndex) async {
    if (currentDrama.value == null || _isClosed) return;

    // 使用 initialize 方法确保互斥锁生效
    await initialize(drama: currentDrama.value!, episodeIndex: episodeIndex);
  }

  /// 播放下一集
  Future<void> playNext() async {
    if (currentDrama.value == null) return;
    final episodes = currentDrama.value!.getEpisodeList();
    if (currentEpisodeIndex.value < episodes.length - 1) {
      await changeEpisode(currentEpisodeIndex.value + 1);
    }
  }

  /// 播放上一集
  Future<void> playPrev() async {
    if (currentEpisodeIndex.value > 0) {
      await changeEpisode(currentEpisodeIndex.value - 1);
    }
  }

  /// 彻底销毁当前播放器资源。
  Future<void> _disposeCurrentPlayer({bool resetState = true}) async {
    _stopProgressTimer(saveHistory: true);

    if (_videoController != null) {
      final oldController = _videoController!;
      _videoController = null; // 立即切断引用
      await _disposeControllerSafely(oldController);
    }

    if (!resetState || _isClosed) return;
    position.value = Duration.zero;
    duration.value = Duration.zero;
    buffered.value = 0.0;
    isBuffering.value = false;
    dragPosition.value = Duration.zero;
    playerState.value = ShortDramaPlayerState.idle;
  }

  void _saveCurrentHistory({bool force = false}) {
    final drama = currentDrama.value;
    final controller = _videoController;
    if (!app.isOpenHistory.value || drama == null || controller == null) {
      return;
    }
    if (!controller.value.isInitialized || drama.vodId == null) {
      return;
    }

    final now = DateTime.now();
    if (!force &&
        _lastHistorySaveTime != null &&
        now.difference(_lastHistorySaveTime!) < _historySaveInterval) {
      return;
    }

    final value = controller.value;
    drama
      ..isShortDrama = true
      ..historyTime = now.millisecondsSinceEpoch
      ..historyPlayIndex = currentEpisodeIndex.value
      ..historyPosition = value.position.inSeconds
      ..historyDuration = value.duration.inSeconds;
    app.historyService.saveHistory(drama);
    _lastHistorySaveTime = now;
  }

  Future<void> _disposeControllerSafely(
    VideoPlayerController controller,
  ) async {
    try {
      controller.removeListener(_onPlayerStateChanged);
    } catch (_) {}

    try {
      await controller.pause();
    } catch (error) {
      logger.w('暂停短剧播放器失败，继续释放: $error');
    }
    try {
      await Future.delayed(const Duration(milliseconds: 100));
      await controller.dispose();
      await Future.delayed(const Duration(milliseconds: 50));
    } catch (e) {
      if (kDebugMode) {
        logger.w('销毁播放器时发生错误: $e');
      }
    }
  }

  /// 获取当前进度百分比
  double get progressPercent {
    if (duration.value.inMilliseconds == 0) return 0.0;
    if (isDragging.value) {
      return dragPosition.value.inMilliseconds / duration.value.inMilliseconds;
    }
    return position.value.inMilliseconds / duration.value.inMilliseconds;
  }

  /// 格式化时间
  String formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  /// 获取当前显示的位置（拖拽时显示拖拽位置）
  Duration get displayPosition =>
      isDragging.value ? dragPosition.value : position.value;
}

class _ShortDramaVideoMediaDelegate implements VideoMediaPlaybackDelegate {
  _ShortDramaVideoMediaDelegate(this.controller);

  final ShortDramaPlayerController controller;

  @override
  String get ownerId => controller._mediaOwnerId;

  @override
  VideoMediaMetadata get metadata {
    final drama = controller.currentDrama.value;
    final picture = drama?.vodPic;
    return VideoMediaMetadata(
      id: ownerId,
      title:
          '${drama?.vodName ?? '短剧'} 第${controller.currentEpisodeIndex.value + 1}集',
      album: drama?.vodName,
      artUri: picture == null || picture.isEmpty ? null : Uri.tryParse(picture),
    );
  }

  @override
  bool get isPlaying => controller._videoController?.value.isPlaying == true;

  @override
  Duration get position =>
      controller._videoController?.value.position ?? Duration.zero;

  @override
  Duration get duration =>
      controller._videoController?.value.duration ?? Duration.zero;

  @override
  Duration get bufferedPosition {
    final buffered = controller._videoController?.value.buffered;
    return buffered == null || buffered.isEmpty
        ? Duration.zero
        : buffered.last.end;
  }

  @override
  double get speed => controller._videoController?.value.playbackSpeed ?? 1;

  @override
  Future<void> play() => controller.play();

  @override
  Future<void> pause() => controller.pause();

  @override
  Future<void> seek(Duration position) => controller.seekTo(position);

  @override
  Future<void> onSystemStopRequested() async {
    controller.sleepTimer.cancel();
    controller._resumeAfterBackground = false;
    await controller._forcePauseForSleep();
    await controller._setScreenAwake(false);
  }
}
