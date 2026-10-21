import 'dart:async';
import 'dart:io';
import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'shortplay_playback_backend.dart';

class ShortplayEngineEvent {
  const ShortplayEngineEvent(this.type, [this.value]);
  final String type;
  final Object? value;
}

/// 隔离真实引擎，便于验证取消、迟到事件和资源释放的契约。
abstract interface class ShortplayDesktopEngine {
  ShortplayRenderSurface get surface;
  Stream<ShortplayEngineEvent> get events;
  Future<void> open(String url, String key);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(int milliseconds);
  Future<void> setSpeed(double speed);
  Future<void> setVolume(double volume);
  Future<void> dispose();
}

void initializeShortplayDesktop() => MediaKit.ensureInitialized(
  libmpv: Platform.isMacOS ? '@rpath/Mpv.framework/Versions/A/Mpv' : null,
);

class DesktopShortplayPlayback implements ShortplayPlaybackBackend {
  DesktopShortplayPlayback({ShortplayDesktopEngine Function()? engineFactory})
    : _factory = engineFactory ?? MediaKitShortplayEngine.new;
  final ShortplayDesktopEngine Function() _factory;
  final _events = StreamController<NativePlaybackEvent>.broadcast();
  final _sessions = <int, _DesktopSession>{};
  int _next = 0;
  @override
  Stream<NativePlaybackEvent> get events => _events.stream;
  @override
  ShortplayRenderSurface? surfaceFor(int playerId) =>
      _sessions[playerId]?.engine.surface;

  @override
  Future<NativePlaybackHandle> create({
    required String requestId,
    required int generation,
    required String url,
    required String keyHex,
  }) async {
    if (_sessions.isNotEmpty) {
      throw const ShortplayNativeException('上一集尚未释放，请重试');
    }
    if (!RegExp(r'^[0-9a-fA-F]{32}$').hasMatch(keyHex)) {
      throw const ShortplayNativeException('内容密钥不可用');
    }
    final id = ++_next;
    final session = _DesktopSession(requestId, _factory());
    _sessions[id] = session;
    session.subscription = session.engine.events.listen(
      (e) {
        if (session.cancelled || !identical(_sessions[id], session)) return;
        _events.add(
          NativePlaybackEvent(
            requestId: requestId,
            generation: generation,
            playerId: id,
            type: e.type,
            value: e.value,
          ),
        );
      },
      onError: (Object _) {
        if (!session.cancelled) {
          _events.add(
            NativePlaybackEvent(
              requestId: requestId,
              generation: generation,
              playerId: id,
              type: 'error',
            ),
          );
        }
      },
    );
    try {
      await session.engine.open(url, keyHex);
      if (session.cancelled) throw const ShortplayNativeException('播放已取消');
      session.creating = false;
      return NativePlaybackHandle(id, null);
    } catch (_) {
      await dispose(id);
      throw const ShortplayNativeException('桌面播放器加载失败，请重试');
    }
  }

  @override
  Future<void> cancelCreate(String requestId) async {
    for (final entry in _sessions.entries.toList()) {
      if (entry.value.requestId == requestId) await dispose(entry.key);
    }
  }

  ShortplayDesktopEngine _engine(int id) {
    final session = _sessions[id];
    if (session == null || session.cancelled) {
      throw const ShortplayNativeException('播放会话已结束');
    }
    return session.engine;
  }

  @override
  Future<void> play(int playerId) => _engine(playerId).play();
  @override
  Future<void> pause(int playerId) => _engine(playerId).pause();
  @override
  Future<void> seek(int playerId, int positionMs) =>
      _engine(playerId).seek(positionMs);
  @override
  Future<void> setSpeed(int playerId, double speed) =>
      _engine(playerId).setSpeed(speed);
  @override
  Future<void> setVolume(int playerId, double volume) =>
      _engine(playerId).setVolume(volume.clamp(0.0, 1.0));
  @override
  Future<void> dispose(int playerId) async {
    final session = _sessions[playerId];
    if (session == null) return;
    if (session.disposing != null) return session.disposing!;
    session.cancelled = true;
    Future<void> release() async {
      await session.engine.pause();
      await session.subscription?.cancel();
      await session.engine.dispose();
      _sessions.remove(playerId);
    }

    final pending = release();
    session.disposing = pending;
    try {
      await pending;
    } finally {
      session.disposing = null;
    }
  }

