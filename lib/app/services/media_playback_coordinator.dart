import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../app_session.dart';

class VideoMediaMetadata {
  const VideoMediaMetadata({
    required this.id,
    required this.title,
    this.album,
    this.artUri,
  });

  final String id;
  final String title;
  final String? album;
  final Uri? artUri;
}

abstract interface class VideoMediaPlaybackDelegate {
  String get ownerId;
  VideoMediaMetadata get metadata;
  bool get isPlaying;
  Duration get position;
  Duration get duration;
  Duration get bufferedPosition;
  double get speed;

  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> onSystemStopRequested();
}

/// 短剧后台仅展示续播入口时，保留媒体互斥权并禁止系统直接播放。
abstract interface class VideoSystemControlPolicy {
  bool get systemControlsEnabled;
}

typedef MediaAudioHandlerInitializer = Future<SwitchAudioHandler> Function();
typedef MediaAudioSessionInitializer = Future<void> Function();

class MediaPlaybackCoordinator extends GetxService {
  MediaPlaybackCoordinator({
    bool? isMobilePlatform,
    MediaAudioHandlerInitializer? handlerInitializer,
    MediaAudioSessionInitializer? audioSessionInitializer,
  }) : _isMobilePlatform =
           isMobilePlatform ??
           (!kIsWeb && (Platform.isIOS || Platform.isAndroid)),
       _handlerInitializer = handlerInitializer,
       _audioSessionInitializer = audioSessionInitializer;

  final bool _isMobilePlatform;
  final MediaAudioHandlerInitializer? _handlerInitializer;
  final MediaAudioSessionInitializer? _audioSessionInitializer;

  SwitchAudioHandler? _switchHandler;
  VideoMediaAudioHandler? _videoHandler;
  AudioHandler? _musicHandler;
  AudioHandler? _activeAudiobookHandler;
  AudioHandler? _activeTtsHandler;
  AudioSession? _audioSession;
  StreamSubscription<AudioInterruptionEvent>? _interruptionSubscription;
  StreamSubscription<void>? _becomingNoisySubscription;
  bool _initializationAttempted = false;
  bool _isReady = false;
  final _videoOwnerChanges = StreamController<String?>.broadcast();

  bool get isMobilePlatform => _isMobilePlatform;
  bool get isReady => !_isMobilePlatform || _isReady;
  String? get activeVideoOwnerId => _videoHandler?.delegate.ownerId;
  Stream<String?> get videoOwnerStream => _videoOwnerChanges.stream;

  void _setVideoHandler(VideoMediaAudioHandler? handler) {
    final previousOwner = activeVideoOwnerId;
    _videoHandler = handler;
    if (previousOwner != activeVideoOwnerId && !_videoOwnerChanges.isClosed) {
      _videoOwnerChanges.add(activeVideoOwnerId);
    }
  }

  Future<void> initialize() async {
    if (_initializationAttempted) return;
    _initializationAttempted = true;
    if (!_isMobilePlatform) {
      _isReady = true;
      return;
    }

    try {
      _switchHandler =
          await (_handlerInitializer?.call() ??
              AudioService.init(
                builder: SwitchAudioHandler.new,
                config: const AudioServiceConfig(
                  androidNotificationChannelId:
                      'com.zhenhe.app.media.channel.playback',
                  androidNotificationChannelName: '帧盒文音媒体播放',
                  androidNotificationIcon: 'drawable/ic_stat_media_playback',
                  androidNotificationOngoing: false,
                  androidStopForegroundOnPause: false,
                ),
              ));
      if (_audioSessionInitializer != null) {
        await _audioSessionInitializer();
      } else {
        await _configureAudioSession();
      }
      _isReady = true;
    } catch (error, stackTrace) {
      _isReady = false;
      logger.e('初始化系统媒体会话失败: $error');
      logger.d(stackTrace.toString());
    }
  }

  Future<void> _configureAudioSession() async {
    final session = await AudioSession.instance;
    _audioSession = session;
    await session.configure(const AudioSessionConfiguration.music());
    _interruptionSubscription = session.interruptionEventStream.listen((event) {
      if (!event.begin || event.type == AudioInterruptionType.duck) return;
      unawaited(_pauseActiveHandler());
    });
    _becomingNoisySubscription = session.becomingNoisyEventStream.listen((_) {
      unawaited(_pauseActiveHandler());
    });
  }

