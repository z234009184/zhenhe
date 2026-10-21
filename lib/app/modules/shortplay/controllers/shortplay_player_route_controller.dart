import 'dart:async';
import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import '../../../services/shortplay/shortplay_prewarm_service.dart';
import '../../../services/shortplay/shortplay_api.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import '../../../data/shortplay/shortplay_models.dart';
import 'shortplay_validation_controller.dart';
import 'shortplay_prepared_slot.dart';
import 'shortplay_playback_controller.dart';
import 'shortplay_interaction_controller.dart';
import 'shortplay_playback_settings_controller.dart';
import 'shortplay_danmaku_controller.dart';
import '../../../common/video_player/playback_sleep_timer.dart';
import '../../../services/shortplay/shortplay_features.dart';
import '../../../services/shortplay/shortplay_player_environment.dart';
import '../../../services/shortplay/shortplay_platform_policy.dart';
import '../../../services/shortplay/shortplay_library_service.dart';
import '../../../services/shortplay/shortplay_resume_card_service.dart';
import '../../../services/media_playback_coordinator.dart';
import '../../../data/shortplay/shortplay_playback_record.dart';
import '../../../services/shortplay/shortplay_cache_service.dart';
import 'package:get/get.dart';

typedef ShortplayAutoPageAdvance =
    Future<bool> Function(int index, bool Function() isCurrent);

/// 独立路由复用已经验证的播放/切集会话，不让目录Tab持有播放器。
class ShortplayPlayerRouteController extends ShortplayValidationController {
  ShortplayPlayerRouteController({
    required ShortplaySeries? series,
    super.api,
    super.native,
    super.playbackFactory,
    ShortplayPlayerEnvironment? environment,
    this.library,
    this.resumeCards,
    this.request,
    this.sleepNow,
    this.cache,
    this.prewarmNative,
  }) : _environment = environment ?? PlatformShortplayPlayerEnvironment(),
       seriesToPlay = series;

  // 正式播放支持五个原生平台，诊断页仍单独检查移动原生库。
  @override
  bool get canCheckNative => ShortplayPlatformPolicy.supportsOnlinePlayback(
    platform: defaultTargetPlatform,
    isWeb: kIsWeb,
  );

  final PlaybackSleepNow? sleepNow;
  final ShortplaySeries? seriesToPlay;
  final ShortplayLibraryService? library;
  final ShortplayResumeCardService? resumeCards;
  StreamSubscription<String?>? _mediaOwnerSubscription;
  String? _cardEpisode;
  final ShortplayPlayerRequest? request;
  final ShortplayCacheService? cache;
  final ShortplayPrewarm? prewarmNative;
  final mobilePrewarm = false.obs;
  bool _prewarmSuspended = false;
  late final prepared = ShortplayPreparedSlot(
    create: () => playback.value!.newPreparedController(),
  );
  void _releasePrepared() {
    unawaited(
      prepared.clear().catchError((Object error) {
        if (!_leaving) settings.notice.value = '预备资源清理未完成，切集时将重试';
      }),
    );
  }

  Future<void> _prepareNext(
    ShortplayEpisode episode,
    ShortplayMediaSource source,
  ) async {
    final player = playback.value;
    final next = selectedEpisodeIndex + 1;
    if (_leaving ||
        !_foreground ||
        _prewarmSuspended ||
        !isVisible.value ||
        isSwitchingEpisode.value ||
        player == null ||
        !player.supportsPreparation ||
        !player.playing.value ||
        player.buffering.value ||
        player.isBusy.value ||
        next < 0 ||
        next >= episodes.length ||
        episodes[next].videoId != episode.videoId ||
        prepared.occupied) {
      return;
    }
    final warmed = prewarm?.take(episode);
    if (warmed == null) return;
    await prepared.prepare(episode.videoId, warmed);
  }

  @override
  Future<ShortplayPlaybackController?> takePreparedPlayback(
    ShortplayEpisode episode, {
    String? definition,
  }) async {
    // 调用方已确认旧播放器释放；预备命中会跳过解析，须在此解绑旧缓存。
    cache?.unbindPlayback(this);
    if (_leaving ||
        !_foreground ||
        offlineOnly ||
        (cache?.isCached(
              episode.seriesId,
              episode.videoId,
              definition: definition,
            ) ??
            false)) {
      await prepared.clear();
      return null;
    }
    return prepared.take(episode.videoId, definition: definition);
  }

