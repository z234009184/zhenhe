import 'dart:async';
import 'package:get/get.dart';
import '../../../common/video_player/playback_sleep_timer.dart';
import '../../../services/shortplay/shortplay_library_service.dart';
import 'shortplay_playback_controller.dart';

/// 路由持有设置和定时器；播放器仍是进度、原生会话及播放意图的唯一所有者。
class ShortplayPlaybackSettingsController {
  ShortplayPlaybackSettingsController({
    required ShortplayPlaybackController? Function() player,
    required Future<void> Function() stop,
    required Future<void> Function(String) changeQuality,
    this.library,
    PlaybackSleepNow? now,
  }) : _player = player,
       _stop = stop,
       _changeQuality = changeQuality {
    speed.value = library?.playbackSpeed ?? 1;
    sleepTimer = PlaybackSleepTimer(onExpired: _expire, now: now);
  }
  final ShortplayPlaybackController? Function() _player;
  final Future<void> Function() _stop;
  final Future<void> Function(String) _changeQuality;
  final ShortplayLibraryService? library;
  final speed = 1.0.obs, temporarySpeed = false.obs, sleepStopped = false.obs;
  final changingQuality = false.obs, notice = ''.obs;
  late final PlaybackSleepTimer sleepTimer;
  bool _closed = false, _foreground = true;
  int _episodeGeneration = 0, _speedGeneration = 0, _qualityGeneration = 0;
  Future<void>? _expiration;
  String? _episodeId;
  Future<void>? _speedCommands;
  bool get canChange =>
      !_closed &&
      _foreground &&
      !changingQuality.value &&
      (_player()?.firstFrame.value ?? false) &&
      !(_player()?.isBusy.value ?? true) &&
      !(_player()?.cleanupPending.value ?? true);
  List<String> get definitions =>
      _player()?.source.value?.definitions ?? const [];
  String get definition => _player()?.source.value?.definition ?? '';
  Future<void> applySpeed() async {
    await _player()?.setSpeed(speed.value);
  }

  void bindEpisode(String? id) {
    if (_closed || id == _episodeId) return;
    _episodeId = id;
    _episodeGeneration++;
    sleepTimer.updatePlaybackGeneration(_episodeGeneration);
    unawaited(endTemporarySpeed());
  }

  Future<void> setSpeed(double value) {
    if (_closed || !ShortplayLibraryService.speeds.contains(value)) {
      return Future.value();
    }
    final generation = ++_speedGeneration;
    temporarySpeed.value = false;
    return _command(() async {
      await _player()?.setSpeed(value);
      if (_closed || generation != _speedGeneration) return;
      await library?.savePlaybackSpeed(value);
      if (!_closed && generation == _speedGeneration) {
        speed.value = value;
        notice.value = '';
      }
    });
  }

  Future<void> _command(Future<void> Function() action) {
    Future<void> run() async {
      if (_closed) return;
      try {
        await action();
      } catch (_) {
        if (!_closed) notice.value = '倍速设置失败，请重试';
      }
    }

    final previous = _speedCommands;
    final pending = previous == null ? run() : previous.then((_) => run());
    _speedCommands = pending;
    pending.then((_) {
      if (identical(_speedCommands, pending)) _speedCommands = null;
    });
    return pending;
  }

  Future<void> beginTemporarySpeed() {
    if (!canChange || !(_player()?.playing.value ?? false)) {
      return Future.value();
    }
    temporarySpeed.value = true;
    return _command(() async {
      if (temporarySpeed.value) await _player()?.setSpeed(2);
    });
  }

  Future<void> endTemporarySpeed() {
    if (!temporarySpeed.value) return Future.value();
    temporarySpeed.value = false;
    return _command(() async {
      await _player()?.setSpeed(speed.value);
    });
  }

  Future<void> changeQuality(String value) async {
    if (!canChange || value == definition || !definitions.contains(value)) {
      return;
    }
    final generation = ++_qualityGeneration;
    changingQuality.value = true;
    notice.value = '';
    try {
      await endTemporarySpeed();
      if (_closed || sleepStopped.value || generation != _qualityGeneration) {
        return;
      }
      await _changeQuality(value);
      if (!_closed && definition != value) notice.value = '清晰度切换失败，已尝试恢复原档位';
    } catch (_) {
      if (!_closed) notice.value = '清晰度切换失败，请重试';
    } finally {
      if (!_closed) changingQuality.value = false;
    }
  }

  void startDuration(Duration value) {
    if (_closed) return;
    sleepStopped.value = false;
    sleepTimer.startDuration(value, playbackGeneration: _episodeGeneration);
  }

  void startEndOfEpisode() {
    if (_closed) return;
    sleepStopped.value = false;
    sleepTimer.startEndOfEpisode(playbackGeneration: _episodeGeneration);
  }

  Future<void> _expire(PlaybackSleepTrigger trigger) {
    if (_closed) return Future.value();
    sleepStopped.value = true;
    _qualityGeneration++;
    final wasTemporary = temporarySpeed.value;
    temporarySpeed.value = false;
    Future<void> stop() async {
      try {
        // 不等倍速回执：停止必须先取消会话及队列，防止到期后重新出声。
        await _stop();
        if (wasTemporary && !_closed) await _player()?.setSpeed(speed.value);
      } catch (_) {
        if (!_closed) notice.value = '定时停止清理失败，请重试';
      }
    }

    final pending = stop();
    _expiration = pending;
    pending.then((_) {
      if (identical(_expiration, pending)) _expiration = null;
    });
    return pending;
  }

  Future<void> reconcile() async {
    await sleepTimer.reconcile();
    await _expiration;
  }

  Future<bool> consumeCompletion(String id) async {
    await reconcile();
    if (_closed || sleepStopped.value) return true;
    if (id != _episodeId) return false;
    return sleepTimer.consumeEpisodeCompletion(
      playbackGeneration: _episodeGeneration,
    );
  }

  void resumeManually() {
    if (!_closed) sleepStopped.value = false;
  }

  Future<void> setForeground(bool foreground) async {
    _foreground = foreground;
    if (!foreground) await endTemporarySpeed();
    await reconcile();
  }

  Future<void> close() async {
    if (_closed) return;
    // 先失效回写资格，再让播放所有者停止；不等待已失效的倍速回执。
    _closed = true;
    temporarySpeed.value = false;
    _speedGeneration++;
    _qualityGeneration++;
    sleepTimer.dispose();
  }
}
