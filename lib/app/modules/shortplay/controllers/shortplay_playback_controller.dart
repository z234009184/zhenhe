import '../../../services/shortplay/shortplay_playback_backend.dart';
import 'dart:async';
import 'package:get/get.dart';
import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import '../../../data/shortplay/shortplay_models.dart';
import '../../../services/media_playback_coordinator.dart';
import '../../../services/screen_awake_service.dart';

class ShortplayPlaybackController
    implements VideoMediaPlaybackDelegate, VideoSystemControlPolicy {
  ShortplayPlaybackController({
    required ShortplayPlayback native,
    Future<bool> Function()? acquire,
    Future<void> Function()? release,
    Future<void> Function(bool)? awake,
    this.firstFrameTimeout = const Duration(seconds: 30),
  }) : _native = native,
       _acquire = acquire,
       _release = release,
       _awake = awake;
  final ShortplayPlayback _native;
  final Future<bool> Function()? _acquire;
  final Future<void> Function()? _release;
  final Future<void> Function(bool)? _awake;
  final Duration firstFrameTimeout;
  final source = Rxn<ShortplayMediaSource>();
  final playbackSpeed = 1.0.obs;
  Future<void>? _speedWrites;
  int _speedRevision = 0;
  final textureId = RxnInt();
  final renderSurface = Rxn<ShortplayRenderSurface>();
  final volume = 1.0.obs;
  double _audibleVolume = 1;
  Future<void> setVolume(double value) async {
    if (!value.isFinite || _closing) return;
    final next = value.clamp(0.0, 1.0);
    final backend = _native;
    final handle = _handle;
    if (backend is! ShortplayPlaybackBackend) return;
    if (handle != null) await backend.setVolume(handle.playerId, next);
    if (_closing || _handle != handle) return;
    volume.value = next;
    if (next > 0) _audibleVolume = next;
  }

  Future<void> toggleMuted() =>
      setVolume(volume.value > 0 ? 0 : _audibleVolume);

  // 表面所属剧集与用户新选中的目标分开，清理确认前不把旧画面移到新页。
  final renderEpisodeId = RxnString();
  final playing = false.obs;
  final ended = false.obs;
  final completedEpisodeId = RxnString();
  bool _completedOnce = false;
  int _intentRevision = 0;
  int get intentRevision => _intentRevision;
  final firstFrame = false.obs;
  final lastFirstFrameMs = 0.obs;
  final lastSourceKind = ''.obs;
  final message = ''.obs;
  final isBusy = false.obs;
  final buffering = false.obs;
  final cleanupPending = false.obs;
  bool _cancelForCleanup = false;
  final positionMs = 0.obs, durationMs = 0.obs, bufferedMs = 0.obs;
  final aspectRatio = (9 / 16).obs;
  final resourceStats = <String, int>{}.obs;
  String title = '短剧验证';
  NativePlaybackHandle? _handle;
  CancelToken? _cancel;
  StreamSubscription<NativePlaybackEvent>? _subscription;
  Future<void>? _startFuture, _stopFuture;
  Completer<void>? _frame, _startAbort;
  Timer? _timer;
  int _generation = 0;
  String? _requestId;
  bool _inBackground = false, _pausedForCleanup = false;
  @override
  bool get systemControlsEnabled => !_inBackground && !_closing;
  bool _prepared = false;
  bool get isPrepared =>
      _prepared &&
      firstFrame.value &&
      !isBusy.value &&
      !cleanupPending.value &&
      !_closing;
  bool get supportsPreparation => _native is ShortplayMutedPlayback;
  ShortplayPlaybackController newPreparedController() =>
      ShortplayPlaybackController(
        native: _native,
        acquire: _acquire,
        release: _release,
        awake: _awake,
        firstFrameTimeout: firstFrameTimeout,
      );
  bool get wantsToPlay => _wantedPlay;
  bool _closing = false, _hasOwnership = false, _wantedPlay = false;
  bool get hasSession {
    final texture = textureId.value,
        busy = isBusy.value,
        pending = cleanupPending.value;
    return _handle != null || texture != null || busy || pending;
  }

  @override
  String get ownerId => 'shortplay-validation-${identityHashCode(this)}';
  @override
  VideoMediaMetadata get metadata =>
      VideoMediaMetadata(id: ownerId, title: title);
  @override
  bool get isPlaying => playing.value;
  @override
  Duration get position => Duration(milliseconds: positionMs.value);
  @override
  Duration get duration => Duration(milliseconds: durationMs.value);
  @override
  Duration get bufferedPosition => Duration(milliseconds: bufferedMs.value);
  @override
  double get speed => playbackSpeed.value;
  MediaPlaybackCoordinator? get _coordinator =>
      Get.isRegistered<MediaPlaybackCoordinator>()
      ? Get.find<MediaPlaybackCoordinator>()
      : null;
  Future<void> _setAwake(bool enabled) async {
    if (_prepared) return;
    if (_awake != null) {
      await _awake(enabled);
      return;
    }
    if (Get.isRegistered<ScreenAwakeService>()) {
      await Get.find<ScreenAwakeService>().setOwner(ownerId, enabled: enabled);
    }
  }

  void _sync() {
    if (!_prepared) _coordinator?.syncVideo(ownerId);
  }

  bool _current(int generation) => generation == _generation && !_closing;
  Future<void> start(
    Future<ShortplayMediaSource> Function(CancelToken) resolve, {
    bool autoplay = true,
    int initialPositionMs = 0,
    String? episodeId,
    bool prepared = false,
  }) {
    if (hasSession || _stopFuture != null) return Future.value();
    _closing = false;
    _pausedForCleanup = false;
    _cancelForCleanup = false;
    _prepared = prepared;
    _wantedPlay = autoplay && !prepared;
    _intentRevision++;
    isBusy.value = true;
    // 新会话不能沿用旧集时长裁剪续播，也不能把旧进度记到新集。
    positionMs.value = 0;
    durationMs.value = 0;
    bufferedMs.value = 0;
    renderEpisodeId.value = episodeId;
    ended.value = false;
    completedEpisodeId.value = null;
    _completedOnce = false;
    firstFrame.value = false;
    message.value = '正在解析并创建播放器…';
    final generation = ++_generation;
    final pending = _start(resolve, generation, initialPositionMs);
    _startFuture = pending;
    pending.then(
      (_) {
        if (identical(_startFuture, pending)) _startFuture = null;
      },
      onError: (Object e, StackTrace s) {
        if (identical(_startFuture, pending)) _startFuture = null;
      },
    );
    return pending;
  }

  Future<void> _start(
    Future<ShortplayMediaSource> Function(CancelToken) resolve,
    int generation,
    int initialPositionMs,
  ) async {
    final elapsed = Stopwatch()..start();
    final token = _cancel = CancelToken();
    try {
      // 原生签名等前置任务不一定响应 Dio 取消；切走后立即结束等待，
      // 迟到响应仍由 Future.any 接收，但不能再创建播放器或占用导航。
      final source = await Future.any<ShortplayMediaSource>([
        resolve(token),
        token.whenCancel.then<ShortplayMediaSource>((error) => throw error),
      ]);
      if (!_current(generation) || token.isCancelled) return;
      if (!_prepared) {
        _hasOwnership =
            await (_acquire?.call() ??
                _coordinator?.activateVideo(this) ??
                Future.value(false));
        if (!_hasOwnership) throw const ShortplayNativeException('无法取得媒体播放权');
      } else if (!supportsPreparation) {
        throw const ShortplayNativeException('当前播放器不支持静音预备');
      }
      if (!_current(generation)) return;
      final id = _requestId = '$ownerId-$generation';
      _frame = Completer<void>();
      _startAbort = Completer<void>();
      // 先订阅并登记 requestId，允许 created/首帧先于 create Future 到达。
      _subscription = _native.events.listen(
        (event) => _onEvent(event, generation),
        onError: (Object error) {
          if (_current(generation)) _failFrame('播放事件接收失败');
        },
      );
      _frame!.future.then<void>(
        (_) {},
        onError: (Object error, StackTrace stack) {},
      );
      _startAbort!.future.then<void>(
        (_) {},
        onError: (Object error, StackTrace stack) {},
      );
      _timer = Timer(firstFrameTimeout, () => _failFrame('首帧等待超时，请重试'));
      final native = _native;
      final creating = source.isLocal
          ? native is ShortplayLocalPlayback
                ? (native as ShortplayLocalPlayback).createLocal(
                    requestId: id,
                    generation: generation,
                    path: source.url.toFilePath(),
                  )
                : Future<NativePlaybackHandle>.error(
                    const ShortplayNativeException('当前播放器不支持本地缓存'),
                  )
          : native.create(
              requestId: id,
              generation: generation,
              url: source.url.toString(),
              keyHex: source.keyHex,
            );
      creating.then((handle) {
        if (!_current(generation)) {
          _native.dispose(handle.playerId).catchError((Object e) {
            message.value = '迟到资源清理失败，请重试';
          });
        }
      }, onError: (Object e, StackTrace s) {});
      final handle = await creating.timeout(firstFrameTimeout);
      if (!_current(generation)) {
        await _native.dispose(handle.playerId);
        return;
      }
      _handle = handle;
      if (_prepared) {
        await (_native as ShortplayMutedPlayback).setMuted(
          handle.playerId,
          true,
        );
      }
      if (!_current(generation)) return;
      this.source.value = source;
      if (speed != 1) await _native.setSpeed(handle.playerId, speed);
      if (!_current(generation)) return;
      textureId.value = handle.textureId;
      if (native is ShortplayPlaybackBackend) {
        renderSurface.value = native.surfaceFor(handle.playerId);
        await native.setVolume(handle.playerId, volume.value);
      } else {
        renderSurface.value = ShortplayRenderSurface(
          textureId: handle.textureId,
        );
      }
      // 暂停重建也需要先定位才能准备画面，不能等首帧后才恢复位置。
      if (initialPositionMs > 0) {
        await Future.any<void>([
          seek(
            Duration(milliseconds: initialPositionMs),
          ).timeout(firstFrameTimeout),
          _startAbort!.future,
        ]);
      }
      if (!_current(generation)) return;
      if (_wantedPlay && !_inBackground) await _native.play(handle.playerId);
      if (!_current(generation)) return;
      await _frame!.future;
      if (!_current(generation)) return;
      lastFirstFrameMs.value = elapsed.elapsedMilliseconds;
      lastSourceKind.value = source.isLocal
          ? '本地'
          : source.url.fragment.startsWith('danbo-prewarm-')
          ? '预热'
          : '普通';
      if (!kReleaseMode) {
        debugPrint(
          '短剧播放首帧：${lastSourceKind.value}，解析至首帧 ${lastFirstFrameMs.value} 毫秒',
        );
      }
      isBusy.value = false;
      message.value = '';
      _timer?.cancel();
      _timer = null;
      await _setAwake(playing.value);
      await refreshResourceStats();
    } catch (error) {
      // TODO(临时诊断)：定位报错后移除。
      if (kDebugMode) {
        final text = error is ShortplayNativeException
            ? error.message
            : error is DioException
            ? 'DioException ${error.type} ${error.response?.statusCode}'
            : error.toString().split('?').first;
        debugPrint(
          '[SPDIAG] start失败 current=${_current(generation)} '
          'prepared=$_prepared elapsed=${elapsed.elapsedMilliseconds}ms '
          'type=${error.runtimeType} $text',
        );
      }
      if (!_current(generation)) return;
      message.value = error is ShortplayNativeException
          ? error.message
          : '播放初始化失败，请重试';
      _generation++;
      _closing = true;
      cleanupPending.value = true;
      _cancelForCleanup = true;
      _timer?.cancel();
      _timer = null;
      try {
        if (_requestId != null) await _native.cancelCreate(_requestId!);
        await _releaseResources();
      } catch (_) {
        message.value = '播放失败且清理未完成，请重试停止';
      }
    } finally {
      elapsed.stop();
      _startAbort = null;
      if (generation == _generation || _closing) isBusy.value = false;
    }
  }

  /// 旧播放器已停止后接管现有原生会话；不重新创建纹理或重复请求媒体数据。
  Future<void> activatePrepared({
    required bool autoplay,
    required int initialPositionMs,
    required double speed,
  }) {
    if (!isPrepared) {
      return Future.error(const ShortplayNativeException('预备播放器尚未就绪'));
    }
    final generation = _generation;
    _wantedPlay = autoplay;
    _intentRevision++;
    final elapsed = Stopwatch()..start();
    Future<void> activate() async {
      _hasOwnership =
          await (_acquire?.call() ??
              _coordinator?.activateVideo(this) ??
              Future.value(false));
      if (!_current(generation)) return;
      if (!_hasOwnership) throw const ShortplayNativeException('无法取得媒体播放权');
      await setSpeed(speed);
      if (!_current(generation)) return;
      if (initialPositionMs > 0) {
        await seek(Duration(milliseconds: initialPositionMs));
      }
      if (!_current(generation)) return;
      _prepared = false;
      await (_native as ShortplayMutedPlayback).setMuted(
        _handle!.playerId,
        false,
      );
      if (!_current(generation) || _inBackground || !_wantedPlay) return;
      await play();
      if (!_current(generation)) return;
      lastSourceKind.value = '预备';
      lastFirstFrameMs.value = elapsed.elapsedMilliseconds;
      message.value = '';
    }

    final pending = activate();
    _startFuture = pending;
    pending.then(
      (_) {
        if (identical(_startFuture, pending)) _startFuture = null;
      },
      onError: (Object e, StackTrace s) {
        if (identical(_startFuture, pending)) _startFuture = null;
      },
    );
    return pending;
  }

  void _failFrame(String text) {
    if (_frame != null && !_frame!.isCompleted) {
      _frame!.completeError(ShortplayNativeException(text));
    }
    // 首帧可能先到，恢复定位仍在等待；停止/加载失败也要中止这段等待。
    if (_startAbort != null && !_startAbort!.isCompleted) {
      _startAbort!.completeError(ShortplayNativeException(text));
    }
  }

  void _onEvent(NativePlaybackEvent event, int generation) {
    if (!_current(generation) ||
        event.generation != generation ||
        event.requestId != _requestId ||
        (_handle != null && event.playerId != _handle!.playerId)) {
      return;
    }
    switch (event.type) {
      case 'firstFrame':
        firstFrame.value = true;
        if (_frame != null && !_frame!.isCompleted) _frame!.complete();
        break;
      case 'playing':
        playing.value = event.value == true;
        _sync();
        _setAwake(playing.value).catchError((Object e) {
          message.value = '常亮状态更新失败';
        });
        break;
      case 'buffering':
        buffering.value = event.value == true;
        break;
      case 'progress':
        if (event.value is Map) {
          final m = event.value as Map;
          positionMs.value = (m['positionMs'] as num?)?.toInt() ?? 0;
          durationMs.value = (m['durationMs'] as num?)?.toInt() ?? 0;
          bufferedMs.value = (m['bufferedMs'] as num?)?.toInt() ?? 0;
          _sync();
        }
        break;
      case 'videoSize':
        if (event.value is Map) {
          final m = event.value as Map;
          final w = (m['width'] as num?)?.toDouble() ?? 0,
              h = (m['height'] as num?)?.toDouble() ?? 0;
          if (w > 0 && h > 0) aspectRatio.value = w / h;
        }
        break;
      case 'completed':
        if (_completedOnce) break;
        _completedOnce = true;
        final advance =
            _wantedPlay && !_inBackground && firstFrame.value && !isBusy.value;
        ended.value = true;
        playing.value = false;
        _wantedPlay = false;
        _sync();
        _setAwake(false).catchError((Object e) {});
        if (advance) completedEpisodeId.value = renderEpisodeId.value;
        break;
      case 'error':
        final value = event.value;
        final code = value is Map ? value['code'] : null;
        final cause = value is Map ? value['causeCode'] : null;
        final detail = code is num
            ? '（错误代码 ${code.toInt()}${cause is num ? "，底层代码 ${cause.toInt()}" : ""}）'
            : '';
        final text = '原生播放器加载失败$detail，请重试';
        // TODO(临时诊断)：定位报错后移除。
        if (kDebugMode) {
          debugPrint(
            '[SPDIAG] 原生error $detail prepared=$_prepared '
            'busy=${isBusy.value} firstFrame=${firstFrame.value} '
            'pos=${positionMs.value}/${durationMs.value} '
            'buffered=${bufferedMs.value} kind=${source.value?.url.fragment.isNotEmpty == true ? "预热别名" : "普通"}',
          );
        }
        _failFrame(text);
        if (!isBusy.value) {
          message.value = text;
          stop().catchError((Object e) {
            message.value = '资源清理失败，请重试停止';
          });
        }
        break;
    }
  }

  @override
  Future<void> play() async {
    _intentRevision++;
    _wantedPlay = true;
    final h = _handle;
    final generation = _generation;
    if (h == null || _closing || _inBackground || _prepared) return;
    if (ended.value) {
      await seek(Duration.zero);
      if (!_current(generation) ||
          _inBackground ||
          !_wantedPlay ||
          _handle?.playerId != h.playerId) {
        return;
      }
      ended.value = false;
      completedEpisodeId.value = null;
      _completedOnce = false;
    }
    await _native.play(h.playerId);
    if (!_current(generation) ||
        _inBackground ||
        _handle?.playerId != h.playerId) {
      return;
    }
    await _setAwake(true);
    _sync();
  }

  Future<void> _pauseNative() async {
    final h = _handle;
    final generation = _generation;
    if (h != null && !_closing) await _native.pause(h.playerId);
    if (!_current(generation)) return;
    playing.value = false;
    await _setAwake(false);
    _sync();
  }

  @override
  Future<void> pause() async {
    _intentRevision++;
    _wantedPlay = false;
    completedEpisodeId.value = null;
    await _pauseNative();
  }

  @override
  Future<void> seek(Duration value) async {
    final h = _handle;
    final generation = _generation;
    if (h != null && !_closing) {
      final target = durationMs.value > 0
          ? value.inMilliseconds.clamp(0, durationMs.value)
          : value.inMilliseconds.clamp(0, 0x7fffffffffffffff);
      await _native.seek(h.playerId, target);
      if (_current(generation) && _handle?.playerId == h.playerId) {
        positionMs.value = target;
        if (durationMs.value > 0 && target < durationMs.value) {
          ended.value = false;
          completedEpisodeId.value = null;
          _completedOnce = false;
        }
      }
    }
  }

  Future<void> setSpeed(double value) {
    if (!value.isFinite || value < .5 || value > 2) {
      throw ArgumentError.value(value, 'speed');
    }
    final generation = _generation, h = _handle, revision = ++_speedRevision;
    final previousSpeed = speed;
    // 用户目标立即成为下一次创建的速度；旧会话回执不能丢掉跨集选择。
    playbackSpeed.value = value;
    if (h == null || _closing) {
      playbackSpeed.value = value;
      return Future.value();
    }
    Future<void> run() async {
      if (!_current(generation) || _handle != h) return;
      try {
        await _native.setSpeed(h.playerId, value);
      } catch (_) {
        if (_current(generation) && revision == _speedRevision) {
          playbackSpeed.value = previousSpeed;
          rethrow;
        }
        return;
      }
      if (_current(generation) && revision == _speedRevision) {
        playbackSpeed.value = value;
        _sync();
      }
    }

    final previous = _speedWrites;
    final pending = previous == null
        ? run()
        : previous.then(
            (_) => run(),
            onError: (Object e, StackTrace s) => run(),
          );
    _speedWrites = pending;
    void finished() {
      if (identical(_speedWrites, pending)) _speedWrites = null;
    }

    pending.then(
      (_) => finished(),
      onError: (Object e, StackTrace s) => finished(),
    );
    return pending;
  }

  Future<void> refreshResourceStats() async {
    resourceStats.assignAll(await _native.resourceStats());
  }

  @override
  Future<void> onSystemStopRequested() => stop();
  Future<void> onBackground() async {
    if (_inBackground) return;
    _inBackground = true;
    await _pauseNative();
  }

  Future<void> onForeground() async {
    _inBackground = false;
    if (_wantedPlay &&
        _hasOwnership &&
        !_closing &&
        (_acquire != null || _coordinator?.activeVideoOwnerId == ownerId)) {
      await play();
    }
  }

  Future<void> stop() {
    if (_stopFuture != null) return _stopFuture!;
    final pending = _stop();
    _stopFuture = pending;
    pending.then(
      (_) {
        _stopFuture = null;
      },
      onError: (Object e, StackTrace s) {
        _stopFuture = null;
      },
    );
    return pending;
  }

  Future<void> _stop() async {
    final elapsed = Stopwatch()..start();
    _closing = true;
    cleanupPending.value = true;
    _generation++;
    _wantedPlay = false;
    _intentRevision++;
    completedEpisodeId.value = null;
    if (_cancel != null && !_cancel!.isCancelled) _cancel!.cancel();
    _timer?.cancel();
    _timer = null;
    _failFrame('播放已取消');
    final h = _handle;
    if ((h == null || _cancelForCleanup) && _requestId != null) {
      _cancelForCleanup = true;
      await _native.cancelCreate(_requestId!);
    }
    if (h != null && !_pausedForCleanup && !_cancelForCleanup) {
      await _native.pause(h.playerId);
      _pausedForCleanup = true;
    }
    try {
      await _startFuture;
    } catch (_) {
      /* 交接失败仍须释放会话。 */
    }
    await _releaseResources();
    isBusy.value = false;
    if (kDebugMode) {
      debugPrint('短剧退出清理：${elapsed.elapsedMilliseconds} 毫秒');
    }
  }

  Future<void> _releaseResources() async {
    await _subscription?.cancel();
    _subscription = null;
    final h = _handle;
    if (h != null) {
      await _native.dispose(h.playerId);
      _handle = null;
      _pausedForCleanup = false;
    }
    // 确认原生释放成功后才拆掉 Dart 纹理，不吞清理异常。
    textureId.value = null;
    renderSurface.value = null;
    source.value = null;
    renderEpisodeId.value = null;
    playing.value = false;
    firstFrame.value = false;
    buffering.value = false;
    if (_hasOwnership) {
      await (_release?.call() ??
          _coordinator?.deactivateVideo(ownerId) ??
          Future.value());
      _hasOwnership = false;
    }
    await _setAwake(false);
    _requestId = null;
    _cancel = null;
    resourceStats.assignAll(await _native.resourceStats());
    cleanupPending.value = false;
    _cancelForCleanup = false;
    if (kDebugMode) {
      debugPrint(
        "短剧播放释放：${resourceStats.entries.map((e) => "${e.key}=${e.value}").join(",")}",
      );
    }
  }
}