  Worker? _prewarmPolicyWorker;
  late final ShortplayPrewarmService? prewarm = prewarmNative == null
      ? null
      : ShortplayPrewarmService(
          native: prewarmNative!,
          preparePlayer: _prepareNext,
          onPolicyBlocked: _releasePrepared,
          resolve: (episode, cancel) =>
              super.resolveEpisodeSource(episode, cancel),
        );
  Future<void> setMobilePrewarm(bool value) async {
    final previous = mobilePrewarm.value;
    mobilePrewarm.value = value;
    try {
      await library?.saveMobilePrewarm(value);
    } catch (_) {
      if (!_leaving) {
        mobilePrewarm.value = previous;
        settings.notice.value = '预热设置保存失败，请重试';
      }
    }
  }

  void _syncPrewarm() {
    final player = playback.value;
    if (!_foreground ||
        _leaving ||
        _prewarmSuspended ||
        (!isSwitchingEpisode.value && (player?.buffering.value ?? false))) {
      _releasePrepared();
    }
    prewarm?.update(
      episodes: episodes.toList(),
      index: selectedEpisodeIndex,
      mobileAllowed: mobilePrewarm.value,
      isCached: (e) => cache?.isCached(e.seriesId, e.videoId) ?? false,
      active:
          !_leaving &&
          !_prewarmSuspended &&
          _foreground &&
          !offlineOnly &&
          isVisible.value &&
          !settings.sleepStopped.value &&
          player != null &&
          player.renderEpisodeId.value == selectedEpisode.value?.videoId &&
          player.firstFrame.value &&
          player.playing.value &&
          !player.isBusy.value &&
          !player.buffering.value &&
          !player.cleanupPending.value &&
          !player.ended.value &&
          !isSwitchingEpisode.value &&
          !interactions.gestureActive.value,
    );
  }

  @override
  void didHaveMemoryPressure() {
    _recentSources.clear();
    _releasePrepared();
    _prewarmSuspended = true;
    unawaited(prewarm?.clear() ?? Future.value());
    _syncPrewarm();
  }

  // 只保留本页面最近成功的两集，地址/密钥不落盘，同一来源不延长有效期。
  final _recentSources =
      <String, ({ShortplayMediaSource source, DateTime expires})>{};
  ShortplayMediaSource? _reusedSource;
  String? _freshEpisode;
  String _sourceKey(ShortplayEpisode e, String definition) =>
      '${e.seriesId}/${e.videoId}/$definition';

  void _rememberSuccessfulSource() {
    final player = playback.value, episode = selectedEpisode.value;
    final source = player?.source.value;
    if (_leaving ||
        !_foreground ||
        player == null ||
        episode == null ||
        source == null ||
        source.isLocal ||
        !player.firstFrame.value ||
        player.cleanupPending.value ||
        player.renderEpisodeId.value != episode.videoId) {
      return;
    }
    final key = _sourceKey(episode, source.definition);
    final old = _recentSources.remove(key);
    _recentSources[key] = (
      source: source,
      expires: old?.source.url == source.url
          ? old!.expires
          : DateTime.now().add(const Duration(minutes: 3)),
    );
    while (_recentSources.length > 2) {
      _recentSources.remove(_recentSources.keys.first);
    }
  }

  @override
  bool retireFailedReusableSource(
    ShortplayEpisode episode,
    ShortplayMediaSource source,
  ) {
    if (!identical(_reusedSource, source)) return false;
    _reusedSource = null;
    _freshEpisode = '${episode.seriesId}/${episode.videoId}';
    _recentSources.remove(_sourceKey(episode, source.definition));
    return true;
  }

  bool _cachedDirectoryReady = false;
  CancelToken? _qualityMetadataCancel;
  ShortplayMediaSource? _qualityMetadataSource;
  bool get offlineOnly => request?.offlineOnly ?? false;
  @override
  bool get canRequest => offlineOnly || _cachedDirectoryReady
      ? canPlayMobile && !_leaving && isVisible.value
      : super.canRequest;
  bool canPlayEpisode(int index) =>
      !offlineOnly ||
      index >= 0 &&
          index < episodes.length &&
          (cache?.isCached(episodes[index].seriesId, episodes[index].videoId) ??
              false);
  Future<void> cacheCurrentEpisode() async {
    final service = cache,
        series = selectedSeries.value,
        episode = selectedEpisode.value,
        source = playback.value?.source.value;
    if (service == null ||
        series == null ||
        episode == null ||
        source == null ||
        !playback.value!.firstFrame.value) {
      return;
    }
    try {
      await service.cacheEpisode(
        series,
        episodes.toList(),
        episode,
        source.definition,
      );
      service.notice.value = '${episode.displayTitle}已加入缓存，前台继续下载';
    } catch (error) {
      service.notice.value = error is ShortplayCacheException
          ? error.message
          : '缓存任务创建失败，请重试';
    }
  }