  @override
  Future<Map<String, int>> resourceStats() async => {
    'activePlayers': _sessions.length,
    'pendingCreates': _sessions.values.where((s) => s.creating).length,
    'openStreams': _sessions.length,
    'activeRequests': _sessions.values.where((s) => s.creating).length,
    'activeTextures': _sessions.length,
  };
}

class _DesktopSession {
  _DesktopSession(this.requestId, this.engine);
  final String requestId;
  final ShortplayDesktopEngine engine;
  StreamSubscription<ShortplayEngineEvent>? subscription;
  bool cancelled = false, creating = true;
  Future<void>? disposing;
}

class MediaKitShortplayEngine implements ShortplayDesktopEngine {
  MediaKitShortplayEngine() {
    initializeShortplayDesktop();
    _player = Player(
      configuration: const PlayerConfiguration(logLevel: MPVLogLevel.error),
    );
    _video = VideoController(_player);
    void listen<T>(Stream<T> stream, void Function(T) action) =>
        _subscriptions.add(stream.listen(action));
    listen(_player.stream.playing, (v) => _emit('playing', v));
    listen(_player.stream.buffering, (v) => _emit('buffering', v));
    listen(_player.stream.completed, (v) {
      if (v) _emit('completed');
    });
    listen(_player.stream.error, (_) => _emit('error'));
    listen(_player.stream.position, (_) => _progress());
    listen(_player.stream.duration, (_) => _progress());
    listen(_player.stream.buffer, (_) => _progress());
    listen(_player.stream.width, (_) => _size());
    listen(_player.stream.height, (_) => _size());
    unawaited(
      _video.waitUntilFirstFrameRendered.then(
        (_) => _emit('firstFrame'),
        onError: (Object _) => _emit('error'),
      ),
    );
  }
  late final Player _player;
  late final VideoController _video;
  final _events = StreamController<ShortplayEngineEvent>.broadcast();
  final _subscriptions = <StreamSubscription<dynamic>>[];
  final _closed = Completer<void>();
  bool _disposed = false, _closing = false;
  @override
  ShortplayRenderSurface get surface => ShortplayRenderSurface(video: _video);
  @override
  Stream<ShortplayEngineEvent> get events => _events.stream;
  void _emit(String type, [Object? value]) {
    if (!_closing) _events.add(ShortplayEngineEvent(type, value));
  }

  void _progress() => _emit('progress', {
    'positionMs': _player.state.position.inMilliseconds,
    'durationMs': _player.state.duration.inMilliseconds,
    'bufferedMs': _player.state.buffer.inMilliseconds,
  });
  void _size() => _emit('videoSize', {
    'width': _player.state.width ?? 0,
    'height': _player.state.height ?? 0,
  });
  @override
  Future<void> open(String url, String key) async {
    final native = _player.platform as NativePlayer;
    await native.setProperty('demuxer-lavf-o', 'decryption_key=$key');
    if (_closing) return;
    await _player.open(Media(url), play: false);
  }

  @override
  Future<void> play() => _player.play();
  @override
  Future<void> pause() async {
    if (!_disposed) await _player.pause();
  }

  @override
  Future<void> seek(int milliseconds) async {
    // MediaKit.open 只确认 loadlist 命令，尚未保证媒体可定位。
    // 首帧后再恢复断点，避免初始化期间的 seek 被 libmpv 忽略。
    await Future.any([_video.waitUntilFirstFrameRendered, _closed.future]);
    if (!_closing) {
      await _player.seek(Duration(milliseconds: milliseconds));
    }
  }

  @override
  Future<void> setSpeed(double speed) => _player.setRate(speed);
  @override
  Future<void> setVolume(double volume) => _player.setVolume(volume * 100);
  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _closing = true;
    if (!_closed.isCompleted) _closed.complete();
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _player.dispose();
    await _events.close();
    _disposed = true;
  }
}
