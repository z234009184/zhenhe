import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:zhenhe/app/common/video_player/dlna_controller.dart';
import 'package:zhenhe/app/common/video_player/danmaku_request_url.dart'
    as danmaku_request;
import 'package:zhenhe/app/common/video_player/player_screenshot_service.dart';
import 'package:zhenhe/app/common/video_player/playback_sleep_timer.dart';
import 'package:zhenhe/app/common/video_player/playback_recovery.dart';
import 'package:zhenhe/app/common/video_player/player_widget.dart';
import 'package:zhenhe/app/modules/video_detail/controllers/video_detail_controller.dart';
import 'package:zhenhe/app/services/picture_in_picture_service.dart';
import 'package:zhenhe/app/services/hls_ad_filter/hls_playback_preparer.dart';
import 'package:zhenhe/app/services/media_playback_coordinator.dart';
import 'package:zhenhe/app/services/history_service.dart';
import 'package:zhenhe/app/services/playback/playback_resume_card_service.dart';
import 'package:zhenhe/app/services/playback/resume_card_bridge.dart';
import 'package:zhenhe/app/services/playback/video_resume_policy.dart';
import 'package:zhenhe/app/services/screen_awake_service.dart';
import 'package:zhenhe/app/services/casting/cast_models.dart';
import 'package:zhenhe/app/services/casting/airplay_switch_coordinator.dart';
import 'package:zhenhe/app/utils/downloader/m3u8_downloader.dart';
import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:zhenhe/app/utils/app_constants.dart';
import 'package:zhenhe/app/utils/error_handler.dart';
import 'package:zhenhe/app/utils/performance_util.dart';
import 'package:zhenhe/app/utils/video_request_headers.dart';
import 'package:zhenhe/app/utils/network/http_manager.dart';
import 'package:zhenhe/app_session.dart';
import 'package:dartx/dartx.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:video_player/video_player.dart';
import 'package:volume_controller/volume_controller.dart';
import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:window_manager/window_manager.dart';
import 'package:canvas_danmaku/canvas_danmaku.dart';
import 'package:crypto/crypto.dart';
import '../../data/movie_detail_entity.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:battery_plus/battery_plus.dart';
import 'package:intl/intl.dart';
import '../../routes/app_pages.dart';

// 添加播放器状态枚举
enum PlayerState { initial, loading, playing, paused, error, completed }

/// 视频播放器控制器
///
/// 管理视频播放状态、用户交互和播放控制。
/// 负责处理视频播放、暂停、进度控制、全屏切换、
/// 播放速度调节、填充模式切换等功能。
///
/// 主要功能：
/// - 视频播放控制（播放/暂停/停止）
/// - 播放进度管理（拖拽、快进/快退）
/// - 全屏模式切换
/// - 播放速度调节
/// - 视频填充模式切换
/// - DLNA投屏功能
/// - 剧集切换
/// - 下载管理
class PlayerController extends GetxController with WidgetsBindingObserver {
  PlayerController({
    PlayerScreenshotService? screenshotService,
    int Function()? playerTypeProvider,
    Future<void> Function(String message)? screenshotToast,
    MediaPlaybackCoordinator? mediaPlaybackCoordinator,
    ScreenAwakeService? screenAwakeService,
    DateTime Function()? playbackNow,
    HlsPlaybackPreparer? hlsPlaybackPreparer,
  }) : _screenshotService = screenshotService ?? PlayerScreenshotService(),
       _playerTypeProvider = playerTypeProvider ?? (() => app.playerType.value),
       _screenshotToast = screenshotToast ?? ToastUtil.show,
       _mediaPlaybackCoordinatorOverride = mediaPlaybackCoordinator,
       _screenAwakeServiceOverride = screenAwakeService,
       _playbackNow = playbackNow ?? DateTime.now,
       _hlsPlaybackPreparerOverride = hlsPlaybackPreparer {
    sleepTimer = PlaybackSleepTimer(onExpired: _handleSleepTimerExpired);
    _mediaDelegate = _PlayerVideoMediaDelegate(this);
  }

  final DateTime Function() _playbackNow;
  final HlsPlaybackPreparer? _hlsPlaybackPreparerOverride;
  late final HlsPlaybackPreparer _hlsPlaybackPreparer =
      _hlsPlaybackPreparerOverride ??
      HlsPlaybackPreparer(
        dio: Http.dio,
        requestOptions: app.http.buildUncachedOptions(),
      );
  PreparedHlsPlayback? _preparedPlayback;
  String? _preparedMediaKey;
  String? _disabledFilterMediaKey;
  CancelToken? _hlsPreparationToken;
  final _hlsPlayerLeases = <VideoPlayerController, HlsPlaybackLease>{};
  HlsPlaybackLease? _pipMediaLease;
  Completer<void>? _pipStartCompleter;
  Future<void>? _pipStopFuture;
  int? _pipGeneration;
  bool _suppressPipRestore = false;

  /// 原片源时间轴用于历史、切源与仍访问原片源的消费者。
  Duration toSourcePosition(Duration position) =>
      _preparedPlayback?.timeline.toSource(position) ?? position;
  // 重建期间进度暂存的是原片续播位置，旧映射不得再次换算。
  bool _progressUsesSourceTimeline = false;
  Duration get historyPosition => _progressUsesSourceTimeline
      ? lastPosition
      : toSourcePosition(lastPosition);
  final PlayerScreenshotService _screenshotService;
  final int Function() _playerTypeProvider;
  final Future<void> Function(String message) _screenshotToast;
  final MediaPlaybackCoordinator? _mediaPlaybackCoordinatorOverride;
  final ScreenAwakeService? _screenAwakeServiceOverride;
  late final PlaybackSleepTimer sleepTimer;
  late final _PlayerVideoMediaDelegate _mediaDelegate;
  late final String _mediaOwnerId = 'video-player-${identityHashCode(this)}';
  late final String _screenAwakeOwnerId =
      'video-player-screen-${identityHashCode(this)}';
  bool _isAppForeground = true;
  bool _resumeAfterBackground = false;
  bool? _lastScreenAwakePlayingState;

  PlaybackResumeCardService? get _resumeCards =>
      Get.isRegistered<PlaybackResumeCardService>()
      ? Get.find<PlaybackResumeCardService>()
      : null;
  MethodChannelShortplayResumeCard? get _resumeBridge =>
      Get.isRegistered<MethodChannelShortplayResumeCard>()
      ? Get.find<MethodChannelShortplayResumeCard>()
      : null;
  final _resumeWorkers = <Worker>[];
  StreamSubscription<String?>? _resumeOwnerSubscription;
  HistoryResumeSession? _cardSession;
  HistoryResumeSession? _historySession;
  int? _cardGeneration;
  bool _isInBackground = false, _resumeModeBlocked = false;
  bool get _systemControlsEnabled =>
      _resumeCards == null ||
      VideoResumePolicy.systemControlsAllowed(
        foreground: !_isInBackground,
        pip:
            pictureInPictureState.value == PictureInPictureState.starting ||
            pictureInPictureState.value == PictureInPictureState.active ||
            pictureInPictureState.value == PictureInPictureState.stopping,
        timedPlayback: sleepTimer.isActive,
        casting: app.castService.hasActiveSession,
        externalPlayback: Platform.isIOS
            ? _resumeBridge?.externalPlayback.value
            : false,
      );
  Future<void> _cardOperations = Future.value();
  Future<void>? _backgroundPause, _closingForResume;
  bool _preserveCardIntent = false;

  bool get _resumeCardAllowed =>
      _resumeCards != null &&
      VideoResumePolicy.allows(
        initialized:
            canPublishPlaybackProgress && !isLive && !movieEntity.isShortDrama,
        historyEnabled: app.isOpenHistory.value,
        pip:
            pictureInPictureState.value == PictureInPictureState.starting ||
            pictureInPictureState.value == PictureInPictureState.active ||
            pictureInPictureState.value == PictureInPictureState.stopping,
        timedPlayback: sleepTimer.isActive,
        casting: app.castService.hasActiveSession,
        externalPlayback: Platform.isIOS
            ? _resumeBridge?.externalPlayback.value
            : false,
      );

  void _setupResumeCards() {
    if (_resumeCards == null) return;
    _resumeWorkers.add(
      ever(pictureInPictureState, (_) => _syncResumeCardPolicy()),
    );
    _resumeWorkers.add(
      ever(app.castService.state, (_) => _syncResumeCardPolicy()),
    );
    _resumeWorkers.add(
      ever(app.isOpenHistory, (_) {
        app.historyService.refreshResumeIdentity();
        _syncResumeCardPolicy();
      }),
    );
    final bridge = _resumeBridge;
    if (bridge != null) {
      _resumeWorkers.add(
        ever(bridge.externalPlayback, (_) => _syncResumeCardPolicy()),
      );
    }
    _resumeOwnerSubscription = _mediaPlaybackCoordinator?.videoOwnerStream
        .listen((owner) {
          if (!_isDisposed &&
              owner != _mediaOwnerId &&
              _mediaPlaybackCoordinator?.activeVideoOwnerId == owner) {
            unawaited(_invalidateResumeCard());
          }
        });
  }

  void _syncResumeCardPolicy() {
    if (_isDisposed || _resumeCards == null) return;
    final blocked = !_resumeCardAllowed;
    if (blocked && !_resumeModeBlocked) unawaited(_invalidateResumeCard());
    _resumeModeBlocked = blocked;
    if (blocked) {
      _mediaPlaybackCoordinator?.syncVideo(_mediaOwnerId);
    }
  }

  Future<void> _invalidateResumeCard({bool resetSession = false}) async {
    if (resetSession) {
      _cardSession = null;
      _cardGeneration = null;
    }
    final cards = _resumeCards;
    if (cards != null && cards.owns(this)) await cards.invalidate();
  }

  void _bindHistorySession(MovieDetailEntity entity) {
    if (_resumeCards == null) return;
    final history = app.historyService;
    final previous = _historySession;
    if (previous != null && !history.isResumeSessionValid(previous)) return;
    if (previous == null && !isLive && !entity.isShortDrama) {
      // 用户进入新的播放页就撤销前一目标，不等网络解析/首帧后才取消旧入口。
      _resumeCards?.attach(this, kind: 'video', resume: _resumeFromCard);
    }
    if (previous == null ||
        previous.contentKey != history.buildContentKey(entity)) {
      _historySession = history.beginResumeSession(entity);
    }
  }

  /// 页面所有保存出口共用播放开始时的身份/删除代次，迟到回调不得重建记录。
  Future<bool> savePlaybackHistory(MovieDetailEntity entity) async {
    if (_isDisposed) return false;
    if (_resumeCards == null) {
      app.historyService.saveHistory(entity);
      return true;
    }
    _bindHistorySession(entity);
    final session = _historySession;
    if (session == null || !app.historyService.isResumeSessionValid(session)) {
      return false;
    }
    try {
      return await app.historyService.saveHistoryForResume(
        session,
        MovieDetailEntity.fromJson(entity.toJson()),
      );
    } catch (_) {
      logger.w('保存影视观看记录失败');
      return false;
    }
  }

  /// 同一代次串行保存原片时间轴的真实断点，再更新系统入口。
  Future<void> prepareResumeCard() {
    if (_resumeCards == null || _isDisposed) return Future.value();
    final generation = playbackGeneration;
    final pending = _cardOperations
        .then((_) async {
          if (_isDisposed ||
              generation != playbackGeneration ||
              !canPublishPlaybackProgress) {
            return;
          }
          if (Platform.isIOS) await _resumeBridge?.queryExternalPlayback();
          if (_isDisposed ||
              generation != playbackGeneration ||
              !_resumeCardAllowed) {
            return;
          }
          final history = app.historyService;
          final key = history.buildContentKey(movieEntity);
          if (_cardGeneration != generation ||
              _cardSession?.contentKey != key) {
            _cardGeneration = generation;
            _bindHistorySession(movieEntity);
            _cardSession = _historySession;
          }
          final session = _cardSession;
          if (session == null || session.contentKey != key) return;
          if (!history.isResumeSessionValid(session)) return;
          final snapshot = MovieDetailEntity.fromJson(movieEntity.toJson())
            ..historyTime = DateTime.now().millisecondsSinceEpoch
            ..historyPlayIndex = curEpisodeIndex.value
            ..historyPosition = historyPosition.inSeconds
            ..historyDuration = historyDuration.inSeconds;
          if (!await history.saveHistoryForResume(session, snapshot) ||
              _isDisposed ||
              generation != playbackGeneration ||
              !_resumeCardAllowed) {
            return;
          }
          final cards = _resumeCards!;
          if (_mediaPlaybackCoordinator?.activeVideoOwnerId != _mediaOwnerId) {
            // 真正前台播放才取得所有权，后台更新不得抢回其他媒体。
            if (!_isAppForeground || playerValue?.isPlaying != true) return;
            if (!await _activateSleepMediaSession()) return;
          }
          if (_isDisposed ||
              generation != playbackGeneration ||
              !_resumeCardAllowed) {
            return;
          }
          _resumeModeBlocked = false;
          cards.attach(this, kind: 'video', resume: _resumeFromCard);
          final episodes = snapshot.getEpisodeList();
          final index = history.resolveHistoryEpisodeIndex(snapshot);
          await cards.update(
            this,
            ResumeCardSnapshot(
              kind: 'video',
              contentId: key,
              partition: session.identityKey,
              recordRevision: snapshot.historyTime,
              payload: {
                'title': snapshot.vodName?.trim().isNotEmpty == true
                    ? snapshot.vodName!.trim()
                    : name,
                'episodeNumber': index + 1,
                'subtitle': VideoResumePolicy.subtitle(
                  episodes.isEmpty ? '' : episodes[index].name,
                  Duration(seconds: snapshot.historyPosition),
                ),
                if (snapshot.vodPic?.isNotEmpty == true)
                  'coverUrl': snapshot.vodPic,
              },
              isValid: () =>
                  !_isDisposed &&
                  generation == playbackGeneration &&
                  history.isResumeSessionValid(session),
            ),
          );
        })
        .catchError((Object _) {
          logger.w('更新影视继续观看卡片失败');
        });
    _cardOperations = pending;
    return pending;
  }

  Future<void> _resumeFromCard(ResumeCardTarget target) async {
    if (_isDisposed || !_isAppForeground || !_resumeCardAllowed) return;
    final record = target.record as MovieDetailEntity;
    if (app.historyService.buildContentKey(movieEntity) != target.contentId ||
        curEpisodeIndex.value != record.historyPlayIndex) {
      return;
    }
    _resumeAfterBackground = false;
    await play();
    await prepareResumeCard();
  }

  Future<void> closeForResumeNavigation() => _closingForResume ??= () async {
    _preserveCardIntent = true;
    await _resumeCards?.detach(this, preserveResumeIntent: true);
    await pause();
    onClose();
    await _resourceCleanup;
    await _cardOperations;
  }();
  Future<void> _resourceCleanup = Future.value();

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

  int get playbackGeneration => _playChangeToken;

  VideoPlayerOptions get _videoPlayerOptions => VideoPlayerOptions(
    allowBackgroundPlayback: true,
    preventsDisplaySleepDuringVideoPlayback: false,
  );

  /// video_player 播放器
  VideoPlayerController? vodController;

  VideoPlayerController? oldVodController;

  late M3U8Downloader m3u8Downloader = Get.put(M3U8Downloader());

  Timer? _stallWatchTimer;
  bool _isDisposed = false;
  bool _isTakingScreenshot = false;
  int _screenshotRequestToken = 0;

  bool get isTakingScreenshot => _isTakingScreenshot;

  // 使用 Completer 替代布尔锁，确保等待之前的销毁完成
  Completer<void>? _disposeCompleter;

  // playChange 操作的唯一标识，用于控制并发
  int _playChangeToken = 0;

  // 跳过逻辑的 Timer，需要跟踪以便取消
  Timer? _skipLogicTimer;

  VideoPlayerValue? get playerValue {
    return vodController?.value;
  }

  // 视频是否已经初始化完成
  bool get isInitialized {
    if (playerValue == null) return false;
    return playerValue!.isInitialized;
  }

  // 当前播放进度
  late Duration curPosition = const Duration();

  // 是否显示控制条
  bool _isControlBarVisible = true;

  // 是否显示锁屏
  bool _isLockVisible = true;

  // 定时器用来隐藏widget
  Timer? timer;

  // 是否全屏
  bool _isFullScreen = false;
  bool _isFullScreenTransitioning = false;
  bool _isDesktopInAppFullScreen = false;
  bool _isDesktopSystemFullScreen = false;

  // 画中画相关
  final PictureInPictureService _pipService = PictureInPictureService();
  final RxBool isPictureInPictureSupported = false.obs;
  final Rx<PictureInPictureState> pictureInPictureState =
      PictureInPictureState.none.obs;
  final RxBool _showPictureInPictureOverlay = false.obs;
  StreamSubscription<PictureInPictureState>? _pipStateSubscription;
  StreamSubscription<PictureInPicturePlaybackState>? _pipPlaybackSubscription;
  StreamSubscription<bool>? _pipModeSubscription;
  PictureInPicturePlaybackState? _lastPlaybackState;

  // Getters for external access
  bool get isFullScreen => _isFullScreen;
  bool get isDesktopInAppFullScreen => _isDesktopInAppFullScreen;
  bool get isDesktopSystemFullScreen => _isDesktopSystemFullScreen;
  bool get isControlBarVisible => _isControlBarVisible;
  bool get isLockVisible => _isLockVisible;
  bool get showPictureInPictureOverlay => _showPictureInPictureOverlay.value;

  bool get _isDesktopPlatform =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  bool _handleDesktopKeyboard(KeyEvent event) {
    if (!_isDesktopPlatform) return false;
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;
    if (playerValue == null) return false;

    final isRepeat = event is KeyRepeatEvent;
    final key = event.logicalKey;

    if (!isRepeat &&
        (key == LogicalKeyboardKey.escape ||
            key == LogicalKeyboardKey.goBack)) {
      back();
      return true;
    }
    if (isLock) return false;

    if (!isRepeat &&
        (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.select)) {
      onEnterFullScreen();
      return true;
    }
    if (!isRepeat && key == LogicalKeyboardKey.space) {
      onDoubleTap();
      return true;
    }

    if (isLive) return false;
    if (!playerValue!.isInitialized) return false;

    if (key == LogicalKeyboardKey.arrowLeft) {
      onSeekBeforeSeconds();
      return true;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      onSeekAfterSeconds();
      return true;
    }

    return false;
  }

  // 速度列表
  final speeds = AppConstants.playbackSpeeds;
  // 是否显示速度 widget
  var isShowSpeed = false.obs;
  // 当前速度索引
  var curSpeedIndex = AppConstants.defaultSpeedIndex.obs;