  @override
  Future<ShortplayMediaSource> resolveEpisodeSource(
    ShortplayEpisode episode,
    CancelToken cancel, {
    String? definition,
  }) async {
    _reusedSource = null;
    final forceFresh =
        _freshEpisode == '${episode.seriesId}/${episode.videoId}';
    _freshEpisode = null;
    final service = cache;
    service?.unbindPlayback(this);
    if (cancel.isCancelled) throw cancel.cancelError!;
    final requested =
        definition ??
        (offlineOnly && episode.videoId == request?.episodeId
            ? request?.cachedDefinition
            : null);
    if (service != null &&
        (offlineOnly ||
            service.isCached(
              episode.seriesId,
              episode.videoId,
              definition: requested,
            ))) {
      try {
        final source = await service.localSource(
          episode.seriesId,
          episode.videoId,
          definition: requested,
        );
        if (cancel.isCancelled) throw cancel.cancelError!;
        if (_leaving || !isVisible.value) {
          throw const ShortplayApiException('播放请求已取消');
        }
        if (!service.isCached(
          episode.seriesId,
          episode.videoId,
          definition: source.definition,
        )) {
          throw const ShortplayCacheException('本集缓存已移除');
        }
        service.bindPlayback(
          this,
          episode.seriesId,
          episode.videoId,
          stopPlayback,
        );
        return source;
      } on ShortplayCacheException catch (error) {
        if (cancel.isCancelled) throw cancel.cancelError!;
        if (offlineOnly) throw ShortplayApiException(error.message);
        if (!_leaving && isVisible.value) {
          service.notice.value = '本集缓存不可用，已改为在线播放；可在缓存页重新缓存';
        }
      }
    }
    if (offlineOnly) throw const ShortplayApiException('本集缓存不可用，请返回缓存页');
    if (cancel.isCancelled) throw cancel.cancelError!;
    if (_leaving || !isVisible.value) {
      throw const ShortplayApiException('播放请求已取消');
    }
    if (forceFresh) {
      return super.resolveEpisodeSource(
        episode,
        cancel,
        definition: definition,
      );
    }
    _recentSources.removeWhere(
      (_, entry) => !entry.expires.isAfter(DateTime.now()),
    );
    final recent =
        _recentSources[_sourceKey(episode, definition ?? '720p')] ??
        (definition == null
            ? _recentSources.entries
                  .where(
                    (entry) => entry.key.startsWith(
                      '${episode.seriesId}/${episode.videoId}/',
                    ),
                  )
                  .lastOrNull
                  ?.value
            : null);
    if (recent != null) return _reusedSource = recent.source;
    final warmed = prewarm?.take(episode, definition: definition);
    if (warmed != null) return _reusedSource = warmed;
    return super.resolveEpisodeSource(episode, cancel, definition: definition);
  }

  void _cancelQualityMetadata() {
    _qualityMetadataCancel?.cancel();
    _qualityMetadataCancel = null;
    _qualityMetadataSource = null;
  }

  /// 本地起播不等待网络；用户打开设置时才补齐真实可切换档位。
  Future<void> refreshAvailableQualities() async {
    final player = playback.value;
    final source = player?.source.value, episode = selectedEpisode.value;
    if (_leaving ||
        offlineOnly ||
        !_foreground ||
        !isVisible.value ||
        player == null ||
        source == null ||
        !source.isLocal ||
        episode == null ||
        player.isBusy.value ||
        _qualityMetadataCancel != null ||
        identical(source, _qualityMetadataSource)) {
      return;
    }
    final cancel = _qualityMetadataCancel = CancelToken();
    bool current() =>
        !cancel.isCancelled &&
        !_leaving &&
        _foreground &&
        isVisible.value &&
        identical(player, playback.value) &&
        identical(source, player.source.value) &&
        episode.videoId == selectedEpisode.value?.videoId;
    try {
      final remote = await Future.any<ShortplayMediaSource>([
        super.resolveEpisodeSource(episode, cancel),
        cancel.whenCancel.then<ShortplayMediaSource>((error) => throw error),
      ]);
      if (!current()) return;
      final updated = ShortplayMediaSource.local(
        file: source.url,
        definition: source.definition,
        definitions: List.unmodifiable({
          ...remote.definitions,
          ...source.definitions,
        }),
      );
      _qualityMetadataSource = updated;
      player.source.value = updated;
    } catch (_) {
      if (current()) settings.notice.value = '清晰度信息暂不可用，本地播放不受影响';
    } finally {
      if (identical(_qualityMetadataCancel, cancel)) {
        _qualityMetadataCancel = null;
      }
    }
  }