  void registerMusicHandler(AudioHandler handler) {
    _musicHandler = handler;
  }

  Future<bool> activateMusic(AudioHandler handler) async {
    _musicHandler = handler;
    await _pauseTts();
    final audiobook = _activeAudiobookHandler;
    if (audiobook != null) {
      await audiobook.pause();
      _activeAudiobookHandler = null;
    }
    if (!_isMobilePlatform) return true;
    if (!_isReady || _switchHandler == null) return false;

    final videoHandler = _videoHandler;
    if (videoHandler != null) {
      await videoHandler.delegate.onSystemStopRequested();
      videoHandler.publishIdle();
      _setVideoHandler(null);
    }
    _switchHandler!.inner = handler;
    await _audioSession?.setActive(true);
    return true;
  }

  Future<void> deactivateMusic(AudioHandler handler) async {
    if (_musicHandler != handler) return;
    if (_isMobilePlatform && _switchHandler?.inner == handler) {
      _switchHandler!.inner = BaseAudioHandler();
      await _audioSession?.setActive(false);
    }
  }

  Future<bool> activateVideo(VideoMediaPlaybackDelegate delegate) async {
    await _pauseTts();
    final audiobook = _activeAudiobookHandler;
    if (audiobook != null) {
      await audiobook.pause();
      _activeAudiobookHandler = null;
    }
    if (!_isMobilePlatform) return true;
    if (!_isReady || _switchHandler == null) return false;

    final previous = _videoHandler;
    if (previous != null) {
      if (previous.delegate.ownerId == delegate.ownerId) {
        previous.syncState();
        await _audioSession?.setActive(true);
        return true;
      }
      await previous.delegate.onSystemStopRequested();
      previous.publishIdle();
    }

    final musicHandler = _musicHandler;
    if (musicHandler != null && _switchHandler!.inner == musicHandler) {
      await musicHandler.pause();
    }

    final handler = VideoMediaAudioHandler(
      delegate,
      onStopped: deactivateVideo,
    );
    _setVideoHandler(handler);
    _switchHandler!.inner = handler;
    handler.syncState();
    await _audioSession?.setActive(true);
    return true;
  }

  Future<bool> activateAudiobook(AudioHandler handler) async {
    await _pauseTts();
    if (_activeAudiobookHandler != handler) {
      await _activeAudiobookHandler?.pause();
    }
    final video = _videoHandler;
    if (video != null) {
      await video.delegate.onSystemStopRequested();
      video.publishIdle();
      _setVideoHandler(null);
    }
    if (_musicHandler != null &&
        (!_isMobilePlatform || _switchHandler?.inner == _musicHandler)) {
      await _musicHandler!.pause();
    }
    if (_isMobilePlatform && (!_isReady || _switchHandler == null)) {
      return false;
    }
    _activeAudiobookHandler = handler;
    if (_isMobilePlatform) {
      _switchHandler!.inner = handler;
      await _audioSession?.setActive(true);
    }
    return true;
  }

  Future<void> deactivateAudiobook(AudioHandler handler) async {
    if (_activeAudiobookHandler != handler) return;
    _activeAudiobookHandler = null;
    if (_isMobilePlatform && _switchHandler?.inner == handler) {
      _switchHandler!.inner = BaseAudioHandler();
      await _audioSession?.setActive(false);
    }
  }

  Future<void> _pauseTts() async {
    final active = _activeTtsHandler;
    if (active == null) return;
    _activeTtsHandler = null;
    await active.pause();
  }

  Future<bool> activateTts(AudioHandler handler) async {
    if (_activeTtsHandler != handler) await _pauseTts();
    final audiobook = _activeAudiobookHandler;
    if (audiobook != null) {
      await audiobook.pause();
      _activeAudiobookHandler = null;
    }
    final video = _videoHandler;
    if (video != null) {
      await video.delegate.onSystemStopRequested();
      video.publishIdle();
      _setVideoHandler(null);
    }
    final music = _musicHandler;
    if (music != null &&
        music.playbackState.value.playing &&
        (!_isMobilePlatform || _switchHandler?.inner == music)) {
      await music.pause();
    }
    if (_isMobilePlatform && (!_isReady || _switchHandler == null)) {
      return false;
    }
    _activeTtsHandler = handler;
    if (_isMobilePlatform) {
      _switchHandler!.inner = handler;
      await _audioSession?.setActive(true);
    }
    return true;
  }

