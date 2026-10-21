import 'dart:async';

import 'package:flutter/foundation.dart';

enum PlaybackSleepMode { off, deadline, endOfEpisode }

enum PlaybackSleepTrigger { deadline, endOfEpisode }

abstract interface class PlaybackSleepTicker {
  void cancel();
}

typedef PlaybackSleepNow = DateTime Function();
typedef PlaybackSleepTickerFactory =
    PlaybackSleepTicker Function(Duration interval, VoidCallback callback);
typedef PlaybackSleepExpired =
    Future<void> Function(PlaybackSleepTrigger trigger);

class PlaybackSleepTimer extends ChangeNotifier {
  PlaybackSleepTimer({
    required PlaybackSleepExpired onExpired,
    PlaybackSleepNow? now,
    PlaybackSleepTickerFactory? tickerFactory,
  }) : _onExpired = onExpired,
       _now = now ?? DateTime.now,
       _tickerFactory = tickerFactory ?? _createTicker;

  static const Duration minDuration = Duration(minutes: 1);
  static const Duration maxDuration = Duration(minutes: 180);

  final PlaybackSleepExpired _onExpired;
  final PlaybackSleepNow _now;
  final PlaybackSleepTickerFactory _tickerFactory;

  PlaybackSleepMode _mode = PlaybackSleepMode.off;
  DateTime? _deadline;
  int _playbackGeneration = 0;
  PlaybackSleepTicker? _ticker;
  bool _isExpiring = false;
  bool _isDisposed = false;

  PlaybackSleepMode get mode => _mode;
  DateTime? get deadline => _deadline;
  bool get isActive => _mode != PlaybackSleepMode.off;
  bool get isDeadline => _mode == PlaybackSleepMode.deadline;
  bool get isEndOfEpisode => _mode == PlaybackSleepMode.endOfEpisode;

  Duration get remaining {
    final target = _deadline;
    if (_mode != PlaybackSleepMode.deadline || target == null) {
      return Duration.zero;
    }
    final value = target.difference(_now());
    return value.isNegative ? Duration.zero : value;
  }

  String get statusText {
    if (_mode == PlaybackSleepMode.endOfEpisode) {
      return '本集结束后关闭';
    }
    if (_mode == PlaybackSleepMode.deadline) {
      final value = remaining;
      final totalSeconds = (value.inMilliseconds / 1000).ceil();
      final hours = totalSeconds ~/ 3600;
      final minutes = ((totalSeconds ~/ 60) % 60).toString().padLeft(2, '0');
      final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
      return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
    }
    return '未开启';
  }

  void startDuration(Duration duration, {required int playbackGeneration}) {
    if (duration < minDuration || duration > maxDuration) {
      throw RangeError.range(
        duration.inMinutes,
        minDuration.inMinutes,
        maxDuration.inMinutes,
        'duration.inMinutes',
      );
    }
    _ensureUsable();
    _stopTicker();
    _playbackGeneration = playbackGeneration;
    _deadline = _now().add(duration);
    _mode = PlaybackSleepMode.deadline;
    _ticker = _tickerFactory(const Duration(seconds: 1), _handleTick);
    notifyListeners();
  }

  void startEndOfEpisode({required int playbackGeneration}) {
    _ensureUsable();
    _stopTicker();
    _playbackGeneration = playbackGeneration;
    _deadline = null;
    _mode = PlaybackSleepMode.endOfEpisode;
    notifyListeners();
  }

  void updatePlaybackGeneration(int playbackGeneration) {
    _playbackGeneration = playbackGeneration;
  }

  Future<void> reconcile() async {
    if (_isDisposed ||
        _mode != PlaybackSleepMode.deadline ||
        _deadline == null ||
        _now().isBefore(_deadline!)) {
      return;
    }
    await _expire(PlaybackSleepTrigger.deadline);
  }

  Future<bool> consumeEpisodeCompletion({
    required int playbackGeneration,
  }) async {
    if (_isDisposed ||
        _mode != PlaybackSleepMode.endOfEpisode ||
        playbackGeneration != _playbackGeneration) {
      return false;
    }
    await _expire(PlaybackSleepTrigger.endOfEpisode);
    return true;
  }

  void cancel() {
    if (_isDisposed || !isActive) return;
    _stopTicker();
    _mode = PlaybackSleepMode.off;
    _deadline = null;
    notifyListeners();
  }

  void _handleTick() {
    if (_isDisposed || _mode != PlaybackSleepMode.deadline) return;
    if (_deadline != null && !_now().isBefore(_deadline!)) {
      unawaited(_expire(PlaybackSleepTrigger.deadline));
      return;
    }
    notifyListeners();
  }

  Future<void> _expire(PlaybackSleepTrigger trigger) async {
    if (_isDisposed || _isExpiring || !isActive) return;
    _isExpiring = true;
    _stopTicker();
    _mode = PlaybackSleepMode.off;
    _deadline = null;
    notifyListeners();
    try {
      await _onExpired(trigger);
    } finally {
      _isExpiring = false;
    }
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  void _ensureUsable() {
    if (_isDisposed) {
      throw StateError('PlaybackSleepTimer 已销毁');
    }
  }

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _stopTicker();
    _mode = PlaybackSleepMode.off;
    _deadline = null;
    super.dispose();
  }

  static PlaybackSleepTicker _createTicker(
    Duration interval,
    VoidCallback callback,
  ) {
    return _DartPlaybackSleepTicker(
      Timer.periodic(interval, (_) => callback()),
    );
  }
}

class _DartPlaybackSleepTicker implements PlaybackSleepTicker {
  _DartPlaybackSleepTicker(this._timer);

  final Timer _timer;

  @override
  void cancel() => _timer.cancel();
}