  @override
  Future<void> changeCurrentQuality(String definition) async {
    _cancelQualityMetadata();
    _recentSources.clear();
    _releasePrepared();
    _prewarmSuspended = true;
    await prewarm?.clear();
    await prepared.clear();
    try {
      await super.changeCurrentQuality(definition);
    } finally {
      if (!_leaving) {
        _prewarmSuspended = false;
        _syncPrewarm();
      }
    }
  }

  ShortplayWatchSession? _watchSession;
  Timer? _recordTimer;
  Worker? _progressWorker;
  bool _recordClosed = false;
  final ShortplayPlayerEnvironment _environment;
  late final danmaku = ShortplayDanmakuController(
    initiallyEnabled:
        ShortplayFeatures.danmaku && (library?.danmakuEnabled ?? true),
    saveEnabled: library?.saveDanmakuEnabled,
    fetch:
        ({
          required episodeId,
          required durationMs,
          required startOffsetMs,
          cursor,
          required cancelToken,
        }) {
          final client = apiClient;
          if (client is! ShortplayDanmakuApi) {
            throw const ShortplayApiException('弹幕接口暂不可用');
          }
          return (client as ShortplayDanmakuApi).fetchDanmaku(
            episodeId: episodeId,
            seriesId: selectedEpisode.value?.seriesId,
            durationMs: durationMs,
            startOffsetMs: startOffsetMs,
            cursor: cursor,
            cancelToken: cancelToken,
          );
        },
  );
  late final interactions = ShortplayInteractionController(
    environment: _environment,
    player: () => playback.value,
    episodeId: () => selectedEpisode.value?.videoId,
  );
  late final settings = ShortplayPlaybackSettingsController(
    player: () => playback.value,
    library: library,
    stop: () async {
      final saving = flushPlaybackRecord();
      await stopPlayback();
      await saving;
    },
    changeQuality: changeCurrentQuality,
    now: sleepNow,
  );
  Worker? _playerWorker, _completionWorker, _playingWorker, _gestureWorker;
  Worker? _episodeWorker;
  Worker? _danmakuWorker, _visibilityWorker;
  String? _advancingId;
  int _selectionGeneration = 0;
  ShortplayAutoPageAdvance? _autoPageAdvance;

  void attachEpisodePager(ShortplayAutoPageAdvance advance) {
    _autoPageAdvance = advance;
  }

  void detachEpisodePager(ShortplayAutoPageAdvance advance) {
    if (identical(_autoPageAdvance, advance)) _autoPageAdvance = null;
  }