  // 视频拉伸模式相关
  final fillModes = AppConstants.fillModes;
  var curFillModeIndex = AppConstants.defaultFillModeIndex.obs;
  var isShowFillMode = false.obs;

  // 影视相关
  late MovieDetailEntity movieEntity;
  // 视频名称
  late String name = '';
  // 剧集名称
  var title = ''.obs;
  // 所有剧集数组
  List<MovieEpisodeEntity> episodes = [];
  // 当前剧集索引
  var curEpisodeIndex = 0.obs;

  // 是否显示剧集 widget
  var isShowEpisode = false.obs;

  // 跳过设置相关
  var isShowSkipSettings = false.obs;
  var skipStartSeconds = 0.obs;
  var skipEndSeconds = 0.obs;
  var skipStartEnabled = false.obs;
  var skipEndEnabled = false.obs;

  // 是否锁屏
  var isLock = false;

  // 是否正在拖动进度条或屏幕滑动
  final RxBool isDragging = false.obs;
  // 是否正在拖动进度条（专用于控制进度条高度变化）
  final RxBool isProgressBarDragging = false.obs;
  final RxBool isSeekPreviewVisible = false.obs;
  final Rxn<Duration> progressBarPreviewPosition = Rxn<Duration>();
  Timer? _progressBarSeekThrottleTimer;
  Timer? _seekPreviewHideTimer;
  Duration? _pendingProgressBarSeekPosition;
  DateTime? _lastProgressBarSeekAt;
  static const Duration _progressBarSeekInterval = Duration(milliseconds: 80);
  Timer? _longPressBoostTimer;
  final RxBool isLongPressSpeedLocked = false.obs;
  final RxBool isShowLongPressSpeedHint = false.obs;
  final RxString longPressSpeedHintText = ''.obs;
  int _speedBeforeLongPressIndex = AppConstants.defaultSpeedIndex;
  bool _isLongPressBoostActive = false;
  bool _shouldToggleLongPressSpeedLock = false;
  bool _didTriggerCurrentLockZoneHaptic = false;
  double _longPressLockZoneTop = double.infinity;

  // 是否有更多剧集
  bool get isMoreEpisode {
    return curEpisodeIndex < episodes.length - 1;
  }

  // 是否是直播
  var isLive = false;
  var webParseUrl = '';
  // 当前播放地址用于web 播放器解析
  var curPlayUrlForWebPlayer = '';
  // 用于投屏
  var curPlayUrlForShotScreen = '';

  // 监听回调频率控制相关
  DateTime? _lastCallbackTime;
  void Function(DateTime curTime, int playbackGeneration)? videoListener;

  // 亮度声音控制相关
  final isShowBrightnessVolume = false.obs;
  final isAdjustBrightness = false.obs;
  final brightnessProgress = 0.0.obs;
  final volumeProgress = 0.0.obs;
  bool _originalVolumeSystemUI = true;
  bool _didOverrideApplicationBrightness = false;
  double _verticalDragStartBrightness = 0.0;
  double _verticalDragStartVolume = 0.0;
  double _verticalDragAccumulatedDelta = 0.0;
  int _brightnessVolumeGestureToken = 0;

  Map<String, bool> canPlayVodMap = {};
  int _seekRequestToken = 0;
  bool _seekInProgress = false;
  final _playbackProgress = PlaybackProgress();
  PlaybackRecoverySession _playbackSession = PlaybackRecoverySession();
  Duration get lastPosition => _playbackProgress.position;
  Duration get historyDuration =>
      _preparedPlayback?.isFiltered == true &&
          _playbackProgress.duration > Duration.zero
      ? _preparedPlayback!.timeline.originalDuration
      : _playbackProgress.duration;

  bool get canPublishPlaybackProgress =>
      !_isDisposed &&
      !_playbackSession.isCancelled &&
      !_playbackSession.recovering &&
      !_playbackSession.restoring &&
      !_seekInProgress &&
      playerState.value != PlayerState.loading &&
      playerState.value != PlayerState.error &&
      !_playbackProgress.hasDiscontinuity &&
      playerValue?.isInitialized == true &&
      playerValue?.hasError == false;

  bool _ownsPlayback(
    PlaybackRecoverySession session,
    VideoPlayerController controller,
  ) =>
      !_isDisposed &&
      identical(session, _playbackSession) &&
      !session.isCancelled &&
      identical(controller, vodController);

  int curSourceIndex = 0;
  List<MovieDetailEntity> sourceMovieList = [];
  List<List<MovieEpisodeEntity>> sourceEpisodeMatrix = [];
  List<DateTime> errorTimestamps = [];
  DateTime? lastFailoverAt;

  // 添加新的状态变量
  final Rx<PlayerState> playerState = PlayerState.initial.obs;
  final RxString errorMessage = ''.obs;

  // 添加重试机制
  int _retryCount = 0;
  static const int maxRetryCount = 2;
  int? _preferredPlayerType;
  List<int> _playerFallbackOrder = [];

  static const Duration _stallCheckInterval = Duration(seconds: 3);
  static const Duration _stallThreshold = Duration(seconds: 12);
  Duration _lastObservedPosition = Duration.zero;
  DateTime? _lastPositionAdvancedAt;
  DateTime? _lastStallCheckAt;
  int _stallRecoveryCount = 0;

  // 跳过时间相关
  bool _hasSkippedStart = false;
  bool _hasSkippedEnd = false;
  Timer? _skipEndTimer;

  // 全屏时显示的设备状态
  final Battery _battery = Battery();
  final RxString currentTime = ''.obs;
  final RxInt batteryLevel = 100.obs;
  final Rx<BatteryState> batteryState = BatteryState.full.obs;
  Timer? _deviceStatusTimer;
  StreamSubscription<BatteryState>? _batteryStateSubscription;

  InAppLocalhostServer? localhostServer;

  // ==================== 弹幕相关 ====================
  /// 弹幕控制器
  DanmakuController? danmakuController;

  /// 弹幕缓存存储
  late GetStorage _danmakuCacheStorage;

  /// 弹幕开关（默认开启）
  final RxBool isDanmakuEnabled = true.obs;

  /// 弹幕是否正在加载
  final RxBool isDanmakuLoading = false.obs;

  /// 是否有弹幕数据
  final RxBool hasDanmakuData = false.obs;

  /// 是否支持尝试解析弹幕
  bool get supportsDanmaku {
    final url = curPlayUrlForWebPlayer.trim();
    final danmakuApiUrl = movieEntity.danmakuApiUrl.trim();
    if (url.isEmpty) {
      return false;
    }
    return danmakuApiUrl.isNotEmpty;
  }

  /// 弹幕数据列表（带时间信息）
  final List<TimedDanmakuItem> _danmakuItems = [];

  /// 当前已发送到的弹幕索引
  int _currentDanmakuIndex = 0;

  /// 上次检查弹幕时的播放时间（用于检测 seek）
  double _lastDanmakuCheckTime = 0.0;

  /// 弹幕发送定时器
  Timer? _danmakuTimer;

  /// 显示弹幕输入框
  final RxBool isShowDanmakuInput = false.obs;

  /// 弹幕 API 配置
  static const String _danmakuEnabledKey = 'danmaku_enabled';
  static const int _danmakuCacheExpiry = 86400000; // 1天（毫秒）
  static const String _danmakuCacheVersion = 'source_api_v1';

  // 添加播放器状态检查方法
  bool _isPlayerStateValid() {
    if (vodController == null || !vodController!.value.isInitialized) {
      return false;
    }
    return true;
  }

  @override
  void onInit() {
    super.onInit();
    _setupResumeCards();

    WidgetsBinding.instance.addObserver(this);
    sleepTimer.addListener(_onSleepTimerChanged);

    // 注册性能监控
    PerformanceUtil.registerController('PlayerController', this);

    HardwareKeyboard.instance.addHandler(_handleDesktopKeyboard);

    // 初始化画中画服务
    _initializePictureInPicture();

    // SystemChrome.setSystemUIOverlayStyle(
    //   SystemUiOverlayStyle(
    //     statusBarColor: Colors.transparent,
    //     statusBarIconBrightness: Brightness.light // 黑夜模式：白色图标
    //   ),
    // );

    // 初始化设备状态（时间和电量）
    _initDeviceStatus();

    // 初始化系统亮度和音量状态
    unawaited(_initSystemBrightnessVolume());

    // 初始化跳过片头片尾设置
    _loadSkipSettings();

    // 初始化弹幕设置
    _initDanmaku();
  }

  /// 从持久化配置同步跳过片头片尾设置。
  void _loadSkipSettings() {
    final manager = app.skipTimeManager;
    skipStartSeconds.value = manager.skipStartSeconds.value;
    skipEndSeconds.value = manager.skipEndSeconds.value;
    skipStartEnabled.value = manager.skipStartEnabled.value;
    skipEndEnabled.value = manager.skipEndEnabled.value;
  }

  /// 更新跳过片头开关。
  void updateSkipStartEnabled(bool enabled) {
    skipStartEnabled.value = enabled;
    app.skipTimeManager.toggleSkipStart(enabled);
    _refreshSkipEndTimerIfNeeded();
  }

  /// 更新跳过片尾开关。
  void updateSkipEndEnabled(bool enabled) {
    skipEndEnabled.value = enabled;
    app.skipTimeManager.toggleSkipEnd(enabled);
    _refreshSkipEndTimerIfNeeded();
  }

  /// 更新跳过片头时长。
  void updateSkipStartSeconds(int seconds) {
    skipStartSeconds.value = seconds;
    app.skipTimeManager.updateSkipStart(seconds);
    _refreshSkipEndTimerIfNeeded();
  }

  /// 更新跳过片尾时长。
  void updateSkipEndSeconds(int seconds) {
    skipEndSeconds.value = seconds;
    app.skipTimeManager.updateSkipEnd(seconds);
    _refreshSkipEndTimerIfNeeded();
  }

  /// 重置跳过设置。
  void resetSkipSettings() {
    updateSkipStartEnabled(false);
    updateSkipEndEnabled(false);
    updateSkipStartSeconds(0);
    updateSkipEndSeconds(0);
  }

  /// 播放中修改片尾设置后，重新挂载片尾跳过计时器。
  void _refreshSkipEndTimerIfNeeded() {
    _skipEndTimer?.cancel();
    _skipEndTimer = null;
    _hasSkippedEnd = false;

    if (_isPlayerStateValid() && playerValue?.isPlaying == true) {
      _handleSkipEnd();
    }
  }

  /// 初始化系统亮度和音量进度，并监听系统音量变化。
  Future<void> _initSystemBrightnessVolume() async {
    final volumeController = VolumeController.instance;
    _originalVolumeSystemUI = volumeController.showSystemUI;
    volumeController.showSystemUI = false;

    try {
      final volume = await volumeController.getVolume();
      if (_isDisposed) return;
      volumeProgress.value = volume.clamp(0.0, 1.0).toDouble();
    } catch (e) {
      logger.w('初始化系统音量失败: $e');
    }

    if (_isDisposed) return;

    try {
      volumeController.addListener((volume) {
        if (_isDisposed) return;
        volumeProgress.value = volume.clamp(0.0, 1.0).toDouble();
      }, fetchInitialVolume: true);
    } catch (e) {
      logger.w('监听系统音量失败: $e');
    }

    try {
      final brightness = await _getCurrentBrightnessProgress();
      if (_isDisposed) return;
      brightnessProgress.value = brightness;
    } catch (e) {
      logger.w('初始化屏幕亮度失败: $e');
    }
  }

  /// 恢复播放器进入时修改过的系统交互状态。
  Future<void> _restoreSystemBrightnessVolumeState() async {
    try {
      VolumeController.instance.showSystemUI = _originalVolumeSystemUI;
    } catch (e) {
      logger.w('恢复系统音量浮层设置失败: $e');
    }

    if (!_didOverrideApplicationBrightness) return;

    try {
      await ScreenBrightness.instance.resetApplicationScreenBrightness();
      _didOverrideApplicationBrightness = false;
    } catch (e) {
      logger.w('恢复应用亮度失败: $e');
    }
  }

  /// 读取当前亮度。若已覆盖应用亮度则优先读取应用亮度，否则先读系统亮度。
  Future<double> _getCurrentBrightnessProgress() async {
    // 如果之前通过应用亮度修改过，优先读取应用亮度，避免读到未被修改的系统亮度
    if (_didOverrideApplicationBrightness) {
      try {
        final brightness = await ScreenBrightness.instance.application;
        return brightness.clamp(0.0, 1.0).toDouble();
      } catch (e) {
        logger.w('获取应用亮度失败，使用当前亮度进度: $e');
      }
      return brightnessProgress.value.clamp(0.0, 1.0).toDouble();
    }

    try {
      final brightness = await ScreenBrightness.instance.system;
      return brightness.clamp(0.0, 1.0).toDouble();
    } catch (e) {
      logger.w('获取系统亮度失败，尝试读取应用亮度: $e');
    }

    try {
      final brightness = await ScreenBrightness.instance.application;
      return brightness.clamp(0.0, 1.0).toDouble();
    } catch (e) {
      logger.w('获取应用亮度失败，使用当前亮度进度: $e');
    }

    return brightnessProgress.value.clamp(0.0, 1.0).toDouble();
  }