  Future<void> deactivateTts(AudioHandler handler) async {
    if (_activeTtsHandler != handler) return;
    _activeTtsHandler = null;
    if (_isMobilePlatform && _switchHandler?.inner == handler) {
      _switchHandler!.inner = BaseAudioHandler();
      await _audioSession?.setActive(false);
    }
  }

  void syncVideo(String ownerId) {
    final handler = _videoHandler;
    if (handler?.delegate.ownerId != ownerId) return;
    handler!.syncState();
  }

  Future<void> deactivateVideo(String ownerId) async {
    final handler = _videoHandler;
    if (handler?.delegate.ownerId != ownerId) return;
    handler!.publishIdle();
    _setVideoHandler(null);
    if (_isMobilePlatform && _switchHandler?.inner == handler) {
      _switchHandler!.inner = BaseAudioHandler();
      await _audioSession?.setActive(false);
    }
  }

  Future<void> _pauseActiveHandler() async {
    final handler = _isMobilePlatform ? _switchHandler?.inner : null;
    if (handler != null) {
      await handler.pause();
    }
  }

  @override
  void onClose() {
    unawaited(_interruptionSubscription?.cancel());
    unawaited(_becomingNoisySubscription?.cancel());
    _videoHandler?.publishIdle();
    _setVideoHandler(null);
    unawaited(_videoOwnerChanges.close());
    unawaited(_audioSession?.setActive(false));
    super.onClose();
  }
}

class VideoMediaAudioHandler extends BaseAudioHandler with SeekHandler {
  VideoMediaAudioHandler(this.delegate, {this.onStopped}) {
    mediaItem.add(_currentMediaItem());
  }

  final VideoMediaPlaybackDelegate delegate;
  final Future<void> Function(String ownerId)? onStopped;

  void syncState() {
    if (!_systemControlsEnabled) {
      publishIdle();
      return;
    }
    final playing = delegate.isPlaying;
    playbackState.add(
      PlaybackState(
        controls: [
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.stop,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1],
        processingState: AudioProcessingState.ready,
        playing: playing,
        updatePosition: delegate.position,
        bufferedPosition: delegate.bufferedPosition,
        speed: delegate.speed,
      ),
    );
    final currentItem = mediaItem.value;
    final updatedItem = _currentMediaItem();
    if (currentItem == null ||
        currentItem.id != updatedItem.id ||
        currentItem.title != updatedItem.title ||
        currentItem.album != updatedItem.album ||
        currentItem.artUri != updatedItem.artUri ||
        currentItem.duration != updatedItem.duration) {
      mediaItem.add(updatedItem);
    }
  }

  MediaItem _currentMediaItem() {
    final item = delegate.metadata;
    return MediaItem(
      id: item.id,
      title: item.title,
      album: item.album,
      artUri: item.artUri,
      duration: delegate.duration > Duration.zero ? delegate.duration : null,
    );
  }

  void publishIdle() {
    playbackState.add(
      playbackState.value.copyWith(
        processingState: AudioProcessingState.idle,
        playing: false,
        controls: const [],
        systemActions: const {},
        androidCompactActionIndices: const [],
        updatePosition: delegate.position,
      ),
    );
    mediaItem.add(null);
  }

  @override
  Future<void> play() async {
    if (!_systemControlsEnabled) return;
    await delegate.play();
    syncState();
  }

  bool get _systemControlsEnabled {
    final policy = delegate;
    return policy is! VideoSystemControlPolicy ||
        (policy as VideoSystemControlPolicy).systemControlsEnabled;
  }

  @override
  Future<void> pause() async {
    await delegate.pause();
    syncState();
  }

  @override
  Future<void> seek(Duration position) async {
    await delegate.seek(position);
    syncState();
  }

  @override
  Future<void> stop() async {
    await delegate.onSystemStopRequested();
    publishIdle();
    await onStopped?.call(delegate.ownerId);
  }

  @override
  Future<void> onTaskRemoved() => stop();

  @override
  Future<void> onNotificationDeleted() => stop();
}