  @override
  void onInit() {
    super.onInit();
    resumeCards?.attach(this, resume: _resumeFromCard);
    if (Get.isRegistered<MediaPlaybackCoordinator>()) {
      _mediaOwnerSubscription = Get.find<MediaPlaybackCoordinator>()
          .videoOwnerStream
          .listen((ownerId) {
            final player = playback.value;
            // 本页停止/切集时由本页清理；其他媒体取得所有权后立即作废旧入口。
            if (!_leaving &&
                player != null &&
                ownerId != player.ownerId &&
                Get.find<MediaPlaybackCoordinator>().activeVideoOwnerId ==
                    ownerId) {
              unawaited(resumeCards?.invalidate(owner: this) ?? Future.value());
            }
          });
    }
    mobilePrewarm.value = library?.mobilePrewarmEnabled ?? false;
    prewarm?.start();
    _prewarmPolicyWorker = ever(mobilePrewarm, (_) => _syncPrewarm());
    _episodeWorker = ever(selectedEpisode, (_) {
      _cardEpisode = null;
      if (!_leaving) {
        unawaited(resumeCards?.invalidate(owner: this) ?? Future.value());
      }
      _cancelQualityMetadata();
      _prewarmSuspended = false;
      settings.bindEpisode(selectedEpisode.value?.videoId);
      interactions.endGesture();
      interactions.showControls();
      _syncDanmaku();
    });
    _playerWorker = ever(playback, (player) {
      _completionWorker?.dispose();
      _playingWorker?.dispose();
      _progressWorker?.dispose();
      _danmakuWorker?.dispose();
      if (player == null) {
        _syncDanmaku();
        return;
      }
      unawaited(settings.applySpeed());
      _completionWorker = ever(
        player.completedEpisodeId,
        (_) => _scheduleAdvance(),
      );
      _playingWorker = ever(player.playing, (playing) {
        interactions.showControls(keep: !playing);
        if (!playing) unawaited(flushPlaybackRecord());
        _syncPrewarm();
      });
      _progressWorker = everAll([
        player.positionMs,
        player.durationMs,
        player.firstFrame,
        player.isBusy,
        player.ended,
      ], (_) => _scheduleRecord());
      _danmakuWorker = everAll([
        player.source,
        player.renderEpisodeId,
        player.firstFrame,
        player.positionMs,
        player.durationMs,
        player.isBusy,
        player.buffering,
        player.cleanupPending,
        player.ended,
        isSwitchingEpisode,
        settings.sleepStopped,
      ], (_) => _syncDanmaku());
      _syncDanmaku();
    });
    _gestureWorker = ever(interactions.gestureActive, (active) {
      _syncPrewarm();
      if (!active) _scheduleAdvance();
    });
    _visibilityWorker = ever(isVisible, (_) => _syncDanmaku());
  }

  void _syncDanmaku() {
    if (_leaving) return;
    _syncPrewarm();
    if (!ShortplayFeatures.danmaku) return;
    final player = playback.value, episode = selectedEpisode.value;
    cache
        ?.setPlaybackPriority(
          this,
          _foreground &&
              isVisible.value &&
              !offlineOnly &&
              player != null &&
              player.wantsToPlay &&
              (player.isBusy.value ||
                  player.buffering.value ||
                  isSwitchingEpisode.value),
        )
        .catchError((Object e) {
          cache?.notice.value = '缓存等待播放结束后可重试继续';
        });
    unawaited(
      danmaku.update(
        episodeId: episode?.videoId,
        positionMs: player?.positionMs.value ?? 0,
        durationMs: player?.durationMs.value ?? 0,
        active:
            _foreground &&
            !offlineOnly &&
            isVisible.value &&
            !settings.sleepStopped.value &&
            player != null &&
            player.renderEpisodeId.value == episode?.videoId &&
            player.firstFrame.value &&
            !player.isBusy.value &&
            !player.cleanupPending.value &&
            !player.ended.value &&
            !isSwitchingEpisode.value,
      ),
    );
  }

  void _scheduleAdvance() {
    // 原生事件先结束，再切会话，避免在同步事件分发中拆订阅。
    Future<void>.microtask(() async {
      final player = playback.value;
      final id = player?.completedEpisodeId.value;
      final generation = _selectionGeneration;
      final revision = player?.intentRevision;
      if (id != null && await settings.consumeCompletion(id)) return;
      bool current() =>
          !_leaving &&
          _foreground &&
          !settings.sleepStopped.value &&
          isVisible.value &&
          id != null &&
          identical(player, playback.value) &&
          player?.completedEpisodeId.value == id &&
          player?.intentRevision == revision &&
          generation == _selectionGeneration &&
          selectedEpisode.value?.videoId == id &&
          canSelectNext &&
          canPlayEpisode(selectedEpisodeIndex + 1);
      if (!current() ||
          interactions.gestureActive.value ||
          id == _advancingId) {
        return;
      }
      _advancingId = id;
      try {
        final next = selectedEpisodeIndex + 1;
        final advance = _autoPageAdvance;
        if (advance != null && await advance(next, current)) return;
        // 未挂载分页或选集面板展开时沿用直接切集，并再次核对播放意图。
        if (current() && !interactions.gestureActive.value) {
          await selectEpisode(next);
        }
      } finally {
        if (_advancingId == id) _advancingId = null;
      }
    }).catchError((Object error) {
      if (!_leaving) playback.value?.message.value = '自动切集失败，请重试';
    });
  }