  /// 初始化设备状态监听
  Future<void> _initDeviceStatus() async {
    // 更新当前时间
    _updateCurrentTime();

    // 每分钟更新一次时间
    _deviceStatusTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      _updateCurrentTime();
    });

    // 获取初始电量
    try {
      batteryLevel.value = await _battery.batteryLevel;
      batteryState.value = await _battery.batteryState;
    } catch (e) {
      logger.w('获取电量信息失败: $e');
    }

    // 监听电量状态变化
    _batteryStateSubscription = _battery.onBatteryStateChanged.listen((state) {
      batteryState.value = state;
      // 状态变化时也更新电量值
      _battery.batteryLevel
          .then((level) {
            batteryLevel.value = level;
          })
          .catchError((e) {
            logger.w('获取电量信息失败: $e');
          });
    });
  }

  /// 更新当前时间
  void _updateCurrentTime() {
    final now = DateTime.now();
    currentTime.value = DateFormat('HH:mm').format(now);
  }

  @override
  void onClose() {
    if (_isDisposed) return;
    _invalidateScreenshotRequest(updateUi: false);
    _isDisposed = true;
    for (final worker in _resumeWorkers) {
      worker.dispose();
    }
    unawaited(_resumeOwnerSubscription?.cancel());
    unawaited(
      _resumeCards?.detach(this, preserveResumeIntent: _preserveCardIntent),
    );
    _playbackSession.cancel();
    _cancelHlsPreparation();
    WidgetsBinding.instance.removeObserver(this);
    sleepTimer.removeListener(_onSleepTimerChanged);
    sleepTimer.dispose();
    unawaited(
      _mediaPlaybackCoordinator?.deactivateVideo(_mediaOwnerId) ??
          Future<void>.value(),
    );

    // 注销性能监控
    PerformanceUtil.unregisterController('PlayerController');

    HardwareKeyboard.instance.removeHandler(_handleDesktopKeyboard);

    // 清理定时器
    _stopPlaybackActivityTimers();
    timer?.cancel();
    _skipLogicTimer?.cancel();
    _skipLogicTimer = null;

    // 清理播放器资源
    _resourceCleanup = _cleanupPlayerResources();
    unawaited(_resourceCleanup);

    // 兜底恢复桌面端窗口状态，避免异常退出播放页后仍停留系统全屏。
    unawaited(_setDesktopWindowFullScreen(false));

    // 兜底恢复应用方向基线，避免异常销毁时保留全屏期间的自动旋转策略。
    if (!_isDesktopPlatform) {
      unawaited(_restoreAppOrientationBaseline());
    }

    // 恢复系统UI
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: [SystemUiOverlay.top, SystemUiOverlay.bottom],
    );

    // 禁用屏幕常亮
    unawaited(_setScreenAwake(false));

    // 停止本地服务器
    stopLocalhostServer();

    // 清理画中画资源
    _cleanupPictureInPicture();

    // 清理设备状态监听
    _deviceStatusTimer?.cancel();
    _batteryStateSubscription?.cancel();

    // 清理系统音量监听
    VolumeController.instance.removeListener();
    unawaited(_restoreSystemBrightnessVolumeState());

    // 清理弹幕资源
    _cleanupDanmaku();

    logger.w('播放器控制器销毁');
    super.onClose();
  }

  Future<bool> startSleepDuration(Duration duration) async {
    if (!await _activateSleepMediaSession()) return false;
    try {
      sleepTimer.startDuration(
        duration,
        playbackGeneration: playbackGeneration,
      );
      return true;
    } on RangeError {
      await _mediaPlaybackCoordinator?.deactivateVideo(_mediaOwnerId);
      ToastUtil.show('定时关闭时间需在 1–180 分钟之间');
      return false;
    }
  }

  Future<bool> startSleepAtEpisodeEnd() async {
    if (!await _activateSleepMediaSession()) return false;
    sleepTimer.startEndOfEpisode(playbackGeneration: playbackGeneration);
    return true;
  }

  Future<void> cancelSleepTimer({bool showMessage = false}) async {
    if (!sleepTimer.isActive) return;
    sleepTimer.cancel();
    await _mediaPlaybackCoordinator?.deactivateVideo(_mediaOwnerId);
    if (!_isAppForeground) {
      _resumeAfterBackground = false;
      await _forcePauseForSleep();
    }
    if (showMessage) {
      ToastUtil.show('已关闭定时关闭');
    }
  }

  Future<bool> consumeSleepEpisodeCompletion({int? playbackGeneration}) {
    return sleepTimer.consumeEpisodeCompletion(
      playbackGeneration: playbackGeneration ?? this.playbackGeneration,
    );
  }

  Future<bool> _activateSleepMediaSession() async {
    if (!GetPlatform.isMobile) return true;
    final coordinator = _mediaPlaybackCoordinator;
    if (coordinator == null) return false;
    return coordinator.activateVideo(_mediaDelegate);
  }

  Future<void> _handleSleepTimerExpired(PlaybackSleepTrigger trigger) async {
    if (_isDisposed) return;
    _resumeAfterBackground = false;
    await _invalidateResumeCard();
    if (pictureInPictureState.value == PictureInPictureState.active ||
        pictureInPictureState.value == PictureInPictureState.starting) {
      await stopPictureInPicture();
    }
    await _forcePauseForSleep();
    await _setScreenAwake(false);
    await _mediaPlaybackCoordinator?.deactivateVideo(_mediaOwnerId);
    if (_isAppForeground) {
      ToastUtil.show(
        trigger == PlaybackSleepTrigger.endOfEpisode
            ? '本集已播完，已暂停播放'
            : '定时关闭时间已到，已暂停播放',
      );
    }
  }

  Future<void> _forcePauseForSleep() async {
    timer?.cancel();
    _stopPlaybackActivityTimers();
    try {
      _savePlaybackHistoryForSleep();
      await vodController?.pause();
      _stopPlaybackActivityTimers();
      if (!_isDisposed) {
        playerState.value = PlayerState.paused;
        _isControlBarVisible = true;
        update();
      }
    } catch (error) {
      logger.w('自动睡眠暂停播放器失败: $error');
    }
  }

  void _savePlaybackHistoryForSleep() {
    final value = playerValue;
    if (value == null || !value.isInitialized || !app.isOpenHistory.value) {
      return;
    }
    movieEntity
      ..historyTime = DateTime.now().millisecondsSinceEpoch
      ..historyPlayIndex = curEpisodeIndex.value
      ..historyPosition = historyPosition.inSeconds
      ..historyDuration = historyDuration.inSeconds;
    unawaited(savePlaybackHistory(movieEntity));
  }

  void _onSleepTimerChanged() {
    if (_isDisposed) return;
    _syncResumeCardPolicy();
    _mediaPlaybackCoordinator?.syncVideo(_mediaOwnerId);
    update(['bottomBar', 'sleepTimer']);
  }

  Future<void> _syncScreenAwake() async {
    if (_isDisposed || !_isAppForeground || playerValue?.isPlaying != true) {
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
      logger.w('更新屏幕常亮状态失败: $error');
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
    if (_isDisposed) return;
    if (state != AppLifecycleState.resumed) {
      _isAppForeground = false;
      _stopPlaybackActivityTimers();
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (_isInBackground) return;
      _isInBackground = true;
      _resumeAfterBackground = playerValue?.isPlaying == true;
      unawaited(_setScreenAwake(false));
      if (!(sleepTimer.isActive && GetPlatform.isMobile) &&
          pictureInPictureState.value != PictureInPictureState.active) {
        final generation = playbackGeneration;
        _backgroundPause = () async {
          await _forcePauseForSleep();
          if (_isDisposed ||
              !_isInBackground ||
              generation != playbackGeneration) {
            return;
          }
          if (_resumeCardAllowed) {
            _mediaPlaybackCoordinator?.syncVideo(_mediaOwnerId);
            await prepareResumeCard();
            if (!_isDisposed &&
                _isInBackground &&
                generation == playbackGeneration &&
                _resumeCardAllowed) {
              await _resumeCards?.show(this);
            }
          } else {
            await _invalidateResumeCard();
          }
        }();
        unawaited(
          _backgroundPause!.catchError((Object _) {
            logger.w('影视后台卡片更新失败');
          }),
        );
      } else {
        unawaited(_invalidateResumeCard());
      }
      return;
    }
    if (state != AppLifecycleState.resumed) return;
    _isAppForeground = true;
    _isInBackground = false;
    unawaited(
      () async {
        await _backgroundPause;
        if (_isDisposed || !_isAppForeground) return;
        await sleepTimer.reconcile();
        if (_resumeAfterBackground && playerValue?.isPlaying != true) {
          await play();
        }
        _resumeAfterBackground = false;
        if (playerValue?.isPlaying == true) _startPlaybackActivityTimers();
        await _syncScreenAwake();
        await prepareResumeCard();
      }().catchError((Object _) {
        logger.w('影视前台状态恢复失败');
      }),
    );
  }

  Future<void> _restoreAppOrientationBaseline() {
    if (app.isLargeScreenDevice) {
      return SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
    if (GetPlatform.isMobile) {
      return SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
    }
    return Future<void>.value();
  }

  bool get _shouldUsePortraitFullScreen {
    final value = playerValue;
    if (value == null || !value.isInitialized) return false;

    final size = value.size;
    if (size.width <= 0 || size.height <= 0) {
      return value.aspectRatio < 1;
    }

    return size.height > size.width;
  }

  List<DeviceOrientation> _mobileFullScreenOrientations() {
    if (_shouldUsePortraitFullScreen) {
      return const [DeviceOrientation.portraitUp];
    }

    return const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ];
  }

  /// 清理播放器资源
  Future<void> _cleanupPlayerResources() async {
    try {
      final old = oldVodController;
      final current = vodController;
      final prepared = _preparedPlayback;
      _preparedPlayback = null;
      _preparedMediaKey = null;
      oldVodController = null;
      vodController = null;

      // 清理缓存数据
      canPlayVodMap.clear();

      // 清理定时器
      timer?.cancel();
      timer = null;
      _stopPlaybackActivityTimers();
      _skipLogicTimer?.cancel();
      _skipLogicTimer = null;
      _progressBarSeekThrottleTimer?.cancel();
      _progressBarSeekThrottleTimer = null;
      _seekPreviewHideTimer?.cancel();
      _seekPreviewHideTimer = null;
      _pendingProgressBarSeekPosition = null;
      isSeekPreviewVisible.value = false;
      progressBarPreviewPosition.value = null;
      _resetLongPressSpeedState();

      // 重置并发控制 token，使所有正在进行的异步操作失效
      _playbackSession.cancel();
      _playChangeToken++;

      unawaited(_restorePreferredPlayerTypeAfterDispose());

      // 重置跳过状态
      _hasSkippedStart = false;
      _hasSkippedEnd = false;
      _resetStallWatch();

      // 播放消费者先停止，列表服务在最后一个使用者退出后才释放。
      try {
        await _stopPipForMediaChange();
      } finally {
        // PiP 清理失败也必须停止页面播放器，避免销毁后的主实例继续运行。
        await _safeDisposePlayer(old);
        await _safeDisposePlayer(current);
        await prepared?.release();
      }

      logger.d('播放器资源清理完成');
    } catch (e) {
      logger.e('清理播放器资源时出错: $e');
    }
  }

  /// 安全地异步销毁播放器
  ///
  /// 此方法确保 MPV 原生线程有足够时间停止，防止 FFI 回调时 Dart 对象已被释放
  /// 使用 Completer 机制确保连续调用时不会跳过任何一个销毁操作
  Future<void> _safeDisposePlayer(VideoPlayerController? controller) async {
    if (controller == null) return;

    // 等待之前的销毁操作完成（如果有的话）
    final previousCompleter = _disposeCompleter;
    if (previousCompleter != null && !previousCompleter.isCompleted) {
      logger.d('等待之前的播放器销毁完成...');
      await previousCompleter.future;
    }

    // 创建新的 Completer
    final currentCompleter = Completer<void>();
    _disposeCompleter = currentCompleter;

    try {
      // 1. 先停止播放，让 MPV 线程进入空闲状态
      await controller.pause();

      // 2. 等待 MPV 原生线程处理完当前事件
      // 这是关键步骤，给原生层足够时间完成回调
      await Future.delayed(const Duration(milliseconds: 100));

      // 3. 移除监听器，防止后续回调
      controller.removeListener(videoStateListener);

      // 4. 再次短暂等待，确保监听器移除生效
      await Future.delayed(const Duration(milliseconds: 50));

      // 5. 真正销毁播放器
      await controller.dispose();

      // 6. 最后等待，确保原生资源完全释放
      await Future.delayed(const Duration(milliseconds: 50));

      logger.d('播放器安全销毁完成');
    } catch (e) {
      logger.e('安全销毁播放器时出错: $e');
    } finally {
      await _hlsPlayerLeases.remove(controller)?.release();
      // 完成当前 Completer，允许下一个销毁操作开始
      if (!currentCompleter.isCompleted) {
        currentCompleter.complete();
      }
    }
  }

  /// 设置视频名称
  void setDataSource({
    required MovieDetailEntity movieEntity,
    bool isLive = false,
  }) {
    this.isLive = isLive;
    this.movieEntity = movieEntity;
    _bindHistorySession(movieEntity);
    episodes = movieEntity.episodeList;
    name = movieEntity.vodName ?? '';
    if (movieEntity.jxUrl.isNotEmpty) {
      webParseUrl = movieEntity.jxUrl;
    }
    curEpisodeIndex.value = 0;
    setSourceCandidates([movieEntity], activeMovie: movieEntity);
  }

  void setSourceCandidates(
    List<MovieDetailEntity> sources, {
    MovieDetailEntity? activeMovie,
  }) {
    final validSources = sources.where((source) {
      return source.getEpisodeList().isNotEmpty;
    }).toList();

    sourceMovieList = validSources;
    sourceEpisodeMatrix = validSources.map((source) {
      return source.getEpisodeList();
    }).toList();

    final active = activeMovie ?? movieEntity;
    final activeIndex = validSources.indexWhere((source) {
      return source.sourceUrl == active.sourceUrl &&
          source.vodId == active.vodId;
    });
    curSourceIndex = activeIndex == -1 ? 0 : activeIndex;
  }

  /// 切换播放地址
  ///
  /// 使用 token 机制防止快速切换时产生竞态条件
  Future<void> playChange({
    required int index,
    Duration position = Duration.zero,
    bool isRetry = false,
    bool resetErrorRetry = true,
  }) async {
    if (_isDisposed) return;
    if (episodes.isEmpty) {
      ToastUtil.show('无资源，请更换资源');
      return;
    }

    var playbackPosition = position;
    final sourcePosition = position;
    _cancelHlsPreparation();
    final preparationToken = _hlsPreparationToken = CancelToken();

    _invalidateScreenshotRequest();

    // 增加 token，使之前的异步操作失效
    final currentToken = ++_playChangeToken;
    unawaited(_invalidateResumeCard(resetSession: true));
    _playbackSession.cancel();
    final session = _playbackSession = PlaybackRecoverySession();
    session.restoring = position > Duration.zero;
    _progressUsesSourceTimeline = true;
    _playbackProgress.reset(position: position);
    _seekRequestToken++;
    _seekInProgress = false;
    _progressBarSeekThrottleTimer?.cancel();
    _progressBarSeekThrottleTimer = null;
    _pendingProgressBarSeekPosition = null;
    sleepTimer.updatePlaybackGeneration(currentToken);
    if (!isRetry) {
      if (resetErrorRetry) {
        _retryCount = 0;
      }
      _preferredPlayerType = _preferredPlayerTypeFromSettings();
      _playerFallbackOrder = _buildPlayerFallbackOrder(_preferredPlayerType!);
    }
    if (isRetry) {
      logger.w('🔄 正在尝试自动降级重试... 当前播放器类型: ${app.playerType.value}');
    } else {
      logger.i('🎬 开始切换剧集 [$index]，token: $currentToken');
    }

    try {
      playerState.value = PlayerState.loading;
      errorMessage.value = '';
      _resetLongPressSpeedState();
      _resetStallWatch();
      _stopPlaybackActivityTimers();

      // 取消之前的跳过逻辑 Timer
      _skipLogicTimer?.cancel();
      _skipLogicTimer = null;
      _skipEndTimer?.cancel();
      _skipEndTimer = null;

      // 取消之前的播放器
      final safeIndex = index.clamp(0, episodes.length - 1);
      if (safeIndex != index) {
        logger.w('剧集索引越界，已从 $index 修正为 $safeIndex');
      }

      canPlayVodMap = {};
      curEpisodeIndex.value = safeIndex;
      MovieEpisodeEntity episode = episodes[curEpisodeIndex.value];
      title.value = episode.name;
      String url = episode.url;
      final mediaKey =
          '${movieEntity.sourceUrl}\n${movieEntity.vodId}\n${movieEntity.vodReurl}\n$url';
      await _stopPipForMediaChange();
      if (currentToken != _playChangeToken) return;
      canPlayVodMap[url] = true;

      // 安全销毁旧播放器，确保 MPV 原生线程完全停止
      if (vodController != null) {
        final controllerToDispose = vodController;
        vodController = null; // 先置空，阻止新的回调访问

        // 异步安全销毁
        await _safeDisposePlayer(controllerToDispose);
      }

      // 检查 token 是否被新的切换操作取代
      if (currentToken != _playChangeToken) {
        logger.w('⚠️ Token $currentToken 已过期，中止本次切换');
        return;
      }

      // 同时清理可能存在的旧控制器
      if (oldVodController != null) {
        final oldToDispose = oldVodController;
        oldVodController = null;
        await _safeDisposePlayer(oldToDispose);
      }

      // 再次检查 token
      if (currentToken != _playChangeToken) return;

      if (!isRetry) {
        _restorePreferredPlayerType();
      }

      if (_preparedMediaKey != mediaKey) {
        final previous = _preparedPlayback;
        _preparedPlayback = null;
        _preparedMediaKey = null;
        _disabledFilterMediaKey = null;
        await previous?.release();
        if (currentToken != _playChangeToken) return;
      }
      curPlayUrlForWebPlayer = url;
      update();

      // 尝试从缓存获取本地下载视频
      VideoPlayerController? newVodController;
      final directLocalPath = _localPlaybackPath(url);
      String? localM3u8 = directLocalPath == null
          ? await m3u8Downloader.getLocalM3U8File(url)
          : null;

      // 检查 token
      if (currentToken != _playChangeToken) return;

      if ((directLocalPath != null || localM3u8 != null) &&
          _preparedPlayback != null) {
        final online = _preparedPlayback;
        _preparedPlayback = null;
        _preparedMediaKey = null;
        await online?.release();
        if (currentToken != _playChangeToken) return;
      }

      if (directLocalPath != null) {
        final localFile = File(directLocalPath);
        if (!await localFile.exists()) {
          throw StateError('本地下载文件不存在');
        }
        logger.i('播放本地下载文件: $directLocalPath');
        curPlayUrlForShotScreen = directLocalPath;
        newVodController = await _createLocalVideoController(directLocalPath);
      } else if (localM3u8 != null) {
        // 本地有下载的视频
        logger.w('本地有缓存:$localM3u8');
        curPlayUrlForShotScreen = localM3u8;
        newVodController = await _createLocalVideoController(localM3u8);
      } else {
        // 去广告 - 异步解析URL
        if (!isRetry) logger.i('开始解析URL: $url');
        final parseStartTime = DateTime.now();

        String parsedUrl;
        try {
          // 添加超时控制
          parsedUrl =
              _preparedPlayback?.sourceUri.toString() ??
              await app
                  .jsonParseWithUrl(url, movieEntity.vodReurl)
                  .timeout(
                    const Duration(seconds: 15),
                    onTimeout: () {
                      logger.w('URL解析超时，使用原始URL');
                      return url;
                    },
                  );

          if (!isRetry) {
            final parseDuration = DateTime.now().difference(parseStartTime);
            logger.i('URL解析完成，耗时: ${parseDuration.inMilliseconds}ms');
          }
        } catch (e) {
          logger.e('URL解析失败: $e，使用原始URL');
          parsedUrl = url;
        }

        // 检查 token
        if (currentToken != _playChangeToken) return;

        if (canPlayVodMap[url] == null) {
          return;
        }
        curPlayUrlForShotScreen = parsedUrl;
        if (parsedUrl.contains('.html')) {
          errorMessage.value = '当前资源为网页播放地址，请使用网页播放或更换资源';
          _playbackProgress.acceptSeek(playbackPosition);
          if (attemptFailover(reason: '当前源为网页播放地址')) {
            return;
          }
          playerState.value = PlayerState.error;
          update();
          return;
        }
        update();
        if (!isRetry) logger.w('播放第$curEpisodeIndex集, 地址:$parsedUrl');
        PreparedHlsPlayback prepared;
        if (_preparedPlayback != null && _preparedMediaKey == mediaKey) {
          prepared = _preparedPlayback!;
        } else {
          prepared = _disabledFilterMediaKey == mediaKey || isLive
              ? PreparedHlsPlayback.original(
                  Uri.parse(parsedUrl),
                  headers: VideoRequestHeaders.forUrl(parsedUrl),
                )
              : await _hlsPlaybackPreparer.prepare(
                  parsedUrl,
                  headers: VideoRequestHeaders.forUrl(parsedUrl),
                  cancelToken: preparationToken,
                );
          if (currentToken != _playChangeToken || _isDisposed) {
            await prepared.release();
            return;
          }
          _preparedPlayback = prepared;
          _preparedMediaKey = mediaKey;
          if (prepared.preparationFailure != null) {
            logger.w('本地广告过滤准备失败，使用原片：${prepared.preparationFailure}');
          }
          if (prepared.isFiltered) {
            logger.i(
              '本地广告过滤命中 ppvod-ad-injected-v1：${prepared.removedSegmentCount} 个切片，${prepared.timeline.removedDuration.inMilliseconds}ms',
            );
          }
        }
        playbackPosition = prepared.timeline.toPlayback(sourcePosition);
        _playbackProgress.reset(position: playbackPosition);
        _progressUsesSourceTimeline = false;
        session.restoring = playbackPosition > Duration.zero;
        newVodController = VideoPlayerController.networkUrl(
          prepared.playbackUri,
          httpHeaders: prepared.headers,
          videoPlayerOptions: _videoPlayerOptions,
        );
        _hlsPlayerLeases[newVodController] = prepared.retain();
      }

      // 检查 token
      if (currentToken != _playChangeToken) {
        await _safeDisposePlayer(newVodController);
        return;
      }

      // 本地播放没有过滤映射，位置已经是原片时间轴。
      if (directLocalPath != null || localM3u8 != null) {
        _progressUsesSourceTimeline = false;
      }
      newVodController.addListener(videoStateListener);
      await newVodController.setLooping(false);

      if (!isRetry) logger.i('📺 开始初始化播放器...');
      final initStartTime = DateTime.now();

      try {
        await session.wait(
          newVodController.initialize().timeout(
            const Duration(seconds: 15),
            onTimeout: () {
              throw TimeoutException('播放器初始化超时，请检查网络或更换播放源');
            },
          ),
        );

        final initDuration = DateTime.now().difference(initStartTime);
        if (!isRetry) {
          logger.i('✅ 播放器初始化完成，耗时: ${initDuration.inMilliseconds}ms');
        } else {
          logger.i('✅ 当前播放器重试初始化完成');
        }

        // 检查 token
        if (currentToken != _playChangeToken) {
          await _safeDisposePlayer(newVodController);
          return;
        }

        await newVodController.setPlaybackSpeed(speeds[curSpeedIndex.value]);

        // 检查 token
        if (currentToken != _playChangeToken) {
          await _safeDisposePlayer(newVodController);
          return;
        }

        if (canPlayVodMap[url] == null) {
          await _safeDisposePlayer(newVodController);
          return;
        }

        vodController = newVodController;
        if (playerValue!.hasError) {
          throw StateError('播放器初始化后状态异常');
        }

        _resetStallWatch();
        _hasSkippedStart = false;
        _hasSkippedEnd = false;
        resetDanmaku();
        loadDanmaku();

        if (playbackPosition > Duration.zero) {
          try {
            await resumePlaybackAt(newVodController, playbackPosition, session);
            if (!_ownsPlayback(session, newVodController)) return;
            if (newVodController.value.hasError) throw StateError('恢复播放失败');
            session.restoring = false;
            _playbackProgress.acceptSeek(playbackPosition);
            _playbackProgress.observe(newVodController.value);
            playerState.value = PlayerState.playing;
            _markPositionAdvanced(playbackPosition, _playbackNow());
            _startPlaybackActivityTimers();
            _handleSkipEndOnly();
            await _syncScreenAwake();
            if (!_ownsPlayback(session, newVodController)) return;
            _mediaPlaybackCoordinator?.syncVideo(_mediaOwnerId);
            delayHiddenControlBar();
          } on PlaybackRecoveryCancelled {
            return;
          } catch (_) {
            if (!_ownsPlayback(session, newVodController)) return;
            session.restoring = false;
            if (await _fallbackFilteredPlayback(
              mediaKey,
              safeIndex,
              sourcePosition,
              session,
            )) {
              return;
            }
            await _showRecoveryFailure();
            return;
          }
        } else {
          session.restoring = false;
          await play();
          if (!_ownsPlayback(session, newVodController)) return;
          _skipLogicTimer = Timer(const Duration(milliseconds: 100), () {
            if (_ownsPlayback(session, newVodController!)) _handleSkipLogic();
          });
        }
        update();
      } catch (error) {
        logger.e('播放器初始化错误: $error');

        // 初始化中的实例尚未交给 vodController，取消时也必须释放。
        if (currentToken != _playChangeToken || session.isCancelled) {
          await _safeDisposePlayer(newVodController);
          return;
        }

        // 先解除所有权，释放过程的回调不得触发新的恢复。
        if (identical(vodController, newVodController)) vodController = null;
        // 清理失败的播放器
        try {
          await _safeDisposePlayer(newVodController);
        } catch (_) {}

        if (session.isCancelled || _isDisposed) return;
        if (await _fallbackFilteredPlayback(
          mediaKey,
          safeIndex,
          sourcePosition,
          session,
        )) {
          return;
        }
        final currentType = app.playerType.value;
        final nextType = _getNextFallbackPlayerType(currentType);

        if (nextType != null) {
          _retryCount++;
          logger.w(
            '⚠️ 播放器 [$currentType] 初始化失败，准备尝试 [${AppConstants.playerTypeNames[nextType]}]，候选序列: $_playerFallbackOrder',
          );

          app.playerType.value = nextType;
          app.switchPlayer();

          await playChange(
            index: safeIndex,
            position: sourcePosition,
            isRetry: true,
          );
        } else {
          _playbackProgress.acceptSeek(playbackPosition);
          if (attemptFailover(reason: '当前源加载失败')) {
            return;
          }

          _restorePreferredPlayerType();
          errorMessage.value = error.toString();
          playerState.value = PlayerState.error;
          update();

          if (isRetry) {
            ToastUtil.show('当前源暂时播放不了，请手动切换其他播放源');
          } else {
            ToastUtil.show(formatPlaybackIssueReason(error.toString()));
          }
        }
      }
    } catch (e) {
      if (_isDisposed || currentToken != _playChangeToken) return;
      logger.e('播放地址切换错误: $e');
      if (currentToken == _playChangeToken) {
        if (attemptFailover(reason: '播放地址切换失败')) {
          return;
        }
        _restorePreferredPlayerType();
        session.restoring = false;
        await _showRecoveryFailure();
      }
    }
  }

  String? _localPlaybackPath(String url) {
    final uri = Uri.tryParse(url);
    if (uri?.scheme == 'file') return uri!.toFilePath();
    if (url.startsWith('/')) return url;
    return null;
  }

  void _cancelHlsPreparation() {
    final token = _hlsPreparationToken;
    _hlsPreparationToken = null;
    if (token != null && !token.isCancelled) token.cancel('播放会话已更换');
  }

  Future<bool> _fallbackFilteredPlayback(
    String mediaKey,
    int index,
    Duration sourcePosition,
    PlaybackRecoverySession session,
  ) async {
    if (_isDisposed ||
        !identical(session, _playbackSession) ||
        session.isCancelled ||
        _preparedPlayback?.isFiltered != true ||
        _disabledFilterMediaKey == mediaKey) {
      return false;
    }
    _disabledFilterMediaKey = mediaKey;
    session.restoring = true;
    _progressUsesSourceTimeline = true;
    _playbackProgress.reset(position: sourcePosition);
    final prepared = _preparedPlayback;
    _preparedPlayback = PreparedHlsPlayback.original(
      prepared!.sourceUri,
      headers: prepared.headers,
    );
    logger.w('过滤媒体无法加载或定位，保留进度回退原片源');
    await _stopPipForMediaChange();
    await prepared.release();
    if (_isDisposed || !identical(session, _playbackSession)) return true;
    await playChange(index: index, position: sourcePosition, isRetry: true);
    return true;
  }

  Future<VideoPlayerController> _createLocalVideoController(
    String localPath,
  ) async {
    if ((GetPlatform.isMacOS || GetPlatform.isIOS) &&
        localPath.toLowerCase().endsWith('.m3u8')) {
      final documentRoot = File(localPath).parent.path;
      await stopLocalhostServer();
      localhostServer = InAppLocalhostServer(
        port: 8081,
        documentRoot: documentRoot,
        directoryIndex: 'index.m3u8',
      );
      await localhostServer?.start();
      const localUrl = 'http://localhost:8081/index.m3u8';
      return VideoPlayerController.networkUrl(
        Uri.parse(localUrl),
        httpHeaders: VideoRequestHeaders.forUrl(localUrl),
        videoPlayerOptions: _videoPlayerOptions,
      );
    }

    return VideoPlayerController.file(
      File(localPath),
      videoPlayerOptions: _videoPlayerOptions,
    );
  }

  List<int> _buildPlayerFallbackOrder(int preferredType) {
    final platformOrder = GetPlatform.isWindows
        ? const [
            AppConstants.playerTypeMediaKit,
            AppConstants.playerTypeStandard,
            AppConstants.playerTypeFVP,
          ]
        : const [
            AppConstants.playerTypeStandard,
            AppConstants.playerTypeMediaKit,
            AppConstants.playerTypeFVP,
          ];

    return [
      preferredType,
      ...platformOrder.where((type) => type != preferredType),
    ];
  }

  int _preferredPlayerTypeFromSettings() {
    final storedType = app.storage.read(AppConstants.playerTypeKey);
    if (storedType is int) return storedType;

    return AppConstants.defaultPlayerType;
  }

  int? _getNextFallbackPlayerType(int currentType) {
    if (_playerFallbackOrder.isEmpty) {
      _playerFallbackOrder = _buildPlayerFallbackOrder(currentType);
    }

    final currentIndex = _playerFallbackOrder.indexOf(currentType);
    final nextIndex = currentIndex == -1 ? 0 : currentIndex + 1;
    if (nextIndex >= _playerFallbackOrder.length || nextIndex > maxRetryCount) {
      return null;
    }
    return _playerFallbackOrder[nextIndex];
  }

  void _restorePreferredPlayerType() {
    final preferredType = _preferredPlayerType;
    if (preferredType == null || app.playerType.value == preferredType) {
      return;
    }

    app.playerType.value = preferredType;
    app.switchPlayer();
    logger.i('已恢复用户播放器设置: ${AppConstants.playerTypeNames[preferredType]}');
  }

  Future<void> _restorePreferredPlayerTypeAfterDispose() async {
    await Future.delayed(const Duration(milliseconds: 500));
    _restorePreferredPlayerType();
  }

  Future<void> stopLocalhostServer() async {
    if (localhostServer?.isRunning() == true) {
      await localhostServer?.close();
    }
  }

  Future<void> playPrev() async {
    if (curEpisodeIndex.value == 0) {
      pause();
      return;
    }
    curEpisodeIndex.value--;
    playChange(index: curEpisodeIndex.value);
  }

  Future<void> playNext() async {
    if (curEpisodeIndex.value == episodes.length - 1) {
      pause();
      return;
    }
    curEpisodeIndex.value++;
    playChange(index: curEpisodeIndex.value);
  }

  void replay() {
    // 错误页的“重试”继续当前进度，只有主动切集才默认从零开始。
    unawaited(
      playChange(index: curEpisodeIndex.value, position: historyPosition),
    );
  }

  Future<void> _showRecoveryFailure() async {
    final session = _playbackSession;
    final controller = vodController;
    _stopPlaybackActivityTimers();
    errorMessage.value = '播放位置恢复失败，请重试或更换播放源';
    playerState.value = PlayerState.error;
    _showControlBar(fullUpdate: true);
    update();
    if (controller == null) return;
    try {
      await session.wait(
        controller.pause().timeout(const Duration(seconds: 5)),
      );
      if (_ownsPlayback(session, controller)) await _syncScreenAwake();
    } catch (_) {
      // 保留错误页和恢复位置；手动重试或退出会释放这个实例。
    }
  }

  /// 播放视频
  ///
  /// 开始播放当前视频，并更新播放状态为 playing。
  /// 如果播放器状态无效则不会执行任何操作。
  /// 播放成功后会自动延迟隐藏控制条。
  Future<void> play() async {
    if (_isDisposed ||
        !_systemControlsEnabled ||
        !_isPlayerStateValid() ||
        _playbackSession.restoring ||
        _playbackSession.recovering ||
        playerState.value == PlayerState.error) {
      return;
    }
    final session = _playbackSession;
    final controller = vodController!;

    // 优化：使用状态检查代替原生调用，避免MethodChannel延迟
    if (pictureInPictureState.value == PictureInPictureState.starting ||
        pictureInPictureState.value == PictureInPictureState.active ||
        pictureInPictureState.value == PictureInPictureState.stopping) {
      logger.w('画中画正在运行，无法操作Flutter播放器');
      ToastUtil.show('画中画正在运行中，请先退出画中画');
      return;
    }

    try {
      await controller.play();
      if (!_ownsPlayback(session, controller) ||
          session.recovering ||
          controller.value.hasError ||
          playerState.value == PlayerState.error) {
        return;
      }
      playerState.value = PlayerState.playing;
      _startPlaybackActivityTimers();
      await _syncScreenAwake();
      if (!_ownsPlayback(session, controller)) return;
      _mediaPlaybackCoordinator?.syncVideo(_mediaOwnerId);
      delayHiddenControlBar();
    } catch (e) {
      if (!_ownsPlayback(session, controller)) return;
      ErrorHandler.handlePlayerError(
        e,
        context: '视频播放',
        showToast: false, // 播放器有自己的错误显示机制
      );
      _handlePlayerError();
    }
  }

  /// 处理跳过逻辑
  void _handleSkipLogic() {
    if (!_isPlayerStateValid()) return;

    logger.i(
      '开始处理跳过逻辑 - 片头: ${skipStartEnabled.value}, 片尾: ${skipEndEnabled.value}',
    );

    // 处理跳过片头
    _handleSkipStart();

    // 处理跳过片尾
    _handleSkipEnd();
  }

  /// 只处理跳过片尾（用于有历史播放记录的情况）
  void _handleSkipEndOnly() {
    if (!_isPlayerStateValid()) return;

    // 只处理跳过片尾，不处理跳过片头
    _handleSkipEnd();
  }

  /// 处理跳过片头
  void _handleSkipStart() {
    if (!_isPlayerStateValid() || _hasSkippedStart) return;

    logger.i(
      '检查跳过片头设置: skipStartEnabled=${skipStartEnabled.value}, skipSeconds=${skipStartSeconds.value}',
    );

    if (skipStartEnabled.value && skipStartSeconds.value > 0) {
      final skipSeconds = skipStartSeconds.value;
      _hasSkippedStart = true;
      logger.i('开始跳过片头 $skipSeconds秒');

      // 延迟一点时间确保播放器完全准备好
      final session = _playbackSession;
      final controller = vodController!;
      Timer(const Duration(milliseconds: 500), () async {
        if (!_ownsPlayback(session, controller) || !_isPlayerStateValid()) {
          logger.w('播放器状态无效，取消跳过片头');
          return;
        }

        if (await seekPlayback(Duration(seconds: skipSeconds))) {
          ToastUtil.show('已跳过片头 ${_formatTime(skipSeconds)}');
        }
      });
    }
  }

  /// 处理跳过片尾
  void _handleSkipEnd() {
    if (!_isPlayerStateValid() ||
        playerValue?.isPlaying != true ||
        _hasSkippedEnd) {
      return;
    }

    if (skipEndEnabled.value && skipEndSeconds.value > 0) {
      final skipSeconds = skipEndSeconds.value;
      if (skipSeconds > 0 && playerValue!.duration.inSeconds > skipSeconds) {
        _hasSkippedEnd = true;

        // 计算跳过片尾的时间点
        final skipEndTime = playerValue!.duration.inSeconds - skipSeconds;

        // 设置定时器，在接近结束时自动跳过
        final session = _playbackSession;
        final controller = vodController!;
        _skipEndTimer = Timer.periodic(const Duration(seconds: 1), (
          timer,
        ) async {
          if (!_ownsPlayback(session, controller) || !_isPlayerStateValid()) {
            timer.cancel();
            return;
          }

          final currentTime = playerValue!.position.inSeconds;
          if (currentTime >= skipEndTime) {
            timer.cancel();
            if (await seekPlayback(playerValue!.duration)) {
              ToastUtil.show('已跳过片尾 ${_formatTime(skipSeconds)}');
            }
          }
        });
      }
    }
  }

  /// 格式化时间显示
  String _formatTime(int seconds) {
    if (seconds < 60) {
      return '$seconds秒';
    } else {
      int minutes = seconds ~/ 60;
      int remainingSeconds = seconds % 60;
      if (remainingSeconds == 0) {
        return '$minutes分钟';
      } else {
        return '$minutes分$remainingSeconds秒';
      }
    }
  }

  Future<void> pause() async {
    if (_isDisposed || !_isPlayerStateValid()) return;
    final session = _playbackSession;
    final controller = vodController!;

    // 优化：使用状态检查代替原生调用，避免MethodChannel延迟
    if (pictureInPictureState.value == PictureInPictureState.active) {
      logger.w('画中画正在运行，无法操作Flutter播放器');
      ToastUtil.show('画中画正在运行中，请先退出画中画');
      return;
    }

    try {
      timer?.cancel();
      _stopPlaybackActivityTimers();
      await controller.pause();
      if (!_ownsPlayback(session, controller) ||
          session.restoring ||
          session.recovering ||
          playerState.value == PlayerState.error) {
        return;
      }
      _stopPlaybackActivityTimers();
      playerState.value = PlayerState.paused;
      await _syncScreenAwake();
      _mediaPlaybackCoordinator?.syncVideo(_mediaOwnerId);
      _isControlBarVisible = true;
      update();
    } catch (e) {
      if (!_ownsPlayback(session, controller)) return;
      logger.e('暂停错误: $e');
      _handlePlayerError();
    }
  }

  Future<void> _applySpeed(int index) async {
    curSpeedIndex.value = index;
    double speed = speeds[curSpeedIndex.value];
    await vodController?.setPlaybackSpeed(speed);
    update();
  }

  Future<void> _applyLongPressBoostSpeed() async {
    await vodController?.setPlaybackSpeed(AppConstants.longPressBoostSpeed);
    update();
  }

  void _resetLongPressSpeedState() {
    _longPressBoostTimer?.cancel();
    _hideLongPressSpeedHint();
    if (isLongPressSpeedLocked.value || _isLongPressBoostActive) {
      curSpeedIndex.value = _speedBeforeLongPressIndex;
    }
    isLongPressSpeedLocked.value = false;
    _isLongPressBoostActive = false;
    _shouldToggleLongPressSpeedLock = false;
    _didTriggerCurrentLockZoneHaptic = false;
  }

  Future<void> setSpeed(int index) async {
    _longPressBoostTimer?.cancel();
    _isLongPressBoostActive = false;
    _shouldToggleLongPressSpeedLock = false;
    isLongPressSpeedLocked.value = false;
    _speedBeforeLongPressIndex = index;
    await _applySpeed(index);
  }

  void setFillMode(int index) {
    curFillModeIndex.value = index;
    update();
  }

  void videoStateListener() async {
    if (_isDisposed || vodController == null) return;
    final value = playerValue!;
    if (_lastScreenAwakePlayingState != value.isPlaying) {
      _lastScreenAwakePlayingState = value.isPlaying;
      unawaited(_syncScreenAwake());
    }
    if (value.hasError) {
      _stopPlaybackActivityTimers();
      _handlePlayerError();
      return;
    }
    if (!_isPlayerStateValid() ||
        _playbackSession.restoring ||
        _seekInProgress ||
        _playbackSession.recovering ||
        playerState.value == PlayerState.loading ||
        playerState.value == PlayerState.error) {
      return;
    }
    _playbackProgress.observe(value);

    if (playerValue!.isPlaying) {
      _startPlaybackActivityTimers();
    } else {
      _stopPlaybackActivityTimers();
    }

    unawaited(sleepTimer.reconcile());
    _mediaPlaybackCoordinator?.syncVideo(_mediaOwnerId);

    final currentTime = _playbackNow();
    if (_lastCallbackTime == null ||
        currentTime.difference(_lastCallbackTime!).inMilliseconds >= 1000) {
      _lastCallbackTime = currentTime;
      try {
        if (!playerValue!.isPlaying && !_isControlBarVisible) {
          _isControlBarVisible = true;
          _isLockVisible = true;
        }

        if (playerValue!.hasError) {
          _handlePlayerError();
        } else {
          errorMessage.value = '';
          _checkPlaybackStall(currentTime);
        }

        update(['topBar', 'bottomBar', 'sideControls']);
      } catch (e) {
        logger.e('播放器状态更新错误: $e');
        _handlePlayerError();
      }
    }

    if (canPublishPlaybackProgress) {
      videoListener?.call(currentTime, playbackGeneration);
    }
  }

  void _resetStallWatch() {
    _lastObservedPosition = Duration.zero;
    _lastPositionAdvancedAt = null;
    _lastStallCheckAt = null;
    _stallRecoveryCount = 0;
  }

  void _markPositionAdvanced(
    Duration position,
    DateTime now, {
    bool resetRecoveryCount = true,
  }) {
    _lastObservedPosition = position;
    _lastPositionAdvancedAt = now;
    if (resetRecoveryCount) {
      _stallRecoveryCount = 0;
    }
  }

  void _checkPlaybackStall(DateTime now) {
    final value = playerValue;
    if (_isDisposed ||
        value == null ||
        !value.isInitialized ||
        value.hasError ||
        !value.isPlaying ||
        isDragging.value ||
        isProgressBarDragging.value ||
        _seekInProgress ||
        _playbackSession.recovering ||
        _playbackSession.restoring ||
        playerState.value != PlayerState.playing) {
      return;
    }

    final lastCheck = _lastStallCheckAt;
    if (lastCheck != null && now.difference(lastCheck) < _stallCheckInterval) {
      return;
    }
    _lastStallCheckAt = now;
    _playbackProgress.observe(value);
    final position = value.position;
    // 断点后的低时间戳不能触发 seek；只重新观察当前时间轴是否推进。
    if (_playbackProgress.hasDiscontinuity) {
      if (_lastPositionAdvancedAt == null ||
          (position - _lastObservedPosition).abs() >
              const Duration(milliseconds: 500)) {
        _markPositionAdvanced(position, now, resetRecoveryCount: false);
      } else if (now.difference(_lastPositionAdvancedAt!) >= _stallThreshold) {
        // 时间轴异常且确实停滞时让用户重试，不能向异常时间执行自动 seek。
        unawaited(_showRecoveryFailure());
      }
      return;
    }
    if (_lastPositionAdvancedAt == null ||
        position < _lastObservedPosition ||
        position > _lastObservedPosition + const Duration(milliseconds: 500)) {
      _markPositionAdvanced(position, now);
      return;
    }
    if (now.difference(_lastPositionAdvancedAt!) < _stallThreshold) return;

    errorMessage.value = '网络卡顿，正在尝试恢复播放';
    _showControlBar(restartAutoHide: false, fullUpdate: true);
    unawaited(_recoverFromPlaybackStall());
  }

  Future<void> _recoverFromPlaybackStall() async {
    final session = _playbackSession;
    final controller = vodController;
    if (controller == null || !session.beginRecovery()) return;
    final position = lastPosition;
    _stallRecoveryCount++;
    _stopPlaybackActivityTimers();
    try {
      if (_stallRecoveryCount > maxRetryCount) {
        throw StateError('播放卡顿恢复次数过多');
      }
      await resumePlaybackAt(controller, position, session);
      if (!_ownsPlayback(session, controller)) return;
      playerState.value = PlayerState.playing;
      _markPositionAdvanced(
        position,
        _playbackNow(),
        resetRecoveryCount: false,
      );
    } on PlaybackRecoveryCancelled {
      return;
    } catch (_) {
      if (_ownsPlayback(session, controller)) {
        // 释放同一会话的锁后，交由统一错误恢复；不再使用异常后的进度。
        session.recovering = false;
        _handlePlayerError();
      }
      return;
    } finally {
      // 旧任务不得解除新会话或后续错误恢复任务的锁。
      if (_ownsPlayback(session, controller) &&
          playerState.value == PlayerState.playing) {
        session.recovering = false;
        _startPlaybackActivityTimers();
      }
    }
  }

  void onEnterFullScreen() {
    _enterFullScreen(useDesktopSystemFullScreen: true);
  }

  void onEnterInAppFullScreen() {
    if (!_isDesktopPlatform) return;
    _enterFullScreen(useDesktopSystemFullScreen: false);
  }

  void _enterFullScreen({required bool useDesktopSystemFullScreen}) async {
    // 优化：使用状态检查代替原生调用，避免MethodChannel延迟
    if (pictureInPictureState.value == PictureInPictureState.active) {
      logger.w('画中画正在运行，无法操作Flutter播放器');
      ToastUtil.show('画中画正在运行中，请先退出画中画');
      return;
    }
    if (_isFullScreen) return;
    if (_isFullScreenTransitioning) return;

    // 取消所有定时器，避免状态冲突
    timer?.cancel();

    _isFullScreenTransitioning = true;

    try {
      if (_isDesktopPlatform) {
        if (useDesktopSystemFullScreen) {
          await _setDesktopWindowFullScreen(true);
        }
      } else if (app.isLargeScreenDevice) {
        await SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
        await SystemChrome.setEnabledSystemUIMode(
          SystemUiMode.manual,
          overlays: [],
        );
      } else if (GetPlatform.isMobile) {
        await SystemChrome.setPreferredOrientations(
          _mobileFullScreenOrientations(),
        );
        await SystemChrome.setEnabledSystemUIMode(
          SystemUiMode.manual,
          overlays: [],
        );
      }

      // 确保系统设置完成后再导航
      await Future.delayed(const Duration(milliseconds: 100));

      _isFullScreen = true;
      _isDesktopInAppFullScreen =
          _isDesktopPlatform && !useDesktopSystemFullScreen;
      _isDesktopSystemFullScreen =
          _isDesktopPlatform && useDesktopSystemFullScreen;
      // 重置控制栏状态，确保全屏时状态一致
      _isControlBarVisible = true;
      _isLockVisible = true;
      update();
      _isFullScreenTransitioning = false;

      await Navigator.push(
        Get.context!,
        MaterialPageRoute(
          builder: (ctx) {
            return PlayerWidgetFullPage();
          },
        ),
      );

      // 全屏退出后重新设置控制栏状态
      if (_isDesktopSystemFullScreen) {
        await _setDesktopWindowFullScreen(false);
      }
      _isDesktopInAppFullScreen = false;
      _isDesktopSystemFullScreen = false;
      _showControlBar(restartAutoHide: true, fullUpdate: true);
    } finally {
      _isFullScreenTransitioning = false;
    }
  }

  Future<void> onExitFullScreen({bool stopPip = true}) async {
    if (!_isFullScreen) return;
    if (_isFullScreenTransitioning) return;

    // 取消所有定时器
    timer?.cancel();

    final shouldExitDesktopSystemFullScreen = _isDesktopSystemFullScreen;

    _isFullScreenTransitioning = true;
    _isFullScreen = false;
    _isDesktopInAppFullScreen = false;
    _isDesktopSystemFullScreen = false;
    // 重置控制栏状态
    _isControlBarVisible = true;
    _isLockVisible = true;
    update();

    try {
      if (_isDesktopPlatform) {
        if (shouldExitDesktopSystemFullScreen) {
          await _setDesktopWindowFullScreen(false);
        }
      } else if (app.isLargeScreenDevice) {
        await SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
        await SystemChrome.setEnabledSystemUIMode(
          SystemUiMode.manual,
          overlays: [SystemUiOverlay.top, SystemUiOverlay.bottom],
        );
      } else if (GetPlatform.isMobile) {
        await SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
        ]);
        await SystemChrome.setEnabledSystemUIMode(
          SystemUiMode.manual,
          overlays: [SystemUiOverlay.top, SystemUiOverlay.bottom],
        );
      }

      // 重置所有弹窗状态
      isShowFillMode.value = false;
      isShowEpisode.value = false;
      isShowSpeed.value = false;
      isShowSkipSettings.value = false;

      // 进入 PiP 的退出全屏只恢复路由/方向，不能取消刚创建的请求。
      if (stopPip) await stopPictureInPicture();
      // 确保系统设置完成后再返回
      await Future.delayed(const Duration(milliseconds: 100));

      Get.back();

      _showControlBar(fullUpdate: true);
      _showControlBarAfterRouteSettled();
    } finally {
      _isFullScreenTransitioning = false;
    }
  }

  void back() {
    if (_isFullScreen) {
      onExitFullScreen();
    } else {
      Get.back();
    }
  }

  void onTapLock() {
    isLock = !isLock;
    timer?.cancel();
    _isControlBarVisible = !isLock;
    delayHiddenControlBar();
    update();
  }

  Future<void> captureScreenshot() async {
    if (_isDisposed || _isTakingScreenshot) return;

    final pipState = pictureInPictureState.value;
    if (pipState == PictureInPictureState.starting ||
        pipState == PictureInPictureState.active ||
        pipState == PictureInPictureState.stopping) {
      await _screenshotToast('请退出画中画后再截图');
      return;
    }

    final activeController = vodController;
    if (playerState.value == PlayerState.loading ||
        activeController == null ||
        !activeController.value.isInitialized) {
      await _screenshotToast('播放器暂不可截图，请稍后重试');
      return;
    }

    final requestToken = ++_screenshotRequestToken;
    _isTakingScreenshot = true;
    update(['sideControls']);

    try {
      final result = await _screenshotService.captureAndSave(
        playerType: _playerTypeProvider(),
        controller: activeController,
      );
      final canPublishResult =
          !_isDisposed &&
          requestToken == _screenshotRequestToken &&
          identical(vodController, activeController);
      if (!canPublishResult) return;

      await _showScreenshotResult(result);
    } finally {
      if (!_isDisposed && requestToken == _screenshotRequestToken) {
        _isTakingScreenshot = false;
        update(['sideControls']);
      }
    }
  }

  Future<void> _showScreenshotResult(PlayerScreenshotResult result) async {
    switch (result.status) {
      case PlayerScreenshotStatus.savedToGallery:
        await _screenshotToast('截图已保存到相册');
        return;
      case PlayerScreenshotStatus.savedToFile:
        await _screenshotToast('截图已保存到：${result.savedPath}');
        return;
      case PlayerScreenshotStatus.unsupportedBackend:
        await _screenshotToast('当前播放器暂不支持截图，请在设置中切换为 FVP 播放器');
        return;
      case PlayerScreenshotStatus.unavailable:
        await _screenshotToast('播放器暂不可截图，请稍后重试');
        return;
      case PlayerScreenshotStatus.permissionDenied:
        await _screenshotToast('需要相册权限才能保存截图');
        return;
      case PlayerScreenshotStatus.captureFailed:
        logger.w('播放器截图取帧失败');
        await _screenshotToast('截图失败，请稍后重试');
        return;
      case PlayerScreenshotStatus.encodingFailed:
      case PlayerScreenshotStatus.saveFailed:
        logger.w('播放器截图保存失败: ${result.status.name}');
        await _screenshotToast('截图保存失败，请稍后重试');
        return;
    }
  }

  void _invalidateScreenshotRequest({bool updateUi = true}) {
    _screenshotRequestToken++;
    if (!_isTakingScreenshot) return;
    _isTakingScreenshot = false;
    if (updateUi && !_isDisposed) {
      update(['sideControls']);
    }
  }

  /// 控制手势
  void onTap() {
    if (playerValue == null) return;
    _isLockVisible = !_isLockVisible;

    if (playerValue!.isPlaying || !_isControlBarVisible) {
      _isControlBarVisible = !_isControlBarVisible;
      if (_isControlBarVisible) {
        // 全屏时不启动自动隐藏定时器
        if (!_isFullScreen) {
          delayHiddenControlBar();
        }
      } else {
        timer?.cancel();
      }
    }
    update(['topBar', 'bottomBar', 'sideControls']);
  }

  void revealControlBarFromPointer() {
    if (!(Platform.isWindows || Platform.isLinux || Platform.isMacOS)) return;
    if (playerValue == null || isLock) return;

    _showControlBar(restartAutoHide: true);
  }

  void _showControlBar({
    bool restartAutoHide = false,
    bool fullUpdate = false,
  }) {
    final shouldUpdate = !_isControlBarVisible || !_isLockVisible;
    timer?.cancel();
    _isControlBarVisible = true;
    _isLockVisible = true;

    if (shouldUpdate || fullUpdate) {
      if (fullUpdate) {
        update();
      } else {
        update(['topBar', 'bottomBar', 'sideControls']);
      }
    }

    if (restartAutoHide && !_isFullScreen && playerValue?.isPlaying == true) {
      delayHiddenControlBar();
    }
  }

  void _showControlBarAfterRouteSettled() {
    Future.delayed(const Duration(milliseconds: 200), () {
      if (_isDisposed || _isFullScreen) return;
      _showControlBar(restartAutoHide: true, fullUpdate: true);
    });
  }

  Future<void> _setDesktopWindowFullScreen(bool enabled) async {
    if (!_isDesktopPlatform) return;

    try {
      await windowManager.setFullScreen(enabled);
    } catch (e) {
      logger.w('切换桌面端窗口全屏失败: $e');
    }
  }

  void delayHiddenControlBar() {
    if (playerValue == null) return;
    // 全屏时不自动隐藏控制栏，避免闪烁
    if (_isFullScreen) return;

    // 取消之前的定时器
    timer?.cancel();

    if (_isControlBarVisible && playerValue!.isPlaying) {
      timer = Timer(const Duration(seconds: 5), () {
        // 如果正在交互（拖动进度条或屏幕滑动），不隐藏控制栏
        if (isDragging.value || isProgressBarDragging.value) {
          // 重新启动定时器
          delayHiddenControlBar();
          return;
        }
        // 再次检查是否全屏，避免全屏时隐藏控制栏
        if (!_isFullScreen) {
          _isControlBarVisible = false;
          _isLockVisible = false;
          update();
        }
      });
    }
  }

  void onDoubleTap() {
    if (playerValue == null) return;
    if (isLock) return;
    playerValue!.isPlaying ? pause() : play();
    update();
  }

  void seekToDeltaPosition(Offset delta) {
    if (playerValue == null) return;
    BuildContext context = Get.overlayContext!;
    final RenderBox box = context.findRenderObject()! as RenderBox;
    final deltaRatio = box.size.width <= 0 ? 0.0 : delta.dx / box.size.width;
    final Duration deltaPosition = playerValue!.duration * deltaRatio * 0.5;
    curPosition += deltaPosition;
    if (curPosition < const Duration()) {
      curPosition = const Duration();
    } else if (curPosition > playerValue!.duration) {
      curPosition = playerValue!.duration;
    }
    _showSeekPreview(curPosition, autoHide: false);
    _showControlBar(fullUpdate: true);
    update();
  }

  Duration _clampSeekPosition(Duration position) {
    final duration = playerValue?.duration ?? Duration.zero;
    if (position < Duration.zero) return Duration.zero;
    if (duration <= Duration.zero) return Duration.zero;
    if (position > duration) return duration;
    return position;
  }

  void _showSeekPreview(Duration position, {bool autoHide = true}) {
    final safePosition = _clampSeekPosition(position);
    curPosition = safePosition;
    progressBarPreviewPosition.value = safePosition;
    isSeekPreviewVisible.value = true;
    _isControlBarVisible = true;
    _seekPreviewHideTimer?.cancel();

    if (autoHide) {
      _seekPreviewHideTimer = Timer(const Duration(milliseconds: 850), () {
        isSeekPreviewVisible.value = false;
        if (!isDragging.value && !isProgressBarDragging.value) {
          progressBarPreviewPosition.value = null;
        }
        if (playerValue?.isPlaying == true) {
          delayHiddenControlBar();
        }
      });
    }
  }

  Duration _progressBarPositionFromPercent(double percent) {
    final value = playerValue;
    if (value == null || !value.isInitialized) return Duration.zero;

    final safePercent = percent.clamp(0.0, 1.0).toDouble();
    return Duration(
      milliseconds: (value.duration.inMilliseconds * safePercent).round(),
    );
  }

  void beginProgressBarSeek(double percent) {
    if (playerValue == null || isLock || isLive) return;
    if (!playerValue!.isInitialized) return;

    timer?.cancel();
    isProgressBarDragging.value = true;
    _isControlBarVisible = true;
    updateProgressBarSeek(percent);
  }

  void updateProgressBarSeek(double percent) {
    if (playerValue == null || isLock || isLive) return;
    if (!playerValue!.isInitialized) return;

    final position = _progressBarPositionFromPercent(percent);
    curPosition = position;
    progressBarPreviewPosition.value = position;
    _scheduleProgressBarSeek(position);
  }

  void endProgressBarSeek(double percent) {
    if (playerValue == null || isLock || isLive) return;
    if (!playerValue!.isInitialized) return;

    final position = _progressBarPositionFromPercent(percent);
    _finishProgressBarSeek(position);
  }

  void finishProgressBarSeek() {
    if (playerValue == null || isLock || isLive) return;
    if (!playerValue!.isInitialized) return;

    final position = progressBarPreviewPosition.value ?? playerValue!.position;
    _finishProgressBarSeek(position);
  }

  void _finishProgressBarSeek(Duration position) {
    curPosition = position;
    progressBarPreviewPosition.value = position;
    _scheduleProgressBarSeek(position, force: true);

    Future.delayed(const Duration(milliseconds: 220), () {
      progressBarPreviewPosition.value = null;
      isProgressBarDragging.value = false;
      if (playerValue?.isPlaying == true) {
        delayHiddenControlBar();
      }
    });
  }

  void cancelProgressBarSeek() {
    _progressBarSeekThrottleTimer?.cancel();
    _progressBarSeekThrottleTimer = null;
    _pendingProgressBarSeekPosition = null;
    progressBarPreviewPosition.value = null;
    isProgressBarDragging.value = false;
  }

  void _scheduleProgressBarSeek(Duration position, {bool force = false}) {
    if (force) {
      _progressBarSeekThrottleTimer?.cancel();
      _progressBarSeekThrottleTimer = null;
      _pendingProgressBarSeekPosition = null;
      unawaited(_commitProgressBarSeek(position));
      return;
    }

    final now = DateTime.now();
    final lastSeekAt = _lastProgressBarSeekAt;
    if (lastSeekAt == null ||
        now.difference(lastSeekAt) >= _progressBarSeekInterval) {
      unawaited(_commitProgressBarSeek(position));
      return;
    }

    _pendingProgressBarSeekPosition = position;
    if (_progressBarSeekThrottleTimer != null) return;

    final waitTime = _progressBarSeekInterval - now.difference(lastSeekAt);
    _progressBarSeekThrottleTimer = Timer(waitTime, () {
      _progressBarSeekThrottleTimer = null;
      final pendingPosition = _pendingProgressBarSeekPosition;
      _pendingProgressBarSeekPosition = null;
      if (pendingPosition != null) {
        unawaited(_commitProgressBarSeek(pendingPosition));
      }
    });
  }

  /// 应用主动定位（拖动、快退、片头和系统媒体控制）建立新的可信基准。
  Future<bool> seekPlayback(Duration position, {bool resume = false}) async {
    final controller = vodController;
    final session = _playbackSession;
    if (_isDisposed ||
        controller == null ||
        !controller.value.isInitialized ||
        session.restoring ||
        session.recovering ||
        playerState.value == PlayerState.loading ||
        playerState.value == PlayerState.error) {
      return false;
    }
    final request = ++_seekRequestToken;
    final target = _clampSeekPosition(position);
    final previous = lastPosition;
    _seekInProgress = true;
    try {
      await session.wait(
        controller.seekTo(target).timeout(const Duration(seconds: 5)),
      );
      if (!_ownsPlayback(session, controller) || request != _seekRequestToken) {
        return false;
      }
      _playbackProgress.acceptSeek(target);
      _playbackProgress.observe(controller.value);
      syncDanmakuToPosition(target);
      _markPositionAdvanced(target, _playbackNow());
      _seekInProgress = false;
      videoStateListener();
      if (!_ownsPlayback(session, controller)) return false;
      if (resume) await play();
      return _ownsPlayback(session, controller) && request == _seekRequestToken;
    } on PlaybackRecoveryCancelled {
      return false;
    } catch (_) {
      if (_ownsPlayback(session, controller) && request == _seekRequestToken) {
        _playbackProgress.acceptSeek(previous);
        _handlePlayerError();
      }
      return false;
    } finally {
      if (_ownsPlayback(session, controller) && request == _seekRequestToken) {
        _seekInProgress = false;
      }
    }
  }

  Future<void> _commitProgressBarSeek(Duration position) async {
    if (isLive) return;
    _lastProgressBarSeekAt = DateTime.now();
    await seekPlayback(position);
  }

  void onHorizontalDragStart(DragStartDetails details) {
    if (playerValue == null) return;
    if (isLock || isLive) return;
    if (!playerValue!.isInitialized) {
      return;
    }
    if (playerValue!.isPlaying) {
      pause();
    }
    isDragging.value = true;
    curPosition = playerValue!.position;
    _showSeekPreview(curPosition, autoHide: false);
    _showControlBar(fullUpdate: true);
  }

  void onHorizontalDragUpdate(DragUpdateDetails details) {
    if (playerValue == null) return;
    if (isLock || isLive) return;
    if (!playerValue!.isInitialized) {
      return;
    }
    seekToDeltaPosition(details.delta);
  }

  void onHorizontalDragEnd(DragEndDetails details) {
    if (playerValue == null) return;
    if (isLock || isLive) return;
    isDragging.value = false;
    isSeekPreviewVisible.value = false;
    _seekPreviewHideTimer?.cancel();
    if (playerValue!.position != playerValue!.duration) {
      unawaited(seekPlayback(curPosition, resume: true));
      progressBarPreviewPosition.value = null;
    } else {
      progressBarPreviewPosition.value = null;
    }
  }

  void onSeekBeforeSeconds() {
    if (playerValue == null) return;
    if (isLock || isLive) return;
    timer?.cancel();
    _isControlBarVisible = true;
    _showSeekPreview(playerValue!.position - Duration(seconds: 15));
    unawaited(seekPlayback(curPosition, resume: true));
  }

  void onSeekAfterSeconds() {
    if (playerValue == null) return;
    if (isLock || isLive) return;
    timer?.cancel();
    _isControlBarVisible = true;
    var targetPosition = playerValue!.position + Duration(seconds: 15);
    if (targetPosition.inSeconds >= playerValue!.duration.inSeconds) {
      targetPosition = playerValue!.duration - Duration(seconds: 5);
    }
    _showSeekPreview(targetPosition);
    unawaited(seekPlayback(curPosition, resume: true));
  }

  void onVerticalDragStart(DragStartDetails details) {
    if (!GetPlatform.isMobile || isLock) return;
    final screenWidth = Get.width;
    isAdjustBrightness.value = details.globalPosition.dx < screenWidth / 2;
    _verticalDragAccumulatedDelta = 0.0;
    _verticalDragStartBrightness = brightnessProgress.value
        .clamp(0.0, 1.0)
        .toDouble();
    _verticalDragStartVolume = volumeProgress.value.clamp(0.0, 1.0).toDouble();
    final gestureToken = ++_brightnessVolumeGestureToken;
    unawaited(_syncVerticalDragStartProgress(gestureToken));
    isShowBrightnessVolume.value = true;
  }

  /// 手势开始时同步一次平台真实值，后续更新只基于起始值累计，避免每帧读平台通道。
  Future<void> _syncVerticalDragStartProgress(int gestureToken) async {
    if (isAdjustBrightness.value) {
      final brightness = await _getCurrentBrightnessProgress();
      if (_isDisposed || gestureToken != _brightnessVolumeGestureToken) return;
      _verticalDragStartBrightness = brightness;
      brightnessProgress.value = brightness;
      return;
    }

    try {
      final volume = await VolumeController.instance.getVolume();
      if (_isDisposed || gestureToken != _brightnessVolumeGestureToken) return;
      _verticalDragStartVolume = volume.clamp(0.0, 1.0).toDouble();
      volumeProgress.value = _verticalDragStartVolume;
    } catch (e) {
      logger.w('同步系统音量失败: $e');
    }
  }

  void onVerticalDragUpdate(DragUpdateDetails details) async {
    if (!GetPlatform.isMobile || isLock) return;
    if (playerValue == null) return;
    // 计算拖动距离相对于屏幕高度的比例
    final delta = -details.delta.dy / Get.height;
    _verticalDragAccumulatedDelta += delta;

    if (isAdjustBrightness.value) {
      // 调整亮度
      await setSystemBrightness(
        _verticalDragStartBrightness + _verticalDragAccumulatedDelta,
      );
    } else {
      // 调整系统音量
      await setSystemVolume(
        _verticalDragStartVolume + _verticalDragAccumulatedDelta,
      );
    }
  }

  void onVerticalDragEnd(DragEndDetails details) {
    if (!GetPlatform.isMobile || isLock) return;
    _brightnessVolumeGestureToken++;
    isShowBrightnessVolume.value = false;
  }

  /// 设置系统音量，供移动端手势和桌面端滑块共用。
  Future<void> setSystemVolume(double value) async {
    final volume = value.clamp(0.0, 1.0).toDouble();

    try {
      final volumeController = VolumeController.instance;
      volumeController.showSystemUI = false;
      await volumeController.setVolume(volume);
      volumeProgress.value = volume;
    } catch (e) {
      logger.w('设置系统音量失败: $e');
    }
  }

  /// 设置屏幕亮度，系统亮度不可用时回退到应用亮度。
  Future<void> setSystemBrightness(double value) async {
    if (_isDisposed) return;

    final brightness = value.clamp(0.0, 1.0).toDouble();
    final screenBrightness = ScreenBrightness.instance;

    try {
      bool canChangeSystemBrightness = false;
      try {
        canChangeSystemBrightness =
            await screenBrightness.canChangeSystemBrightness;
      } catch (e) {
        logger.w('检查系统亮度权限失败，改用应用亮度: $e');
      }

      if (_isDisposed) return;

      if (canChangeSystemBrightness) {
        try {
          await screenBrightness.setSystemScreenBrightness(brightness);
          if (_isDisposed) return;
          brightnessProgress.value = brightness;
          return;
        } catch (e) {
          logger.w('设置系统亮度失败，改用应用亮度: $e');
        }
      }

      if (_isDisposed) return;
      await screenBrightness.setApplicationScreenBrightness(brightness);
      if (_isDisposed) {
        await screenBrightness.resetApplicationScreenBrightness();
        return;
      }
      _didOverrideApplicationBrightness = true;
      brightnessProgress.value = brightness;
    } catch (e) {
      logger.w('设置屏幕亮度失败: $e');
    }
  }

  void updateLongPressGestureArea(Size size) {
    const lockZoneHeight = 96.0;
    _longPressLockZoneTop = size.height > lockZoneHeight
        ? size.height - lockZoneHeight
        : 0;
  }

  String get _longPressBoostSpeedText {
    final speed = AppConstants.longPressBoostSpeed;
    return speed == speed.roundToDouble()
        ? speed.toInt().toString()
        : speed.toString();
  }

  bool _isInLongPressSpeedLockZone(Offset localPosition) {
    return localPosition.dy >= _longPressLockZoneTop;
  }

  void _hideControlsForLongPressSpeed() {
    timer?.cancel();
    _isControlBarVisible = false;
    _isLockVisible = false;
    isShowSpeed.value = false;
    isShowFillMode.value = false;
    isShowEpisode.value = false;
    isShowSkipSettings.value = false;
    update(['topBar', 'bottomBar', 'sideControls']);
  }

  void _updateLongPressSpeedHint(bool isInLockZone) {
    if (isLongPressSpeedLocked.value) {
      longPressSpeedHintText.value = isInLockZone ? '松手解除倍速播放' : '下滑松手解除倍速';
    } else {
      longPressSpeedHintText.value = isInLockZone
          ? '松手锁定倍速播放'
          : '下滑松手锁定$_longPressBoostSpeedText倍速';
    }
  }

  void _showLongPressSpeedHint(bool isInLockZone) {
    _updateLongPressSpeedHint(isInLockZone);
    isShowLongPressSpeedHint.value = true;
  }

  void _hideLongPressSpeedHint() {
    isShowLongPressSpeedHint.value = false;
    longPressSpeedHintText.value = '';
  }

  void onLongPressStart(LongPressStartDetails details) {
    if (isLock || isLive) return;
    _hideControlsForLongPressSpeed();
    _shouldToggleLongPressSpeedLock = _isInLongPressSpeedLockZone(
      details.localPosition,
    );
    _didTriggerCurrentLockZoneHaptic = false;
    _showLongPressSpeedHint(_shouldToggleLongPressSpeedLock);
    if (!isLongPressSpeedLocked.value) {
      _speedBeforeLongPressIndex = curSpeedIndex.value;
    }
    _isLongPressBoostActive = false;
    _longPressBoostTimer?.cancel();
    _longPressBoostTimer = Timer(
      Duration(milliseconds: AppConstants.longPressBoostThresholdMs),
      () {
        HapticFeedback.heavyImpact();
        _isLongPressBoostActive = true;
        _applyLongPressBoostSpeed();
        update();
      },
    );
  }

  void onLongPressMoveUpdate(LongPressMoveUpdateDetails details) {
    if (isLock || isLive) return;
    final isInLockZone = _isInLongPressSpeedLockZone(details.localPosition);
    if (isInLockZone && !_shouldToggleLongPressSpeedLock) {
      HapticFeedback.mediumImpact();
      _didTriggerCurrentLockZoneHaptic = true;
    } else if (!isInLockZone) {
      _didTriggerCurrentLockZoneHaptic = false;
    }
    _shouldToggleLongPressSpeedLock = isInLockZone;
    _updateLongPressSpeedHint(isInLockZone);
  }

  void onLongPressEnd(LongPressEndDetails details) {
    if (isLock || isLive) return;
    _longPressBoostTimer?.cancel();
    _hideLongPressSpeedHint();
    _shouldToggleLongPressSpeedLock = _isInLongPressSpeedLockZone(
      details.localPosition,
    );

    if (_shouldToggleLongPressSpeedLock) {
      if (isLongPressSpeedLocked.value) {
        isLongPressSpeedLocked.value = false;
        _applySpeed(_speedBeforeLongPressIndex);
      } else {
        isLongPressSpeedLocked.value = true;
        _isLongPressBoostActive = true;
        _applyLongPressBoostSpeed();
      }
      if (!_didTriggerCurrentLockZoneHaptic) {
        HapticFeedback.mediumImpact();
      }
    } else if (!isLongPressSpeedLocked.value && _isLongPressBoostActive) {
      _applySpeed(_speedBeforeLongPressIndex);
    }

    _isLongPressBoostActive = false;
    _shouldToggleLongPressSpeedLock = false;
    _didTriggerCurrentLockZoneHaptic = false;
  }

  void onLongPressCancel() {
    if (isLock || isLive) return;
    _longPressBoostTimer?.cancel();
    _hideLongPressSpeedHint();
    if (!isLongPressSpeedLocked.value && _isLongPressBoostActive) {
      _applySpeed(_speedBeforeLongPressIndex);
    }
    _isLongPressBoostActive = false;
    _shouldToggleLongPressSpeedLock = false;
    _didTriggerCurrentLockZoneHaptic = false;
  }

  void onLongPress() {
    if (isLock || isLive) return;
  }

  /// 打开网页播放
  Future<void> openWebPage() async {
    pause();

    // 网页解析站需要影视站的原始剧集地址；curPlayUrlForShotScreen
    // 可能已是本地文件或应用内解析后的直链，不能传给网页解析器。
    String curUrl = curPlayUrlForWebPlayer;
    if (curUrl.isBlank) return;

    if (webParseUrl.isNotEmpty) {
      curUrl = '$webParseUrl$curUrl';
    }

    Get.toNamed(Routes.SUPER_WEBVIEW, arguments: curUrl);
  }

  /// 打开统一投屏弹窗。
  Future<void> startDLNAProjection() async {
    if (sleepTimer.isActive) {
      await cancelSleepTimer();
      ToastUtil.show('投屏暂不支持定时关闭，已取消本地定时');
    }
    final url = curPlayUrlForShotScreen;
    final dlnaController = Get.isRegistered<DLNAController>()
        ? Get.find<DLNAController>()
        : Get.put(DLNAController());
    await dlnaController.open(
      media: CastMediaRequest(
        url: url,
        title: movieEntity.vodName ?? '正在播放',
        mimeType: CastMediaRequest.inferMimeType(url),
        isLive: false,
        headers: VideoRequestHeaders.forCasting(url),
        startPosition: toSourcePosition(playerValue?.position ?? Duration.zero),
      ),
      pauseLocal: pause,
      resumeLocal: play,
      isSystemPlayer: app.playerType.value == AppConstants.playerTypeStandard,
      switchToSystemPlayer: () async {
        final context = AirPlayPlaybackContext<int>(
          mediaUrl: url,
          selection: curEpisodeIndex.value,
          position: toSourcePosition(playerValue?.position ?? Duration.zero),
        );
        await const AirPlaySwitchCoordinator().switchAndRestore(
          context: context,
          pauseCurrentPlayback: pause,
          switchBackend: () async {
            app.playerType.value = AppConstants.playerTypeStandard;
            await app.storage.write(
              AppConstants.playerTypeKey,
              AppConstants.playerTypeStandard,
            );
            app.switchPlayer();
          },
          restore: (snapshot) => playChange(
            index: snapshot.selection,
            position: snapshot.position,
          ),
        );
      },
    );
  }

  // 添加错误处理方法
  void _handlePlayerError() {
    final session = _playbackSession;
    if (_isDisposed ||
        playerState.value == PlayerState.error ||
        !session.beginRecovery()) {
      return;
    }
    _stopPlaybackActivityTimers();
    playerState.value = PlayerState.loading;
    String errorMsg =
        playerValue?.errorDescription ?? AppConstants.playerLoadFailed;

    // 根据错误类型提供更友好的提示
    if (errorMsg.contains('timeout') || errorMsg.contains('超时')) {
      errorMsg = AppConstants.playerTimeout;
    } else if (errorMsg.contains('format') || errorMsg.contains('格式')) {
      errorMsg = AppConstants.playerFormatNotSupported;
    } else if (errorMsg.contains('decode') || errorMsg.contains('解码')) {
      errorMsg = AppConstants.playerDecodeError;
    } else if (errorMsg.contains('network') || errorMsg.contains('网络')) {
      errorMsg = AppConstants.playerNetworkError;
    }

    errorMessage.value = errorMsg;
    final now = DateTime.now();
    errorTimestamps.add(now);
    errorTimestamps = errorTimestamps
        .where(
          (t) =>
              now.difference(t).inSeconds <=
              AppConstants.failoverErrorWindowSeconds,
        )
        .toList();

    final canFailover =
        _isVipAutoFailoverEnabled && sourceEpisodeMatrix.length > 1;
    final isCooldownOk =
        lastFailoverAt == null ||
        now.difference(lastFailoverAt!).inSeconds >=
            AppConstants.failoverCooldownSeconds;

    if (canFailover &&
        isCooldownOk &&
        errorTimestamps.length >= AppConstants.maxErrorsBeforeFailover) {
      if (attemptFailover(reason: errorMsg)) return;
    }

    if (_retryCount < maxRetryCount) {
      _retryCount++;
      unawaited(_retryPlayback(session));
    } else {
      session.recovering = false;
      playerState.value = PlayerState.error;
      onExitFullScreen();
      update();
    }
  }

  bool attemptFailover({String? reason}) {
    if (!_isVipAutoFailoverEnabled) {
      return false;
    }
    if (sourceMovieList.isEmpty || sourceEpisodeMatrix.isEmpty) {
      return false;
    }

    final next = _resolveNextFailoverSourceIndex();
    if (next == null) {
      return false;
    }

    final currentName = episodes.isNotEmpty
        ? episodes[curEpisodeIndex.value.clamp(0, episodes.length - 1)].name
        : '';
    final targetList = sourceEpisodeMatrix[next];
    if (targetList.isEmpty) {
      return false;
    }
    final mappedIndex = resolveFailoverEpisodeIndex(
      targetEpisodes: targetList,
      currentEpisodeName: currentName,
      currentIndex: curEpisodeIndex.value,
    );
    curSourceIndex = next;
    final targetMovie = sourceMovieList[next];
    final failedMovie = movieEntity;
    movieEntity = targetMovie;
    episodes = targetList;
    name = targetMovie.vodName ?? '';
    if (targetMovie.jxUrl.isNotEmpty) {
      webParseUrl = targetMovie.jxUrl;
    }
    lastFailoverAt = DateTime.now();
    errorTimestamps.clear();
    _retryCount = 0;
    if (Get.isRegistered<VideoDetailController>()) {
      final videoDetailController = Get.find<VideoDetailController>();
      videoDetailController.multiSourceController.markSourcePlaybackFailure(
        failedMovie,
        autoSkipped: true,
      );
      videoDetailController.multiSourceController.markSourcePlaybackHealthy(
        targetMovie,
      );
      videoDetailController.syncFailoverSource(targetMovie, mappedIndex);
    }
    playChange(index: mappedIndex, position: historyPosition);
    final sourceName = targetMovie.sourceName.isEmpty
        ? '备用播放源'
        : targetMovie.sourceName;
    ToastUtil.show(buildFailoverToast(sourceName: sourceName, reason: reason));
    return true;
  }

  bool get _isVipAutoFailoverEnabled {
    try {
      return app.isVipUser.value;
    } catch (_) {
      return false;
    }
  }

  @visibleForTesting
  bool get isVipAutoFailoverEnabledForTesting => _isVipAutoFailoverEnabled;

  @visibleForTesting
  String buildFailoverToast({required String sourceName, String? reason}) {
    final issue = formatPlaybackIssueReason(reason);
    if (issue.isEmpty) {
      return '当前源暂时播放不了，已自动切换到 $sourceName';
    }
    return '$issue，已自动切换到 $sourceName';
  }

  @visibleForTesting
  String formatPlaybackIssueReason(String? reason) {
    final text = reason?.trim();
    if (text == null || text.isEmpty) {
      return '';
    }

    final lowerText = text.toLowerCase();
    if (text.contains('网页播放地址') ||
        lowerText.contains('.html') ||
        lowerText.contains('html')) {
      return '当前源是网页播放地址';
    }
    if (text.contains('播放地址切换失败') ||
        text.contains('当前源加载失败') ||
        text.contains('加载失败') ||
        text.contains('初始化') ||
        lowerText.contains('failed') ||
        lowerText.contains('error')) {
      return '当前源暂时播放不了';
    }
    if (text.contains('超时') || lowerText.contains('timeout')) {
      return '当前源响应超时';
    }
    if (text.contains('网络') || lowerText.contains('network')) {
      return '当前网络连接不稳定';
    }
    if (text.contains('格式') || lowerText.contains('format')) {
      return '当前源的视频格式不兼容';
    }
    if (text.contains('解码') || lowerText.contains('decode')) {
      return '当前源解码失败';
    }
    if (text.contains('不支持')) {
      return text.length > 28 ? '当前源暂时播放不了' : text;
    }

    return text.length > 28 ? '当前源暂时播放不了' : text;
  }

  int? _resolveNextFailoverSourceIndex() {
    if (sourceEpisodeMatrix.length <= 1) {
      return null;
    }

    for (var offset = 1; offset < sourceEpisodeMatrix.length; offset++) {
      final next = (curSourceIndex + offset) % sourceEpisodeMatrix.length;
      if (next == curSourceIndex) {
        continue;
      }
      if (sourceEpisodeMatrix[next].isNotEmpty &&
          !_isFailoverCandidateSkipped(sourceMovieList[next])) {
        return next;
      }
    }
    return null;
  }

  bool _isFailoverCandidateSkipped(MovieDetailEntity source) {
    if (!Get.isRegistered<VideoDetailController>()) {
      return false;
    }

    final videoDetailController = Get.find<VideoDetailController>();
    return videoDetailController.multiSourceController.isSourcePlaybackFailed(
      source,
    );
  }

  @visibleForTesting
  int resolveFailoverEpisodeIndex({
    required List<MovieEpisodeEntity> targetEpisodes,
    required String currentEpisodeName,
    required int currentIndex,
  }) {
    if (targetEpisodes.isEmpty) {
      return 0;
    }

    final mappedIndex = targetEpisodes.indexWhere(
      (episode) => episode.name == currentEpisodeName,
    );
    if (mappedIndex != -1) {
      return mappedIndex;
    }

    return currentIndex.clamp(0, targetEpisodes.length - 1);
  }

  // 添加重试播放方法
  Future<void> _retryPlayback(PlaybackRecoverySession session) async {
    final currentPosition = historyPosition;
    final episodeIndex = curEpisodeIndex.value;
    try {
      await session.wait(Future<void>.delayed(const Duration(seconds: 1)));
      if (_isDisposed || !identical(session, _playbackSession)) return;
      await playChange(
        index: episodeIndex,
        position: currentPosition,
        resetErrorRetry: false,
      );
    } on PlaybackRecoveryCancelled {
      // 切集、切源或退出已经使本次恢复失效。
    } catch (_) {
      if (!_isDisposed &&
          identical(session, _playbackSession) &&
          !session.isCancelled) {
        session.recovering = false;
        await _showRecoveryFailure();
      }
    }
  }

  // MARK: - 画中画相关方法

  /// 初始化画中画服务
  Future<void> _initializePictureInPicture() async {
    try {
      await _pipService.initialize();

      // 检查画中画支持
      final supported = await _pipService.isSupported();
      isPictureInPictureSupported.value = supported;

      if (supported) {
        // 监听画中画状态变化
        _pipStateSubscription = _pipService.stateStream.listen(
          _onPictureInPictureStateChanged,
        );

        // 监听播放状态变化
        _pipPlaybackSubscription = _pipService.playbackStream.listen(
          _onPlaybackStateChanged,
        );

        // 监听PiP UI模式变化（Android特有）
        _pipModeSubscription = _pipService.pipModeStream.listen(
          _onPipModeChanged,
        );

        logger.i('画中画服务初始化成功');
      } else {
        logger.w('设备不支持画中画功能');
      }
    } catch (e) {
      logger.e('画中画服务初始化失败: $e');
      isPictureInPictureSupported.value = false;
    }
  }

  /// PiP UI模式变化处理（Android特有）
  void _onPipModeChanged(bool isInPipMode) {
    logger.i('PiP UI模式变化: $isInPipMode');
    if (isInPipMode == false) {
      _exitFullScreenWithoutBack();
    }
    // 强制刷新UI
    update();
  }

  /// 进入全屏但不旋转屏幕（Android PiP 专用）
  Future<void> _enterFullScreenWithoutRotation() async {
    if (_isFullScreen) return;

    logger.i('[Android] 进入全屏模式（不旋转屏幕）');

    // 取消所有定时器
    timer?.cancel();

    _isFullScreen = true;
    _isControlBarVisible = true;
    _isLockVisible = true;

    // 隐藏系统UI（状态栏和导航栏）
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    update();
  }

  /// 退出全屏但不返回（Android PiP 退出专用）
  Future<void> _exitFullScreenWithoutBack() async {
    if (!_isFullScreen) return;
    logger.i('[Android] 退出全屏模式（不返回）');

    // 取消所有定时器
    timer?.cancel();

    _isFullScreen = false;
    _isControlBarVisible = true;
    _isLockVisible = true;

    // 恢复系统UI
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    await SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: [SystemUiOverlay.top, SystemUiOverlay.bottom],
    );

    // 重置所有弹窗状态
    isShowFillMode.value = false;
    isShowEpisode.value = false;
    isShowSpeed.value = false;
    isShowSkipSettings.value = false;

    // 重置画中画状态
    stopPictureInPicture();

    // 确保系统设置完成
    await Future.delayed(const Duration(milliseconds: 100));

    // 如果正在播放，重新启动控制栏隐藏定时器
    if (playerValue != null && playerValue!.isPlaying) {
      delayHiddenControlBar();
    }

    update();

    // 强制刷新整个页面（包括 VideoDetailView）
    Get.find<VideoDetailController>().update();
  }

  /// 启动画中画
  Future<void> startPictureInPicture() async {
    if (showPictureInPictureOverlay) return;
    if (_pipStartCompleter != null ||
        _isDisposed ||
        _isFullScreenTransitioning ||
        playerState.value == PlayerState.loading ||
        _playbackSession.restoring ||
        _playbackSession.recovering) {
      return;
    }

    logger.i('开始启动画中画...');
    logger.i('当前画中画状态: ${pictureInPictureState.value}');
    logger.i('是否全屏: $_isFullScreen');

    if (!isPictureInPictureSupported.value) {
      logger.w('设备不支持画中画功能');
      ToastUtil.show('设备不支持画中画功能');
      return;
    }

    // 优化：使用状态检查代替原生调用，避免MethodChannel延迟
    if (pictureInPictureState.value == PictureInPictureState.active) {
      logger.w('画中画已在运行，无法启动新的画中画');
      ToastUtil.show('画中画已在运行中');
      return;
    }

    if (pictureInPictureState.value != PictureInPictureState.none) {
      logger.w('画中画已处于活跃状态: ${pictureInPictureState.value}');
      if (pictureInPictureState.value == PictureInPictureState.active) {
        // 如果画中画已激活，则停止画中画
        await stopPictureInPicture();
      } else if (pictureInPictureState.value == PictureInPictureState.failed) {
        // 如果画中画状态是失败，则重置状态并继续
        logger.i('画中画状态为失败，重置状态后继续启动');
        pictureInPictureState.value = PictureInPictureState.none;
        _hidePictureInPictureOverlay();
        _lastPlaybackState = null;
      } else if (pictureInPictureState.value ==
          PictureInPictureState.starting) {
        return;
      }
    }

    final generation = _playChangeToken;
    final starting = _pipStartCompleter = Completer<void>();
    _pipGeneration = generation;
    final sourceController = vodController;
    var resumeAfterFailedStart = false;
    try {
      // 检查播放器状态
      if (vodController == null) {
        logger.e('播放器未初始化');
        ToastUtil.show('播放器未初始化');
        return;
      }

      // 判断是否为 Android 平台
      final isAndroid = Platform.isAndroid;

      if (isAndroid) {
        // Android 特殊处理：进入全屏但不旋转屏幕
        logger.i('[Android] 准备进入画中画，先进入全屏模式（不旋转屏幕）');

        if (!_isFullScreen) {
          // 进入全屏但不旋转屏幕
          await _enterFullScreenWithoutRotation();
        }

        // Android 直接启动画中画（不需要传递视频数据）
        final success = await _pipService.startPictureInPicture(
          PictureInPictureData(
            videoUrl: '', // Android 不需要
            currentTime: 0, // Android 不需要
            isPlaying: true, // Android 不需要
            playbackRate: 1.0, // Android 不需要
          ),
        );

        logger.i('[Android] 画中画启动结果: $success');

        if (!success) {
          logger.e('[Android] 画中画启动失败');
          ToastUtil.show('画中画启动失败');
          // 退出全屏但不返回
          if (_isFullScreen) {
            await _exitFullScreenWithoutBack();
          }
        }
        // Android 不需要暂停播放器，不需要显示黑屏
      } else {
        // iOS 处理：需要退出全屏、暂停播放器、同步进度
        logger.i('[iOS] 准备进入画中画');

        await onExitFullScreen(stopPip: false);
        if (_isDisposed ||
            generation != _playChangeToken ||
            _pipGeneration != generation) {
          return;
        }

        // 获取当前播放状态
        final currentTime =
            (vodController?.value.position.inMicroseconds ?? 0) / 1000000.0;
        final isPlaying = vodController?.value.isPlaying ?? false;
        final playbackRate = vodController?.value.playbackSpeed ?? 1.0;

        // 获取当前视频URL（使用解析后的真实地址）
        final prepared = _preparedPlayback;
        final videoUrl =
            prepared?.playbackUri.toString() ??
            await app
                .jsonParseWithUrl(curPlayUrlForWebPlayer, movieEntity.vodReurl)
                .timeout(
                  const Duration(seconds: 10),
                  onTimeout: () {
                    logger.w('URL解析超时，使用原始URL');
                    return curPlayUrlForWebPlayer; // 超时后使用原始URL
                  },
                );

        if (_isDisposed ||
            generation != _playChangeToken ||
            _pipGeneration != generation) {
          return;
        }

        if (videoUrl.isEmpty) {
          logger.e('[iOS] 视频地址为空');
          ToastUtil.show('视频地址无效');
          return;
        }

        // 检查URL类型
        if (videoUrl.contains('v.qq.com') ||
            videoUrl.contains('bilibili.com') ||
            videoUrl.contains('youtube.com') ||
            videoUrl.contains('http://') &&
                !videoUrl.contains('.mp4') &&
                !videoUrl.contains('.m3u8')) {
          logger.e('[iOS] 当前视频是网页链接，不支持画中画: $videoUrl');
          ToastUtil.show('当前视频源不支持画中画功能\n请选择支持画中画的视频源');
          return;
        }

        // 创建画中画数据
        final pipData = PictureInPictureData(
          videoUrl: videoUrl,
          currentTime: currentTime,
          isPlaying: isPlaying,
          playbackRate: playbackRate,
          additionalData: {
            'headers':
                prepared?.headers ?? VideoRequestHeaders.forUrl(videoUrl),
          },
        );

        logger.i('[iOS] 发送画中画启动请求...');

        // 原生需要先渲染首帧才能进入 PiP。先交出播放权，失败再恢复，
        // 避免准备过程中两边同时播放、进度漂移或叠音。
        _lastPlaybackState = null;
        pictureInPictureState.value = PictureInPictureState.starting;
        resumeAfterFailedStart = isPlaying;
        await sourceController?.pause();
        if (_isDisposed ||
            generation != _playChangeToken ||
            _pipGeneration != generation) {
          return;
        }
        _pipMediaLease = prepared?.retain();
        final success = await _pipService.startPictureInPicture(pipData);
        if (_isDisposed ||
            generation != _playChangeToken ||
            _pipGeneration != generation) {
          await _pipService.stopPictureInPicture();
          await _releasePipMedia();
          return;
        }

        logger.i('[iOS] 画中画启动结果: $success');

        if (success) {
          resumeAfterFailedStart = false;
          logger.i('[iOS] 画中画启动成功，Flutter播放器已暂停');
          // 注意：覆盖层会在状态变为active时显示
        } else {
          await _releasePipMedia();
          pictureInPictureState.value = PictureInPictureState.failed;
          _hidePictureInPictureOverlay();
          logger.e('[iOS] 画中画启动失败');
          ToastUtil.show('画中画启动失败，请稍后重试');
        }
      }
    } catch (e) {
      logger.e('启动画中画异常: $e');
      ToastUtil.show('画中画启动异常: $e');

      // 恢复全屏状态（如果是Android）
      if (Platform.isAndroid && _isFullScreen) {
        await _exitFullScreenWithoutBack();
      }
      await _releasePipMedia();
      if (!_isDisposed &&
          generation == _playChangeToken &&
          _pipGeneration == generation) {
        pictureInPictureState.value = PictureInPictureState.failed;
        _hidePictureInPictureOverlay();
      }
    } finally {
      if (resumeAfterFailedStart &&
          !_isDisposed &&
          generation == _playChangeToken &&
          _pipGeneration == generation &&
          identical(sourceController, vodController)) {
        try {
          await sourceController?.play();
        } catch (error) {
          logger.w('画中画失败后恢复播放失败: ${error.runtimeType}');
        }
      }
      if (!starting.isCompleted) starting.complete();
      if (identical(_pipStartCompleter, starting)) _pipStartCompleter = null;
    }
  }

  Future<void> _releasePipMedia() async {
    final lease = _pipMediaLease;
    _pipMediaLease = null;
    await lease?.release();
  }

  Future<void> _stopPipForMediaChange() async {
    // 连续切集共用停止任务；旧调用必须全部结束后才允许新会话继续。
    final stopping = _pipStopFuture;
    if (stopping != null) return stopping;
    final task = _stopPipForMediaChangeOnce();
    _pipStopFuture = task;
    try {
      await task;
    } finally {
      if (identical(_pipStopFuture, task)) _pipStopFuture = null;
    }
  }

  Future<void> _stopPipForMediaChangeOnce() async {
    final needsStop = _pipGeneration != null || _pipMediaLease != null;
    _suppressPipRestore = true;
    _pipGeneration = null;
    _lastPlaybackState = null;
    try {
      await _pipStartCompleter?.future;
      if (needsStop) {
        await _pipService.stopPictureInPicture();
        // iOS 的 stop 返回只代表请求已发出；先暂停并释放原生实例，
        // 再释放列表使用权或启动下一集，避免停止动画期间重叠播放。
        if (!Platform.isAndroid &&
            !await _pipService.cleanupPictureInPicture()) {
          throw StateError('画中画资源清理失败，请重试');
        }
      }
      await _releasePipMedia();
      pictureInPictureState.value = PictureInPictureState.none;
      _hidePictureInPictureOverlay();
    } finally {
      _suppressPipRestore = false;
    }
  }

  /// 停止画中画
  Future<void> stopPictureInPicture() async {
    // 定时到期或用户取消启动后，迟到失败也不能重新播放主播放器。
    final cancellingStart = _pipStartCompleter != null;
    if (cancellingStart) _pipGeneration = null;
    try {
      logger.i('发送停止画中画请求...');
      await _pipService.stopPictureInPicture();
      if (cancellingStart && !Platform.isAndroid) {
        await _pipService.cleanupPictureInPicture();
      }
      logger.i('画中画停止请求已发送');
    } catch (e) {
      logger.e('停止画中画异常: $e');
      // 如果停止失败，强制重置状态
      pictureInPictureState.value = PictureInPictureState.none;
      _hidePictureInPictureOverlay();
    } finally {
      if (cancellingStart && _pipGeneration == null) {
        await _releasePipMedia();
        if (!_isDisposed) {
          pictureInPictureState.value = PictureInPictureState.none;
          _hidePictureInPictureOverlay();
        }
      }
    }
  }

  /// 画中画状态变化回调
  void _onPictureInPictureStateChanged(PictureInPictureState state) {
    if (_isDisposed ||
        _suppressPipRestore ||
        _pipGeneration != _playChangeToken) {
      return;
    }
    pictureInPictureState.value = state;
    final isAndroid = Platform.isAndroid;
    logger.i('🎬 画中画状态变化: $state (平台: ${isAndroid ? "Android" : "iOS"})');

    switch (state) {
      case PictureInPictureState.none:
        unawaited(_releasePipMedia());
        // 画中画已关闭
        logger.i('🎬 画中画已关闭');

        if (isAndroid) {
          // Android: 只恢复系统UI，不退出全屏（避免触发返回）
          logger.i('[Android] 退出画中画，恢复系统UI');
          _exitFullScreenWithoutBack();
        } else {
          // iOS: 恢复Flutter播放器
          logger.i('[iOS] 画中画已关闭，准备恢复Flutter播放器');
          _restoreFlutterPlayer();
        }
        break;

      case PictureInPictureState.starting:
        // 画中画正在启动
        logger.i('🎬 画中画正在启动...');
        break;

      case PictureInPictureState.active:
        // 画中画已激活
        logger.i('🎬 画中画已激活');

        if (isAndroid) {
          // Android: 不显示覆盖层，播放器继续播放
          logger.i('[Android] 画中画已激活，播放器继续运行');
        } else {
          // iOS: 显示黑屏覆盖层
          logger.i('[iOS] 画中画已激活，显示覆盖层');
          _displayPictureInPictureOverlay();
        }
        break;

      case PictureInPictureState.stopping:
        // 画中画正在停止
        logger.i('🎬 画中画正在停止...');
        break;

      case PictureInPictureState.failed:
        unawaited(_releasePipMedia());
        // 画中画启动失败
        logger.e('❌ 画中画启动失败');

        if (isAndroid) {
          // Android: 退出全屏但不返回
          logger.i('[Android] 画中画启动失败，退出全屏');
          if (_isFullScreen) {
            _exitFullScreenWithoutBack();
          }
        } else {
          // iOS: 隐藏覆盖层
          _hidePictureInPictureOverlay();
        }

        // 启动方法统一提示失败，避免原生事件和返回值重复弹出提示。
        break;
    }
  }

  /// 播放状态变化回调（仅iOS使用）
  void _onPlaybackStateChanged(PictureInPicturePlaybackState playbackState) {
    if (_isDisposed ||
        _suppressPipRestore ||
        _pipGeneration != _playChangeToken) {
      return;
    }
    // Android 不需要同步播放状态（使用同一个播放器）
    if (Platform.isAndroid) {
      return;
    }

    logger.i(
      '[iOS] 画中画播放状态变化: ${playbackState.currentTime}s, 播放: ${playbackState.isPlaying}',
    );
    _lastPlaybackState = playbackState;
  }

  /// 恢复Flutter播放器
  void _restoreFlutterPlayer() {
    // 隐藏画中画覆盖层
    _hidePictureInPictureOverlay();
    logger.i('准备恢复Flutter播放器');

    // 同步播放状态
    if (_lastPlaybackState != null) {
      logger.i('找到保存的播放状态，开始同步');
      _syncPlaybackState(_lastPlaybackState!);
    } else {
      logger.w('没有找到保存的播放状态，使用当前播放器状态');
      // 如果没有保存的播放状态，使用当前播放器状态
      if (vodController != null) {
        final currentTime = vodController!.value.position.inSeconds.toDouble();
        final isPlaying = vodController!.value.isPlaying;
        final playbackRate = vodController!.value.playbackSpeed;

        logger.i('当前播放器状态: ${currentTime}s, 播放: $isPlaying, 倍速: $playbackRate');

        // 如果当前是暂停状态，则恢复播放
        if (!isPlaying) {
          vodController!.play();
          logger.i('Flutter播放器已恢复播放');
        }

        // 显示提示信息
        ToastUtil.show('画中画已关闭，播放器已恢复');
      }
    }
  }

  /// 同步播放状态
  Future<void> _syncPlaybackState(
    PictureInPicturePlaybackState playbackState,
  ) async {
    final session = _playbackSession;
    final controller = vodController;
    if (controller == null) return;
    final position = Duration(
      microseconds: (playbackState.currentTime * 1000000).round(),
    );
    if (!await seekPlayback(position) || !_ownsPlayback(session, controller)) {
      return;
    }
    if (playbackState.isPlaying) {
      await play();
    } else {
      await pause();
    }
  }

  /// 显示画中画覆盖层
  void _displayPictureInPictureOverlay() {
    // 显示画中画覆盖层，让Flutter播放器显示黑屏和提示信息
    _showPictureInPictureOverlay.value = true;
    update();
  }

  /// 隐藏画中画覆盖层
  void _hidePictureInPictureOverlay() {
    // 隐藏覆盖层，恢复正常播放界面
    _showPictureInPictureOverlay.value = false;
    update();
  }

  /// 清理画中画资源
  void _cleanupPictureInPicture() {
    _pipStateSubscription?.cancel();
    _pipPlaybackSubscription?.cancel();
    _pipModeSubscription?.cancel();
  }

  // ==================== 弹幕功能方法 ====================

  /// 初始化弹幕设置
  void _initDanmaku() {
    _danmakuCacheStorage = GetStorage('DanmakuCache');

    // 从存储加载弹幕开关状态（默认开启）
    final savedEnabled = app.storage.read(_danmakuEnabledKey);
    isDanmakuEnabled.value = savedEnabled ?? true;

    logger.i('弹幕初始化完成，开关状态: ${isDanmakuEnabled.value}');
  }

  /// 清理弹幕资源
  void _cleanupDanmaku() {
    _danmakuTimer?.cancel();
    _danmakuTimer = null;
    danmakuController = null;
    _danmakuItems.clear();
    _currentDanmakuIndex = 0;
    hasDanmakuData.value = false;
    logger.i('弹幕资源已清理');
  }

  /// 获取弹幕缓存键（使用弹幕接口和播放 URL 的 MD5 哈希）
  String _getDanmakuCacheKey({
    required String url,
    required String danmakuApiUrl,
  }) {
    final bytes = utf8.encode('$danmakuApiUrl\n$url');
    final digest = md5.convert(bytes);
    return 'danmaku_${_danmakuCacheVersion}_$digest';
  }

  String? buildDanmakuRequestUrl(String url) {
    return danmaku_request.buildDanmakuRequestUrl(
      danmakuApiUrl: movieEntity.danmakuApiUrl,
      videoUrl: url,
    );
  }

  /// 加载弹幕数据（带缓存逻辑）
  Future<void> loadDanmaku() async {
    if (!supportsDanmaku) {
      logger.i('当前资源不支持弹幕');
      hasDanmakuData.value = false;
      return;
    }

    final url = curPlayUrlForWebPlayer;
    if (url.isEmpty) return;
    final danmakuApiUrl = movieEntity.danmakuApiUrl.trim();
    final apiUrl = buildDanmakuRequestUrl(url);
    if (apiUrl == null) {
      logger.i('当前资源未配置弹幕解析地址');
      hasDanmakuData.value = false;
      return;
    }

    isDanmakuLoading.value = true;
    logger.i('开始加载弹幕: $url');

    try {
      // 检查缓存
      final cacheKey = _getDanmakuCacheKey(
        url: url,
        danmakuApiUrl: danmakuApiUrl,
      );
      final cachedData = _danmakuCacheStorage.read(cacheKey);

      if (cachedData != null) {
        final timestamp = cachedData['timestamp'] as int?;
        final now = DateTime.now().millisecondsSinceEpoch;

        // 检查缓存是否过期（1天）
        if (timestamp != null && (now - timestamp) < _danmakuCacheExpiry) {
          logger.i('使用缓存的弹幕数据');
          final data = cachedData['data'] as List?;
          if (data != null && data.isNotEmpty) {
            _parseDanmakuData(data);
            isDanmakuLoading.value = false;
            return;
          }
        }
      }

      logger.i('请求弹幕接口');

      final response = await app.http.get(apiUrl);

      if (response != null) {
        Map<String, dynamic>? responseMap;
        if (response is String) {
          responseMap = jsonDecode(response);
        } else if (response is Map) {
          responseMap = Map<String, dynamic>.from(response);
        }

        if (responseMap != null) {
          final danmukuList = _extractDanmakuList(responseMap);
          if (danmukuList != null && danmukuList.isNotEmpty) {
            // 保存到缓存
            _danmakuCacheStorage.write(cacheKey, {
              'data': danmukuList,
              'timestamp': DateTime.now().millisecondsSinceEpoch,
            });

            _parseDanmakuData(danmukuList);
            logger.i('弹幕数据加载成功，共 ${_danmakuItems.length} 条');
          } else {
            logger.w(
              '弹幕接口返回数据为空: code=${responseMap['code']}, msg=${responseMap['msg']}',
            );
            hasDanmakuData.value = false;
          }
        }
      } else {
        logger.e('弹幕接口请求失败');
        hasDanmakuData.value = false;
      }
    } catch (e) {
      logger.e('加载弹幕失败: $e');
      hasDanmakuData.value = false;
    } finally {
      isDanmakuLoading.value = false;
    }
  }

  List<dynamic>? _extractDanmakuList(Map<String, dynamic> responseMap) {
    final danmukuList = responseMap['danmuku'];
    if (danmukuList is List) {
      return danmukuList;
    }

    final data = responseMap['data'];
    if (data is Map && data['danmuku'] is List) {
      return List<dynamic>.from(data['danmuku'] as List);
    }

    return null;
  }

  /// 解析弹幕数据
  /// 格式: [时间, "right", "#FFFFFF", "", "内容", "", "", "25px"]
  void _parseDanmakuData(List data) {
    _danmakuItems.clear();
    _currentDanmakuIndex = 0;

    for (var item in data) {
      if (item is List && item.length >= 5) {
        try {
          // 解析时间（秒）
          final dynamic rawTime = item[0];
          final time = rawTime is num
              ? rawTime.toDouble()
              : double.tryParse(rawTime?.toString() ?? '') ?? 0.0;

          // 解析颜色
          Color color = Colors.white;
          if (item[2] is String) {
            final colorStr = item[2] as String;
            if (colorStr.startsWith('#') &&
                (colorStr.length == 7 || colorStr.length == 9)) {
              try {
                final normalizedColor = colorStr.length == 7
                    ? 'FF${colorStr.substring(1)}'
                    : colorStr.substring(1);
                color = Color(int.parse('0x$normalizedColor'));
              } catch (_) {}
            }
          }

          // 解析内容
          final content = item[4]?.toString() ?? '';
          if (content.isEmpty) continue;

          // 解析字体大小
          double fontSize = 16;
          if (item.length > 7 && item[7] is String) {
            final sizeStr = item[7] as String;
            final sizeMatch = RegExp(r'(\d+)').firstMatch(sizeStr);
            if (sizeMatch != null) {
              fontSize = double.tryParse(sizeMatch.group(1)!) ?? 16;
              // 限制字体大小范围
              fontSize = fontSize.clamp(12.0, 24.0);
            }
          }

          _danmakuItems.add(
            TimedDanmakuItem(
              time: time,
              content: content,
              color: color,
              fontSize: fontSize,
            ),
          );
        } catch (e) {
          logger.w('解析弹幕项失败: $e');
        }
      }
    }

    // 按时间排序（确保弹幕按时间顺序发送）
    _danmakuItems.sort((a, b) => a.time.compareTo(b.time));

    hasDanmakuData.value = _danmakuItems.isNotEmpty;
    logger.i('弹幕解析完成，共 ${_danmakuItems.length} 条');
  }

  /// 开始发送弹幕到屏幕
  void startDanmakuDisplay() {
    if (!isDanmakuEnabled.value ||
        !hasDanmakuData.value ||
        playerValue?.isPlaying != true ||
        !_isAppForeground) {
      return;
    }
    if (danmakuController == null) {
      logger.w('弹幕控制器未初始化');
      return;
    }

    _danmakuTimer?.cancel();
    syncDanmakuToPosition(playerValue!.position);

    // 每 100ms 检查一次是否需要发送弹幕
    _danmakuTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      _checkAndSendDanmaku();
    });

    logger.i('弹幕显示已启动');
  }

  /// 停止发送弹幕
  void stopDanmakuDisplay() {
    final wasActive = _danmakuTimer != null;
    _danmakuTimer?.cancel();
    _danmakuTimer = null;
    danmakuController?.pause();
    if (wasActive) {
      logger.i('弹幕显示已停止');
    }
  }

  void _startPlaybackActivityTimers() {
    if (_isDisposed ||
        !_isAppForeground ||
        !_isPlayerStateValid() ||
        playerValue?.isPlaying != true) {
      return;
    }

    if (!(_stallWatchTimer?.isActive ?? false)) {
      _stallWatchTimer = Timer.periodic(_stallCheckInterval, (_) {
        final now = _playbackNow();
        _checkPlaybackStall(now);
        _reconcileScreenAwakeIfNeeded(now);
      });
      _refreshSkipEndTimerIfNeeded();
    }

    if (isDanmakuEnabled.value && hasDanmakuData.value) {
      danmakuController?.resume();
      if (!(_danmakuTimer?.isActive ?? false)) {
        startDanmakuDisplay();
      }
    }
  }

  static const Duration _screenAwakeReconcileInterval = Duration(minutes: 1);
  DateTime? _lastScreenAwakeReconcileAt;

  void _reconcileScreenAwakeIfNeeded(DateTime now) {
    final lastReconcileAt = _lastScreenAwakeReconcileAt;
    if (lastReconcileAt != null &&
        now.difference(lastReconcileAt) < _screenAwakeReconcileInterval) {
      return;
    }
    _lastScreenAwakeReconcileAt = now;
    unawaited(_reconcileScreenAwake());
  }

  void _stopPlaybackActivityTimers() {
    _stallWatchTimer?.cancel();
    _stallWatchTimer = null;
    _skipEndTimer?.cancel();
    _skipEndTimer = null;
    _hasSkippedEnd = false;
    stopDanmakuDisplay();
  }

  @visibleForTesting
  bool get hasActivePlaybackActivityTimers =>
      (_stallWatchTimer?.isActive ?? false) ||
      (_skipEndTimer?.isActive ?? false) ||
      (_danmakuTimer?.isActive ?? false);

  /// 检查并发送当前时间点的弹幕
  void _checkAndSendDanmaku() {
    if (danmakuController == null || !hasDanmakuData.value) return;
    if (!_isPlayerStateValid()) return;
    if (!playerValue!.isPlaying) return;

    final currentTime =
        toSourcePosition(playerValue!.position).inMilliseconds / 1000.0;

    // 检测是否发生了 seek（时间回退或大幅跳跃）
    // 如果当前时间比上次检查时间小，或者跳跃超过 2 秒，则认为发生了 seek
    if (currentTime < _lastDanmakuCheckTime - 0.5 ||
        currentTime > _lastDanmakuCheckTime + 2.0) {
      // 发生了 seek，重新定位弹幕索引
      syncDanmakuToPosition(playerValue!.position);
    }

    _lastDanmakuCheckTime = currentTime;

    // 根据播放时间匹配发送弹幕
    // 发送当前时间点及之前 0.5 秒内的所有弹幕
    while (_currentDanmakuIndex < _danmakuItems.length) {
      final item = _danmakuItems[_currentDanmakuIndex];

      // 如果弹幕时间超过当前播放时间，停止发送
      if (item.time > currentTime) {
        break;
      }

      // 只发送在时间窗口内的弹幕（当前时间 - 0.5秒内）
      if (item.time >= currentTime - 0.5 &&
          _preparedPlayback?.timeline.containsRemovedSource(
                Duration(microseconds: (item.time * 1000000).round()),
              ) !=
              true) {
        danmakuController?.addDanmaku(item.toDanmakuContentItem());
      }

      _currentDanmakuIndex++;
    }
  }

  /// 切换弹幕开关
  void toggleDanmaku() {
    if (!supportsDanmaku) {
      ToastUtil.show('当前资源不支持弹幕');
      return;
    }

    if (!hasDanmakuData.value && !isDanmakuEnabled.value) {
      // 尝试开启但没有数据
      ToastUtil.show('暂无弹幕数据');
      return;
    }

    isDanmakuEnabled.value = !isDanmakuEnabled.value;

    // 保存开关状态
    app.storage.write(_danmakuEnabledKey, isDanmakuEnabled.value);

    if (isDanmakuEnabled.value) {
      if (hasDanmakuData.value) {
        danmakuController?.resume();
        startDanmakuDisplay();
        ToastUtil.show('弹幕已开启');
      } else {
        // 没有弹幕数据，自动关闭
        isDanmakuEnabled.value = false;
        app.storage.write(_danmakuEnabledKey, false);
        ToastUtil.show('暂无弹幕数据');
      }
    } else {
      stopDanmakuDisplay();
      danmakuController?.clear();
      ToastUtil.show('弹幕已关闭');
    }

    update();
  }

  /// 发送用户弹幕（假发送，仅本地显示）
  void sendUserDanmaku(String text) {
    if (text.isEmpty) return;
    if (danmakuController == null) {
      ToastUtil.show('弹幕功能未就绪');
      return;
    }

    // 获取当前播放时间
    final currentTime = toSourcePosition(
      playerValue?.position ?? Duration.zero,
    ).inMilliseconds;

    // 创建用户弹幕（使用当前播放时间）
    final userDanmaku = TimedDanmakuItem(
      time: currentTime / 1000.0,
      content: text,
      color: Colors.greenAccent, // 用户弹幕用绿色区分
    );

    // 添加到列表并重新排序
    _danmakuItems.add(userDanmaku);
    _danmakuItems.sort((a, b) => a.time.compareTo(b.time));

    // 立即显示
    danmakuController?.addDanmaku(userDanmaku.toDanmakuContentItem());

    ToastUtil.show('弹幕已发送');
    isShowDanmakuInput.value = false;
  }

  /// 弹幕控制器创建回调
  void onDanmakuControllerCreated(DanmakuController controller) {
    danmakuController = controller;
    logger.i('弹幕控制器已创建');

    // 如果已有弹幕数据且开关开启，开始发送
    if (isDanmakuEnabled.value && hasDanmakuData.value) {
      startDanmakuDisplay();
    }
  }

  /// 重置弹幕状态（用于切换剧集时）
  void resetDanmaku() {
    _danmakuTimer?.cancel();
    _danmakuTimer = null;
    _danmakuItems.clear();
    _currentDanmakuIndex = 0;
    _lastDanmakuCheckTime = 0.0;
    hasDanmakuData.value = false;
    danmakuController?.clear();
  }

  /// 弹幕进度同步（seek 后调用）
  void syncDanmakuToPosition(Duration position) {
    if (!hasDanmakuData.value || _danmakuItems.isEmpty) return;

    final targetTime = toSourcePosition(position).inMilliseconds / 1000.0;

    // 使用二分查找定位到目标时间点
    int left = 0;
    int right = _danmakuItems.length - 1;

    while (left < right) {
      final mid = (left + right) ~/ 2;
      if (_danmakuItems[mid].time < targetTime) {
        left = mid + 1;
      } else {
        right = mid;
      }
    }

    _currentDanmakuIndex = left;
    logger.i('弹幕同步到位置: ${targetTime}s, 索引: $_currentDanmakuIndex');
  }
}

