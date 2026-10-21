import 'dart:async';
import 'dart:math' as math;
import 'package:get/get.dart';
import '../../../services/shortplay/shortplay_player_environment.dart';
import 'shortplay_playback_controller.dart';

/// 页面手势及平台交互的唯一所有者；平台写入串行合并，恢复等待迟到写入。
class ShortplayInteractionController {
  ShortplayInteractionController({
    required ShortplayPlayerEnvironment environment,
    required ShortplayPlaybackController? Function() player,
    required String? Function() episodeId,
  }) : _environment = environment,
       _player = player,
       _episodeId = episodeId;
  final ShortplayPlayerEnvironment _environment;
  final ShortplayPlaybackController? Function() _player;
  final String? Function() _episodeId;
  final controlsVisible = true.obs, gestureActive = false.obs;
  final isLandscape = false.obs, changingOrientation = false.obs;
  final seekPreviewMs = RxnInt(), levelKind = RxnString();
  final levelValue = .5.obs, notice = ''.obs;
  Timer? _controlsTimer, _noticeTimer;
  bool _closed = false,
      _paging = false,
      _levelReady = false,
      _foreground = true;
  int _gestureToken = 0, _seekBase = 0, _seekDuration = 0;
  double _seekWidth = 1,
      _seekDelta = 0,
      _levelHeight = 1,
      _levelDelta = 0,
      _levelBase = .5;
  String? _gestureEpisode;
  bool _seekWasPlaying = false;
  int _seekIntentRevision = 0;
  double? _brightnessTarget, _volumeTarget;
  bool? _orientationTarget;
  Future<void>? _brightnessWrite, _volumeWrite, _orientationWrite, _closing;
  bool get canGesture {
    final p = _player();
    return !_closed &&
        _foreground &&
        !changingOrientation.value &&
        p != null &&
        p.firstFrame.value &&
        !p.isBusy.value &&
        !p.cleanupPending.value;
  }

  void showControls({bool keep = false}) {
    if (_closed || !_foreground) return;
    _controlsTimer?.cancel();
    controlsVisible.value = true;
    if (!keep && (_player()?.playing.value ?? false)) {
      _controlsTimer = Timer(const Duration(seconds: 4), () {
        if (!_closed && !gestureActive.value) controlsVisible.value = false;
      });
    }
  }

  void toggleControls() {
    if (_closed || !_foreground) return;
    if (gestureActive.value) {
      showControls(keep: true);
    } else if (controlsVisible.value) {
      _controlsTimer?.cancel();
      controlsVisible.value = false;
    } else {
      showControls(keep: !(_player()?.playing.value ?? false));
    }
  }

  void _active() => gestureActive.value =
      _paging || seekPreviewMs.value != null || levelKind.value != null;
  void setPaging(bool value) {
    if (_closed) return;
    _paging = value;
    _active();
  }

  void beginSeek(double width) {
    if (!canGesture || width <= 0) return;
    endGesture();
    final p = _player()!;
    if (p.durationMs.value <= 0) return;
    _gestureEpisode = _episodeId();
    _seekBase = p.positionMs.value;
    _seekWasPlaying = p.wantsToPlay;
    _seekIntentRevision = p.intentRevision;
    _seekDuration = p.durationMs.value;
    _seekWidth = width;
    _seekDelta = 0;
    seekPreviewMs.value = _seekBase;
    showControls(keep: true);
    _active();
  }

  void updateSeek(double dx) {
    if (_closed || seekPreviewMs.value == null) return;
    _seekDelta += dx;
    seekPreviewMs.value =
        (_seekBase + _seekDelta / _seekWidth * math.min(_seekDuration, 90000))
            .round()
            .clamp(0, _seekDuration);
  }

  void previewSeek(int value) {
    if (!_closed && seekPreviewMs.value != null) {
      seekPreviewMs.value = value.clamp(0, _seekDuration);
    }
  }

  Future<void> finishSeek() async {
    final token = _gestureToken;
    final target = seekPreviewMs.value, id = _gestureEpisode;
    final p = _player();
    final wasPlaying = _seekWasPlaying, revision = _seekIntentRevision;
    // 先提交定位再结束手势，防止播完事件在定位前自动切集。
    try {
      if (target != null &&
          canGesture &&
          id == _episodeId() &&
          p?.renderEpisodeId.value == id) {
        await p!.seek(Duration(milliseconds: target));
        // 拖动期间自然播完后，定位到片中仍恢复原意图；显式暂停/后台优先。
        if (token == _gestureToken &&
            canGesture &&
            wasPlaying &&
            p.intentRevision == revision &&
            !p.playing.value &&
            target < p.durationMs.value) {
          await p.play();
        }
      }
    } catch (_) {
      if (token == _gestureToken && !_closed) _error('定位失败，请重试');
    } finally {
      if (token == _gestureToken && !_closed) {
        endGesture();
        showControls();
      }
    }
  }

