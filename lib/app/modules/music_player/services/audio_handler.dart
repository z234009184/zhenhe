import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import '../models/track_model.dart';

/// 自定义 AudioHandler，用于连接 audio_service 和 just_audio
class MusicAudioHandler extends BaseAudioHandler with SeekHandler {
  final AudioPlayer _player;

  /// 下一首回调
  VoidCallback? onSkipToNext;

  /// 上一首回调
  VoidCallback? onSkipToPrevious;

  final List<StreamSubscription<dynamic>> _subscriptions = [];

  MusicAudioHandler(this._player) {
    _setupListeners();
  }

  /// 设置监听器，将 just_audio 状态转换为 audio_service 状态
  void _setupListeners() {
    // 播放状态监听
    _subscriptions.add(
      _player.playerStateStream.listen((_) => _broadcastState()),
    );

    // 系统会按播放速度推算连续进度；只同步跳转、缓冲等真实播放事件，
    // 避免 UI 的高频位置采样反复刷新通知和跨平台通道。
    _subscriptions.add(
      _player.playbackEventStream.listen((_) => _broadcastState()),
    );
    _subscriptions.add(_player.speedStream.listen((_) => _broadcastState()));

    // 时长监听
    _subscriptions.add(
      _player.durationStream.listen((duration) {
        if (duration != null && mediaItem.value != null) {
          mediaItem.add(mediaItem.value!.copyWith(duration: duration));
        }
      }),
    );
  }

  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
  }

  /// 广播当前播放状态到系统
  void _broadcastState() {
    final playing = _player.playing;

    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.stop,
          MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 3],
        processingState: _mapProcessingState(_player.processingState),
        playing: playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
      ),
    );
  }

  /// 映射 just_audio 的处理状态到 audio_service 的状态
  AudioProcessingState _mapProcessingState(ProcessingState state) {
    switch (state) {
      case ProcessingState.idle:
        return AudioProcessingState.idle;
      case ProcessingState.loading:
        return AudioProcessingState.loading;
      case ProcessingState.buffering:
        return AudioProcessingState.buffering;
      case ProcessingState.ready:
        return AudioProcessingState.ready;
      case ProcessingState.completed:
        return AudioProcessingState.completed;
    }
  }

  /// 更新当前媒体项（用于锁屏和通知显示）
  Future<void> setCurrentTrack(Track track) async {
    debugPrint(
      '[AudioHandler] setCurrentTrack: ${track.title} - ${track.artist}',
    );
    debugPrint('[AudioHandler] cover: ${track.cover}');
    final item = MediaItem(
      id: track.uid,
      album: track.album,
      title: track.title,
      artist: track.artist,
      duration: _player.duration,
      artUri: _validArtUri(track.cover),
    );
    mediaItem.add(item);
    debugPrint('[AudioHandler] MediaItem added: ${item.title}');
  }

  Uri? _validArtUri(String? value) {
    final uri = Uri.tryParse(value?.trim() ?? '');
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return null;
    }
    return uri;
  }

  /// 清除媒体项
  void clearMediaItem() {
    mediaItem.add(null);
  }

  // ==================== audio_service 回调实现 ====================

  @override
  Future<void> play() async {
    await _player.play();
  }

  @override
  Future<void> pause() async {
    await _player.pause();
  }

  @override
  Future<void> stop() async {
    await _player.stop();
    clearMediaItem();
    // 广播停止状态
    playbackState.add(
      playbackState.value.copyWith(
        processingState: AudioProcessingState.idle,
        playing: false,
      ),
    );
  }

  @override
  Future<void> seek(Duration position) async {
    await _player.seek(position);
  }

  @override
  Future<void> skipToNext() async {
    onSkipToNext?.call();
  }

  @override
  Future<void> skipToPrevious() async {
    onSkipToPrevious?.call();
  }

  @override
  Future<void> setSpeed(double speed) async {
    await _player.setSpeed(speed);
  }
}