class _PlayerVideoMediaDelegate
    implements VideoMediaPlaybackDelegate, VideoSystemControlPolicy {
  @override
  bool get systemControlsEnabled => controller._systemControlsEnabled;
  _PlayerVideoMediaDelegate(this.controller);

  final PlayerController controller;

  @override
  String get ownerId => controller._mediaOwnerId;

  @override
  VideoMediaMetadata get metadata {
    Uri? artUri;
    String? album;
    try {
      final picture = controller.movieEntity.vodPic;
      if (picture != null && picture.isNotEmpty) {
        artUri = Uri.tryParse(picture);
      }
      album = controller.movieEntity.vodName;
    } catch (_) {
      album = controller.name;
    }
    return VideoMediaMetadata(
      id: ownerId,
      title: controller.title.value.isEmpty
          ? (controller.name.isEmpty ? '正在播放视频' : controller.name)
          : controller.title.value,
      album: album,
      artUri: artUri,
    );
  }

  @override
  bool get isPlaying => controller.playerValue?.isPlaying == true;

  @override
  Duration get position => controller.playerValue?.position ?? Duration.zero;

  @override
  Duration get duration => controller.playerValue?.duration ?? Duration.zero;

  @override
  Duration get bufferedPosition {
    final buffered = controller.playerValue?.buffered;
    return buffered == null || buffered.isEmpty
        ? Duration.zero
        : buffered.last.end;
  }

  @override
  double get speed => controller.playerValue?.playbackSpeed ?? 1;

  @override
  Future<void> play() => controller.play();

  @override
  Future<void> pause() => controller.pause();

  @override
  Future<void> seek(Duration position) async {
    await controller.seekPlayback(position);
  }

  @override
  Future<void> onSystemStopRequested() async {
    controller.sleepTimer.cancel();
    controller._resumeAfterBackground = false;
    await controller._invalidateResumeCard();
    await controller._forcePauseForSleep();
    await controller._setScreenAwake(false);
  }
}

/// 带时间信息的弹幕数据模型
class TimedDanmakuItem {
  /// 弹幕出现时间（秒）
  final double time;

  /// 弹幕内容
  final String content;

  /// 弹幕颜色
  final Color color;

  /// 字体大小
  final double fontSize;

  TimedDanmakuItem({
    required this.time,
    required this.content,
    this.color = Colors.white,
    this.fontSize = 16,
  });

  /// 转换为 canvas_danmaku 使用的 DanmakuContentItem
  DanmakuContentItem toDanmakuContentItem() {
    return DanmakuContentItem(content, color: color);
  }
}