  Future<void> beginLevel({
    required bool brightness,
    required double height,
  }) async {
    if (!canGesture || height <= 0) return;
    endGesture();
    final token = ++_gestureToken;
    _gestureEpisode = _episodeId();
    _levelHeight = height;
    _levelDelta = 0;
    _levelReady = false;
    levelKind.value = brightness ? '亮度' : '音量';
    _active();
    showControls(keep: true);
    try {
      final value = brightness
          ? await _environment.readBrightness()
          : await _environment.readVolume();
      if (_closed || token != _gestureToken) return;
      _levelBase = value.clamp(0.0, 1.0);
      _levelReady = true;
      _applyLevel();
    } catch (_) {
      if (!_closed && token == _gestureToken) {
        _error('无法读取${brightness ? '亮度' : '音量'}');
        endGesture();
      }
    }
  }

  void updateLevel(double dy) {
    if (_closed || levelKind.value == null || _gestureEpisode != _episodeId()) {
      return;
    }
    _levelDelta -= dy / _levelHeight;
    if (_levelReady) _applyLevel();
  }

  void _applyLevel() {
    final value = (_levelBase + _levelDelta).clamp(0.0, 1.0);
    levelValue.value = value;
    if (_levelDelta == 0) return;
    if (levelKind.value == '亮度') {
      _brightnessTarget = value;
      _brightnessWrite ??= _writeLevel(
        true,
      ).whenComplete(() => _brightnessWrite = null);
    } else {
      _volumeTarget = value;
      _volumeWrite ??= _writeLevel(
        false,
      ).whenComplete(() => _volumeWrite = null);
    }
  }

  Future<void> _writeLevel(bool brightness) async {
    while (!_closed && _foreground) {
      final value = brightness ? _brightnessTarget : _volumeTarget;
      if (value == null) break;
      if (brightness) {
        _brightnessTarget = null;
      } else {
        _volumeTarget = null;
      }
      try {
        if (brightness) {
          await _environment.setBrightness(value);
        } else {
          await _environment.setVolume(value);
        }
      } catch (_) {
        _error('调节${brightness ? '亮度' : '音量'}失败');
      }
    }
  }

  void endGesture() {
    _gestureToken++;
    _levelReady = false;
    seekPreviewMs.value = null;
    levelKind.value = null;
    _active();
  }

  void setForeground(bool value) {
    if (_closed) return;
    _foreground = value;
    if (!value) {
      _paging = false;
      endGesture();
      _brightnessTarget = _volumeTarget = null;
      _controlsTimer?.cancel();
    } else {
      showControls(keep: !(_player()?.playing.value ?? false));
    }
  }

  Future<void> setLandscape(bool value) {
    if (_closed) return Future.value();
    endGesture();
    showControls();
    _orientationTarget = value;
    return _orientationWrite ??= _writeOrientation().whenComplete(
      () => _orientationWrite = null,
    );
  }

  Future<void> _writeOrientation() async {
    changingOrientation.value = true;
    try {
      while (!_closed && _orientationTarget != null) {
        final value = _orientationTarget!;
        _orientationTarget = null;
        await _environment.setLandscape(value);
        if (!_closed) isLandscape.value = value;
      }
    } catch (_) {
      _error('屏幕方向切换失败，请重试');
    } finally {
      if (!_closed) changingOrientation.value = false;
    }
  }

  void _error(String text) {
    if (_closed) return;
    notice.value = text;
    _noticeTimer?.cancel();
    _noticeTimer = Timer(const Duration(seconds: 2), () {
      if (!_closed) notice.value = '';
    });
  }

  Future<void> close() {
    if (_closing != null) return _closing!;
    _closed = true;
    endGesture();
    _controlsTimer?.cancel();
    _noticeTimer?.cancel();
    _brightnessTarget = _volumeTarget = null;
    _orientationTarget = null;
    final future = _restore();
    _closing = future;
    future.catchError((Object error) {
      _closing = null;
    });
    return future;
  }

  Future<void> _restore() async {
    await Future.wait([
      if (_brightnessWrite != null) _brightnessWrite!,
      if (_volumeWrite != null) _volumeWrite!,
      if (_orientationWrite != null) _orientationWrite!,
    ]);
    await _environment.restore();
  }
}
