import '../../../services/shortplay/shortplay_playback_backend.dart';
import '../../../services/shortplay/shortplay_desktop_backend.dart';
import '../../../services/shortplay/shortplay_platform_policy.dart';
import 'package:dio/dio.dart';
import '../../../data/shortplay/shortplay_models.dart';
import '../../../services/shortplay/shortplay_api.dart';
import '../../../services/shortplay/shortplay_api_factory.dart';
import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'shortplay_playback_controller.dart';
import 'package:get/get.dart';

/// 独立验证会话；移动端目录、解析与自检，Android/iOS 按需创建单集播放器。
class ShortplayValidationController extends GetxController
    with WidgetsBindingObserver {
  ShortplayValidationController({
    MethodChannelShortplayNative? native,
    ShortplayApi? api,
    this.playbackFactory,
  }) : _apiClient = api,
       _native = native ?? MethodChannelShortplayNative();
  final MethodChannelShortplayNative _native;
  final ShortplayPlayback Function()? playbackFactory;
  final playback = Rxn<ShortplayPlaybackController>();
  final isSwitchingEpisode = false.obs;
  ShortplayEpisode? _resumeEpisode;
  int _resumePosition = 0;
  bool _resumePlaying = false;
  Future<void>? _leaveFuture;
  Future<void>? _episodeSwitchFuture;
  int _episodeSwitchGeneration = 0;
  bool get canPlayMobile => canCheckNative;
  bool get hasPlayback => playback.value?.hasSession ?? false;

  int get selectedEpisodeIndex {
    final selected = selectedEpisode.value;
    if (selected == null) return -1;
    return episodes.indexWhere(
      (episode) =>
          episode.seriesId == selected.seriesId &&
          episode.videoId == selected.videoId,
    );
  }

  bool get canSelectPrevious => selectedEpisodeIndex > 0;
  bool get canSelectNext {
    final index = selectedEpisodeIndex;
    return index >= 0 && index < episodes.length - 1;
  }

  Future<void> playEpisode(ShortplayEpisode episode, {bool resume = false}) {
    final index = episodes.indexWhere(
      (candidate) =>
          candidate.seriesId == episode.seriesId &&
          candidate.videoId == episode.videoId,
    );
    if (index < 0) return Future.value();
    return _queueEpisode(
      index,
      autoplay: !resume || _resumePlaying,
      initialPositionMs: resume ? _resumePosition : 0,
    );
  }

  /// 串行切换到剧集列表中的目标索引；快速点击时旧任务自然失效。
  Future<void> selectEpisode(int index, {int initialPositionMs = 0}) =>
      _queueEpisode(index, initialPositionMs: initialPositionMs);

  Future<void> changeCurrentQuality(String definition) {
    final player = playback.value;
    final index = selectedEpisodeIndex;
    if (player == null ||
        index < 0 ||
        !player.firstFrame.value ||
        player.isBusy.value) {
      return Future.value();
    }
    return _queueEpisode(
      index,
      autoplay: player.wantsToPlay,
      initialPositionMs: player.positionMs.value,
      definition: definition,
      fallbackSource: player.source.value,
    );
  }

  Future<void> previousEpisode() {
    final index = selectedEpisodeIndex;
    return index > 0 ? selectEpisode(index - 1) : Future.value();
  }

  Future<void> nextEpisode() {
    final index = selectedEpisodeIndex;
    return index >= 0 && index < episodes.length - 1
        ? selectEpisode(index + 1)
        : Future.value();
  }

  Future<void> retrySelectedEpisode() {
    final index = selectedEpisodeIndex;
    return index >= 0 ? selectEpisode(index) : Future.value();
  }

  Future<void> _queueEpisode(
    int index, {
    bool autoplay = true,
    int initialPositionMs = 0,
    String? definition,
    ShortplayMediaSource? fallbackSource,
  }) {
    if (!canPlayMobile ||
        !canRequest ||
        index < 0 ||
        index >= episodes.length) {
      return Future.value();
    }
    final episode = episodes[index];
    if (episode.seriesId != selectedSeries.value?.id) return Future.value();

    _cancelResource(clearSelection: false);
    final generation = ++_episodeSwitchGeneration;
    selectedEpisode.value = episode;
    _resumeEpisode = episode;
    _resumePosition = initialPositionMs;
    _resumePlaying = autoplay;
    isSwitchingEpisode.value = true;

    final player = playback.value ??= ShortplayPlaybackController(
      native: (playbackFactory ?? createShortplayPlayback)(),
    );
    // 立即打断正在解析或创建的旧会话，让串行队列无需等待迟到网络响应。
    if (player.hasSession) {
      player.stop().catchError((Object error) {
        if (_isCurrentEpisodeSwitch(generation)) {
          player.message.value = '切集清理失败，请重试';
        }
      });
    }

    final previous = _episodeSwitchFuture;
    final pending = previous == null
        ? _performEpisodeSwitch(
            episode,
            generation,
            autoplay: autoplay,
            initialPositionMs: initialPositionMs,
            definition: definition,
            fallbackSource: fallbackSource,
          )
        : previous
              .then<void>((_) {}, onError: (Object error, StackTrace stack) {})
              .then<void>(
                (_) => _performEpisodeSwitch(
                  episode,
                  generation,
                  autoplay: autoplay,
                  initialPositionMs: initialPositionMs,
                  definition: definition,
                  fallbackSource: fallbackSource,
                ),
              );
    _episodeSwitchFuture = pending;
    pending.then<void>(
      (_) => _finishEpisodeSwitch(pending, generation),
      onError: (Object error, StackTrace stack) {
        _finishEpisodeSwitch(pending, generation);
      },
    );
    return pending;
  }

  bool _isCurrentEpisodeSwitch(int generation) =>
      !_closed && canRequest && generation == _episodeSwitchGeneration;

  Future<void> _performEpisodeSwitch(
    ShortplayEpisode episode,
    int generation, {
    required bool autoplay,
    required int initialPositionMs,
    String? definition,
    ShortplayMediaSource? fallbackSource,
  }) async {
    if (!_isCurrentEpisodeSwitch(generation)) return;
    var player = playback.value!;
    final requestedSpeed = player.speed;
    var requestedAutoplay = autoplay;
    try {
      if (player.hasSession) await player.stop();
      if (!_isCurrentEpisodeSwitch(generation)) return;
      final preparation = takePreparedPlayback(episode, definition: definition);
      final prepared = preparation == null ? null : await preparation;
      if (!_isCurrentEpisodeSwitch(generation)) {
        await prepared?.stop();
        return;
      }
      if (prepared != null) {
        player = prepared;
        player.title =
            '${selectedSeries.value?.title ?? "短剧"} · ${episode.displayTitle}';
        playback.value = player;
        try {
          await player.activatePrepared(
            autoplay: requestedAutoplay,
            initialPositionMs: initialPositionMs,
            speed: requestedSpeed,
          );
          if (!_isCurrentEpisodeSwitch(generation)) await player.stop();
          return;
        } catch (_) {
          requestedAutoplay = player.wantsToPlay;
          await player.stop();
          if (!_isCurrentEpisodeSwitch(generation)) return;
          // 预备交接失败只降级本次加载，保留正常解析与错误重试路径。
        }
      }
      player.title =
          '${selectedSeries.value?.title ?? "短剧"} · ${episode.displayTitle}';
      ShortplayMediaSource? attemptedSource;
      await player.start(
        (cancel) async => attemptedSource = await resolveEpisodeSource(
          episode,
          cancel,
          definition: definition,
        ),
        autoplay: requestedAutoplay,
        initialPositionMs: initialPositionMs,
        episodeId: episode.videoId,
      );
      if (!_isCurrentEpisodeSwitch(generation)) {
        await player.stop();
        return;
      }
      // 临时复用来源可能失效；清理完成后仅重新解析一次，并保留用户暂停意图。
      if (!player.firstFrame.value &&
          !player.cleanupPending.value &&
          attemptedSource != null &&
          retireFailedReusableSource(episode, attemptedSource!)) {
        final resume = player.wantsToPlay;
        await player.start(
          (cancel) =>
              resolveEpisodeSource(episode, cancel, definition: definition),
          autoplay: resume,
          initialPositionMs: initialPositionMs,
          episodeId: episode.videoId,
        );
        if (!_isCurrentEpisodeSwitch(generation)) {
          await player.stop();
          return;
        }
      }
      // 回退仍属于同一个队列目标，新的切集/退出使它失效。缓存的原地址/密钥仅在内存。
      if (!player.firstFrame.value &&
          fallbackSource != null &&
          !player.cleanupPending.value) {
        await player.start(
          (cancel) => fallbackSource.isLocal
              ? resolveEpisodeSource(
                  episode,
                  cancel,
                  definition: fallbackSource.definition,
                )
              : Future.value(fallbackSource),
          autoplay: requestedAutoplay,
          initialPositionMs: initialPositionMs,
          episodeId: episode.videoId,
        );
        if (!_isCurrentEpisodeSwitch(generation)) await player.stop();
      }
    } catch (_) {
      if (_isCurrentEpisodeSwitch(generation)) {
        player.message.value = '切换剧集失败，请重试';
      }
    }
  }

  Future<ShortplayPlaybackController?>? takePreparedPlayback(
    ShortplayEpisode episode, {
    String? definition,
  }) => null;

  bool retireFailedReusableSource(
    ShortplayEpisode episode,
    ShortplayMediaSource source,
  ) => false;

  Future<ShortplayMediaSource> resolveEpisodeSource(
    ShortplayEpisode episode,
    CancelToken cancel, {
    String? definition,
  }) => definition == null
      ? _api.resolve(episode, cancelToken: cancel)
      : _api is ShortplayQualityApi
      ? (_api as ShortplayQualityApi).resolveQuality(
          episode,
          definition: definition,
          cancelToken: cancel,
        )
      : Future.error(const ShortplayApiException('当前来源不支持清晰度切换'));

  void _finishEpisodeSwitch(Future<void> pending, int generation) {
    if (!identical(_episodeSwitchFuture, pending)) return;
    _episodeSwitchFuture = null;
    if (generation == _episodeSwitchGeneration) {
      isSwitchingEpisode.value = false;
    }
  }

  Future<void> stopPlayback() async {
    _resumeEpisode = null;
    _resumePosition = 0;
    _resumePlaying = false;
    _episodeSwitchGeneration++;
    isSwitchingEpisode.value = false;
    final switching = _episodeSwitchFuture;
    await playback.value?.stop();
    await switching;
  }

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final player = playback.value;
    if (player == null) return;
    final future = state == AppLifecycleState.resumed
        ? player.onForeground()
        : player.onBackground();
    future.catchError((Object error) {
      player.message.value = '后台播放状态恢复失败，请重试';
    });
  }

  final series = <ShortplaySeries>[].obs;
  final episodes = <ShortplayEpisode>[].obs;
  final selectedSeries = Rxn<ShortplaySeries>();
  final isLoadingCatalog = false.obs,
      isLoadingEpisodes = false.obs,
      isResolving = false.obs;
  final catalogMessage = ''.obs,
      episodeMessage = ''.obs,
      resourceMessage = ''.obs;
  final selectedEpisode = Rxn<ShortplayEpisode>();
  ShortplayApi? _apiClient;
  ShortplayApi get _api => _apiClient ??= createShortplayApi();

  /// 子路由复用同一客户端，弹幕仍使用自己的请求取消令牌。
  ShortplayApi get apiClient => _api;
  CancelToken? _catalogCancel, _episodeCancel, _resourceCancel;
  int _catalogGeneration = 0, _episodeGeneration = 0, _resourceGeneration = 0;
  bool get canRequest => canCheckNative && !_closed && isVisible.value;
  void _cancel(CancelToken? token) {
    if (token != null && !token.isCancelled) token.cancel();
  }

  void _cancelResource({bool clearSelection = true}) {
    _resourceGeneration++;
    _cancel(_resourceCancel);
    _resourceCancel = null;
    isResolving.value = false;
    resourceMessage.value = '';
    if (clearSelection) selectedEpisode.value = null;
  }

  void _cancelData() {
    _catalogGeneration++;
    _episodeGeneration++;
    _cancel(_catalogCancel);
    _cancel(_episodeCancel);
    _cancelResource();
    _catalogCancel = null;
    _episodeCancel = null;
    isLoadingCatalog.value = false;
    isLoadingEpisodes.value = false;
  }

  String _safeError(Object error, String stage) =>
      error is ShortplayApiException ? error.message : '$stage失败，请重试';
  Future<void> loadCatalog() async {
    if (!canRequest || hasPlayback || isSwitchingEpisode.value) return;
    _cancelData();
    final generation = ++_catalogGeneration;
    final token = _catalogCancel = CancelToken();
    selectedSeries.value = null;
    episodes.clear();
    episodeMessage.value = '';
    isLoadingCatalog.value = true;
    catalogMessage.value = '';
    try {
      final result = await _api.fetchSeries(cancelToken: token);
      if (!canRequest ||
          token.isCancelled ||
          generation != _catalogGeneration) {
        return;
      }
      series.assignAll(result);
      if (result.isEmpty) catalogMessage.value = '暂无短剧，可稍后重新加载';
    } catch (error) {
      if (canRequest &&
          !token.isCancelled &&
          generation == _catalogGeneration) {
        catalogMessage.value = _safeError(error, '目录');
      }
    } finally {
      if (!_closed && generation == _catalogGeneration) {
        isLoadingCatalog.value = false;
        _catalogCancel = null;
      }
    }
  }

  Future<void> loadEpisodes(ShortplaySeries series) async {
    if (!canRequest || hasPlayback || isSwitchingEpisode.value) return;
    _cancel(_episodeCancel);
    _cancelResource();
    final generation = ++_episodeGeneration;
    final token = _episodeCancel = CancelToken();
    selectedSeries.value = series;
    episodes.clear();
    episodeMessage.value = '';
    isLoadingEpisodes.value = true;
    try {
      final api = _api;
      final ShortplayEpisodeDirectory? directory = api is ShortplayDirectoryApi
          ? await (api as ShortplayDirectoryApi).fetchEpisodeDirectory(
              series.id,
              cancelToken: token,
            )
          : null;
      final result =
          directory?.episodes ??
          await api.fetchEpisodes(series.id, cancelToken: token);
      if (!canRequest ||
          token.isCancelled ||
          generation != _episodeGeneration) {
        return;
      }
      if (directory != null) {
        selectedSeries.value = directory.mergeSeries(series);
      }
      episodes.assignAll(result);
      if (result.isEmpty) episodeMessage.value = '暂无可用剧集';
    } catch (error) {
      if (canRequest &&
          !token.isCancelled &&
          generation == _episodeGeneration) {
        episodeMessage.value = _safeError(error, '剧集');
      }
    } finally {
      if (!_closed && generation == _episodeGeneration) {
        isLoadingEpisodes.value = false;
        _episodeCancel = null;
      }
    }
  }

  Future<void> returnToCatalog() async {
    try {
      await stopPlayback();
    } catch (error) {
      playback.value?.message.value = '清理未完成，请重试停止后返回目录';
      return;
    }
    _episodeGeneration++;
    _cancel(_episodeCancel);
    _episodeCancel = null;
    _cancelResource();
    isLoadingEpisodes.value = false;
    selectedSeries.value = null;
    episodes.clear();
    episodeMessage.value = '';
  }

  Future<void> checkEpisode(ShortplayEpisode episode) async {
    if (!canRequest ||
        hasPlayback ||
        isSwitchingEpisode.value ||
        episode.seriesId != selectedSeries.value?.id ||
        !episodes.any((e) => e.videoId == episode.videoId)) {
      return;
    }
    _cancelResource();
    final generation = ++_resourceGeneration;
    final token = _resourceCancel = CancelToken();
    selectedEpisode.value = episode;
    isResolving.value = true;
    resourceMessage.value = '正在解析播放资源…';
    final timer = Stopwatch()..start();
    try {
      final source = await _api.resolve(episode, cancelToken: token);
      if (!canRequest ||
          token.isCancelled ||
          generation != _resourceGeneration) {
        return;
      }
      // 本步骤只保留安全摘要，不保存播放地址、解密 key 或完整 source。
      resourceMessage.value =
          '解析成功 · 编码：${source.codec} · 耗时：${timer.elapsedMilliseconds} 毫秒';
    } catch (error) {
      if (canRequest &&
          !token.isCancelled &&
          generation == _resourceGeneration) {
        resourceMessage.value = _safeError(error, '解析');
      }
    } finally {
      timer.stop();
      if (!_closed && generation == _resourceGeneration) {
        isResolving.value = false;
        _resourceCancel = null;
      }
    }
  }

  final isVisible = false.obs;
  final isChecking = false.obs;
  final capabilities = Rxn<NativeCapabilities>();
  final checkMessage = ''.obs;
  final nativeReady = false.obs;
  bool _closed = false;
  int _generation = 0;
  Future<void>? _checkFuture;

  /// 原生解密播放只支持 Android / iOS；构建模式不再限制入口与播放。
  bool get canCheckNative =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> enterTab() async {
    if (_closed) return;
    await _leaveFuture;
    await _checkFuture;
    if (_closed) return;
    isVisible.value = true;
    final episode = _resumeEpisode;
    if (episode != null && canPlayMobile && !hasPlayback) {
      await playEpisode(episode, resume: true);
    }
  }

  Future<void> prepareToLeaveTab() {
    if (_leaveFuture != null) return _leaveFuture!;
    isVisible.value = false;
    _generation++;
    _episodeSwitchGeneration++;
    isSwitchingEpisode.value = false;
    final player = playback.value;
    if (player != null && player.hasSession) {
      _resumePosition = player.positionMs.value;
      _resumePlaying = player.wantsToPlay;
    }
    _cancelData();
    final pending = _leave();
    _leaveFuture = pending;
    pending.then(
      (_) {
        _leaveFuture = null;
      },
      onError: (Object error, StackTrace stack) {
        _leaveFuture = null;
      },
    );
    return pending;
  }

  Future<void> _leave() async {
    final switching = _episodeSwitchFuture;
    await playback.value?.stop();
    await switching;
    await _checkFuture;
  }

  Future<void> close() async {
    _closed = true;
    isVisible.value = false;
    _generation++;
    _episodeSwitchGeneration++;
    isSwitchingEpisode.value = false;
    _cancelData();
    final switching = _episodeSwitchFuture;
    await playback.value?.stop();
    await switching;
    await _checkFuture;
    _apiClient?.dispose();
    _apiClient = null;
  }

  Future<void> checkNativeLibraries() async {
    if (!canCheckNative ||
        _closed ||
        !isVisible.value ||
        isLoadingCatalog.value ||
        isLoadingEpisodes.value ||
        isResolving.value ||
        isSwitchingEpisode.value ||
        hasPlayback) {
      return;
    }
    if (_checkFuture != null) return _checkFuture;
    final generation = ++_generation;
    isChecking.value = true;
    capabilities.value = null;
    nativeReady.value = false;
    checkMessage.value = '正在检查原生库…';
    final pending = _runCheck(generation);
    _checkFuture = pending;
    try {
      await pending;
    } finally {
      _checkFuture = null;
      if (!_closed) {
        isChecking.value = false;
        if (generation != _generation) checkMessage.value = '';
      }
    }
  }

  bool _isCurrent(int generation) =>
      !_closed && isVisible.value && generation == _generation;

  Future<void> _runCheck(int generation) async {
    try {
      if (ShortplayPlatformPolicy.isDesktop(
        platform: defaultTargetPlatform,
        isWeb: kIsWeb,
      )) {
        initializeShortplayDesktop();
        if (!_isCurrent(generation)) return;
        nativeReady.value = true;
        checkMessage.value = '桌面播放器已准备';
        return;
      }
      final result = await _native.probe();
      if (!_isCurrent(generation)) return;
      capabilities.value = result;
      // 中转已移除，播放只依赖解密库；签名库不再参与门禁。
      if (!result.cryptoAvailable) {
        checkMessage.value = '解密库不可用，请检查安装包完整性';
        return;
      }
      nativeReady.value = true;
      checkMessage.value = '解密库加载通过';
      if (kDebugMode) {
        debugPrint(
          '短剧原生自检：crypto=${result.cryptoAvailable} abi=${result.abi} pageSize=${result.pageSize}',
        );
      }
    } catch (_) {
      if (_isCurrent(generation)) checkMessage.value = '原生库检查失败，请重试';
    }
  }

  @override
  void onClose() {
    _closed = true;
    WidgetsBinding.instance.removeObserver(this);
    _generation++;
    _episodeSwitchGeneration++;
    isSwitchingEpisode.value = false;
    isVisible.value = false;
    _cancelData();
    playback.value?.stop().catchError((Object error) {
      playback.value?.message.value = "退出清理失败";
    });
    _apiClient?.dispose();
    _apiClient = null;
    super.onClose();
  }
}