  final opening = false.obs;
  final openError = ''.obs;
  bool _leaving = false;
  bool _foreground =
      WidgetsBinding.instance.lifecycleState == null ||
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  bool _pendingFirstPlay = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncDanmaku();
    if (!_foreground) {
      _recentSources.clear();
      _releasePrepared();
      unawaited(prewarm?.clear() ?? Future.value());
      if (state == AppLifecycleState.paused ||
          state == AppLifecycleState.hidden) {
        unawaited(_showResumeCard());
      } else {
        unawaited(flushPlaybackRecord());
      }
    }
    interactions.setForeground(_foreground);
    if (!_foreground) {
      _cancelQualityMetadata();
      unawaited(settings.setForeground(false));
      super.didChangeAppLifecycleState(state);
      return;
    }
    // 只有已到期时才等清理；普通恢复保留现有同步时序，避免额外延迟复活旧播放意图。
    if (settings.sleepStopped.value ||
        settings.sleepTimer.isDeadline &&
            settings.sleepTimer.remaining == Duration.zero) {
      unawaited(_resumeExpiredForeground());
      return;
    }
    unawaited(settings.setForeground(true));
    if (settings.sleepStopped.value || _leaving) return;
    super.didChangeAppLifecycleState(state);
    if (resumeCards != null) unawaited(flushPlaybackRecord());
    _scheduleAdvance();
    if (_pendingFirstPlay) {
      _pendingFirstPlay = false;
      unawaited(open());
    }
  }

  Future<void> _showResumeCard() async {
    try {
      await playback.value?.onBackground();
      if (_recordSnapshot() == null) {
        await resumeCards?.invalidate(owner: this);
        return;
      }
      await flushPlaybackRecord();
      if (!_leaving && !_foreground && _recordSnapshot() != null) {
        await resumeCards?.show(this);
      }
    } catch (_) {
      // 原有播放/记录链路处理自身错误，卡片失败不阻止后台暂停。
    }
  }

  Future<void> _resumeFromCard(ShortplayPlaybackRecord record) async {
    if (_leaving ||
        !_foreground ||
        selectedSeries.value?.id != record.series.id) {
      return;
    }
    settings.resumeManually();
    final player = playback.value;
    if (player != null &&
        player.hasSession &&
        player.renderEpisodeId.value == record.episodeId &&
        !player.cleanupPending.value) {
      await player.onForeground();
      await player.play();
    } else {
      final index = episodes.indexWhere((e) => e.videoId == record.episodeId);
      if (index >= 0) {
        await selectEpisode(index, initialPositionMs: record.positionMs);
      }
    }
    await flushPlaybackRecord();
  }

  Future<void> _resumeExpiredForeground() async {
    await settings.setForeground(true);
    // 停止已清空播放意图，此处只恢复前台资格，不会自动播放。
    if (_foreground && !_leaving) {
      super.didChangeAppLifecycleState(AppLifecycleState.resumed);
    }
  }

  @override
  void onReady() {
    super.onReady();
    open();
  }

  void _useCachedDirectory(
    ShortplayEpisodeDirectory directory,
    ShortplaySeries series,
  ) {
    _cachedDirectoryReady = true;
    isVisible.value = true;
    selectedSeries.value = directory.mergeSeries(series);
    episodes.assignAll(directory.episodes);
    episodeMessage.value = '';
  }

  Future<void> open() async {
    if (_leaving || opening.value || hasPlayback) return;
    final series = seriesToPlay;
    if (series == null ||
        series.id.trim().isEmpty ||
        series.title.trim().isEmpty) {
      openError.value = '短剧信息无效，请返回目录重新选择';
      return;
    }
    if (!canPlayMobile) {
      openError.value = '当前平台暂不支持新短剧播放';
      return;
    }
    opening.value = true;
    openError.value = '';
    _watchSession ??= library?.beginWatching(series.id);
    ShortplayPlaybackRecord? resumeRecord = request?.resumeRecord;
    try {
      resumeRecord ??= library?.resumeRecord(series.id);
    } catch (_) {
      library?.error.value = '短剧记录无法读取，本次从头播放，原数据已保留';
    }
    try {
      final directory = cache?.directoryFor(series.id);
      final explicit =
          request?.episodeId != null || request?.episodeIndex != null;
      final requestedId = explicit
          ? request?.episodeId
          : resumeRecord?.episodeId;
      final requestedIndex = explicit ? request?.episodeIndex : null;
      final targetInDirectory =
          directory != null &&
          (requestedId == null ||
              directory.episodes.any((e) => e.videoId == requestedId)) &&
          (requestedId != null ||
              requestedIndex == null ||
              requestedIndex >= 0 &&
                  requestedIndex < directory.episodes.length);
      final cachedTarget = directory == null || directory.episodes.isEmpty
          ? null
          : resolveShortplayResume(
              directory.episodes,
              record: resumeRecord,
              episodeId: request?.episodeId,
              episodeIndex: request?.episodeIndex,
              initialPositionMs: request?.initialPositionMs,
            );
      final hasCachedTarget =
          targetInDirectory &&
          cachedTarget != null &&
          (cache?.isCached(
                series.id,
                directory.episodes[cachedTarget.index].videoId,
              ) ??
              false);
      final directoryGrew =
          directory != null &&
          ((series.episodeCount ?? 0) > directory.episodes.length ||
              resumeRecord != null &&
                  resumeRecord.series.id == series.id &&
                  resumeRecord.episodeCount > directory.episodes.length);
      final completedOldEnd =
          !explicit &&
          directory != null &&
          directory.episodes.isNotEmpty &&
          resumeRecord != null &&
          resumeRecord.series.id == series.id &&
          resumeRecord.durationMs > 0 &&
          resumeRecord.positionMs >= resumeRecord.durationMs &&
          resumeRecord.episodeId == directory.episodes.last.videoId;
      final startFromCache = hasCachedTarget && !directoryGrew;
      if (offlineOnly || startFromCache) {
        if (directory == null) {
          openError.value = '缓存目录不存在，请返回缓存页';
          return;
        }
        // 目录已随缓存保存；本地首集不等待网络目录或解密库自检。
        // 后续未缓存集仍由真实解析/原生桥按需加载和校验。
        _useCachedDirectory(directory, series);
      } else {
        _cachedDirectoryReady = hasCachedTarget;
        await enterTab();
        if (_leaving) return;
        if (!hasCachedTarget) {
          if (!nativeReady.value) await checkNativeLibraries();
          if (_leaving) return;
          if (!nativeReady.value) {
            openError.value = '播放器准备失败，请重试';
            return;
          }
        }
        await loadEpisodes(series);
        if (_leaving) return;
        if (episodes.isEmpty && hasCachedTarget && !completedOldEnd) {
          _useCachedDirectory(directory, series);
          cache?.notice.value = '目录更新失败，先播放已缓存剧集，联网后可重试更新';
        }
      }
      if (_leaving) return;
      if (episodes.isEmpty) {
        openError.value = episodeMessage.value.isEmpty
            ? '暂无可播放剧集'
            : episodeMessage.value;
        return;
      }
      // 剧集请求返回时可能已退后台；没有播放器时父类无法代管此时序。
      if (!_foreground) {
        _pendingFirstPlay = true;
        return;
      }
      final target = resolveShortplayResume(
        episodes,
        record: resumeRecord,
        episodeId: request?.episodeId,
        episodeIndex: request?.episodeIndex,
        initialPositionMs: request?.initialPositionMs,
      );
      await selectEpisode(target.index, initialPositionMs: target.positionMs);
    } catch (_) {
      if (!_leaving) openError.value = '播放准备失败，请重试';
    } finally {
      if (!_leaving) opening.value = false;
    }
  }

  @override
  Future<void> close() => _close();

  Future<void> closeForResumeNavigation() => _close(preserveResumeIntent: true);

  Future<void> _close({bool preserveResumeIntent = false}) async {
    _recentSources.clear();
    _cancelQualityMetadata();
    cache?.setPlaybackPriority(this, false).catchError((Object e) {});
    final saving = flushPlaybackRecord();
    _recordClosed = true;
    _leaving = true;
    final cardCleanup = resumeCards?.detach(
      this,
      preserveResumeIntent: preserveResumeIntent,
    );
    danmaku.close();
    await prewarm?.close();
    try {
      await settings.close();
      await Future.wait([prepared.clear(), super.close()]);
      cache?.unbindPlayback(this);
      await interactions.close();
    } finally {
      await saving;
      await cardCleanup;
    }
  }

  @override
  Future<void> stopPlayback() {
    _recentSources.clear();
    _cancelQualityMetadata();
    _selectionGeneration++;
    _cardEpisode = null;
    unawaited(resumeCards?.invalidate(owner: this) ?? Future.value());
    unawaited(prewarm?.clear() ?? Future.value());
    unawaited(
      danmaku.update(
        episodeId: selectedEpisode.value?.videoId,
        positionMs: 0,
        durationMs: 0,
        active: false,
      ),
    );
    final stopped = super.stopPlayback();
    return Future.wait([stopped, prepared.clear()]).then((_) {});
  }

  @override
  Future<void> selectEpisode(int index, {int initialPositionMs = 0}) async {
    _cancelQualityMetadata();
    final generation = ++_selectionGeneration;
    if (settings.sleepStopped.value) await settings.reconcile();
    if (_leaving || generation != _selectionGeneration) return;
    settings.resumeManually();
    await settings.endTemporarySpeed();
    if (_leaving ||
        settings.sleepStopped.value ||
        generation != _selectionGeneration) {
      return;
    }
    final saving = flushPlaybackRecord();
    await super.selectEpisode(index, initialPositionMs: initialPositionMs);
    if (generation == _selectionGeneration) _rememberSuccessfulSource();
    await saving;
  }

  ShortplayPlaybackRecord? _recordSnapshot() {
    final player = playback.value;
    final series = selectedSeries.value;
    if (_recordClosed ||
        _watchSession == null ||
        player == null ||
        series == null ||
        !player.firstFrame.value ||
        player.isBusy.value ||
        player.cleanupPending.value) {
      return null;
    }
    final id = player.renderEpisodeId.value;
    final index = episodes.indexWhere((e) => e.videoId == id);
    if (index < 0 || selectedEpisode.value?.videoId != id) return null;
    final duration = player.durationMs.value;
    final position = player.ended.value && duration > 0
        ? duration
        : player.positionMs.value;
    return ShortplayPlaybackRecord(
      series: series,
      episodeId: id!,
      episodeIndex: index,
      episodeCount: episodes.length,
      positionMs: position.clamp(0, duration > 0 ? duration : 0x7fffffff),
      durationMs: duration,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
  }

  void _scheduleRecord() {
    final snapshot = _recordSnapshot();
    if (snapshot == null) return;
    if (resumeCards != null &&
        _foreground &&
        _cardEpisode != snapshot.episodeId) {
      _cardEpisode = snapshot.episodeId;
      unawaited(flushPlaybackRecord());
    }
    if (_recordTimer != null) return;
    _recordTimer = Timer(const Duration(seconds: 5), () {
      _recordTimer = null;
      unawaited(flushPlaybackRecord());
    });
  }

  Future<void> flushPlaybackRecord() async {
    _recordTimer?.cancel();
    _recordTimer = null;
    final snapshot = _recordSnapshot(), session = _watchSession;
    if (snapshot == null || session == null) return;
    try {
      await library!.saveProgress(session, snapshot);
      if (!_leaving &&
          resumeCards != null &&
          _recordSnapshot()?.episodeId == snapshot.episodeId) {
        await resumeCards!.update(
          this,
          session,
          snapshot,
          offlineOnly: offlineOnly,
          cachedDefinition: request?.cachedDefinition,
        );
      }
    } catch (_) {
      // 保存错误由模块记录页显示，不影响播放、退出和原生清理。
    }
  }

  @override
  void onClose() {
    _autoPageAdvance = null;
    _releasePrepared();
    _recentSources.clear();
    _cancelQualityMetadata();
    cache?.setPlaybackPriority(this, false).catchError((Object e) {});
    unawaited(flushPlaybackRecord());
    _recordClosed = true;
    _leaving = true;
    unawaited(resumeCards?.detach(this) ?? Future.value());
    unawaited(_mediaOwnerSubscription?.cancel() ?? Future.value());
    _prewarmPolicyWorker?.dispose();
    unawaited(prewarm?.close() ?? Future.value());
    _playerWorker?.dispose();
    _completionWorker?.dispose();
    _playingWorker?.dispose();
    _gestureWorker?.dispose();
    _episodeWorker?.dispose();
    _progressWorker?.dispose();
    _danmakuWorker?.dispose();
    _visibilityWorker?.dispose();
    danmaku.close();
    settings.close().catchError((Object error) {});
    interactions.close().catchError((Object error) {});
    super.onClose();
  }
}
