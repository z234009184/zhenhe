import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';
import '../../../services/media_playback_coordinator.dart';
import '../models/track_model.dart';
import 'audio_handler.dart';

/// 播放模式枚举
enum PlayMode {
  /// 列表循环
  listLoop,

  /// 单曲循环
  singleLoop,

  /// 随机播放
  shuffle,
}

/// 音频播放服务
class MusicAudioService extends GetxService {
  MusicAudioService({
    AudioPlayer? player,
    MediaPlaybackCoordinator? mediaCoordinator,
  }) : _injectedPlayer = player,
       _injectedMediaCoordinator = mediaCoordinator;

  late final AudioPlayer _player;
  final AudioPlayer? _injectedPlayer;
  final MediaPlaybackCoordinator? _injectedMediaCoordinator;

  /// 音频服务处理器（仅移动端）
  MusicAudioHandler? _audioHandler;
  late final MediaPlaybackCoordinator _mediaCoordinator;
  final List<StreamSubscription<dynamic>> _playerSubscriptions = [];
  int _playGeneration = 0;
  int _completedGeneration = -1;
  bool _isClosing = false;

  /// AudioHandler 是否已初始化完成
  bool _audioHandlerReady = false;
  Future<void>? _audioHandlerInitialization;

  /// 当前播放的歌曲
  final currentTrack = Rx<Track?>(null);

  /// 播放状态
  final isPlaying = false.obs;

  /// 是否正在加载
  final isLoading = false.obs;

  /// 当前播放位置
  final position = Duration.zero.obs;

  /// 总时长
  final duration = Duration.zero.obs;

  /// 缓冲位置
  final bufferedPosition = Duration.zero.obs;

  /// 音量 (0.0 - 1.0)
  final volume = 1.0.obs;

  /// 播放模式
  final playMode = PlayMode.listLoop.obs;

  /// 播放列表
  final playlist = <Track>[].obs;

  /// 当前播放索引
  final currentIndex = 0.obs;

  /// 播放完成回调
  VoidCallback? onPlayCompleted;

  /// 下一曲回调（用于锁屏控制）
  VoidCallback? onSkipToNext;

  /// 上一曲回调（用于锁屏控制）
  VoidCallback? onSkipToPrevious;

  @override
  void onInit() {
    super.onInit();
    // Windows/Linux 平台使用 MediaKit 后端（替代不稳定的 just_audio_windows）
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux)) {
      JustAudioMediaKit.ensureInitialized();
    }
    _player = _injectedPlayer ?? AudioPlayer();
    _mediaCoordinator =
        _injectedMediaCoordinator ?? Get.find<MediaPlaybackCoordinator>();
    _setupListeners();
    _audioHandlerInitialization = _initAudioHandler();
  }

  /// 初始化音频服务处理器（仅移动端）
  Future<void> _initAudioHandler() async {
    try {
      _audioHandler = MusicAudioHandler(_player);
      _audioHandler!.onSkipToNext = () => onSkipToNext?.call();
      _audioHandler!.onSkipToPrevious = () => onSkipToPrevious?.call();
      _mediaCoordinator.registerMusicHandler(_audioHandler!);
      _audioHandlerReady = true;
      debugPrint('[MusicAudioService] AudioHandler 初始化成功');
    } catch (e) {
      debugPrint('[MusicAudioService] AudioHandler 初始化失败: $e');
    }
  }

  @override
  void onClose() {
    _isClosing = true;
    _playGeneration++;
    unawaited(_disposeAudioResources());
    super.onClose();
  }

  Future<void> _disposeAudioResources() async {
    try {
      await _player.stop();
    } catch (_) {}
    for (final subscription in _playerSubscriptions) {
      await subscription.cancel();
    }
    _playerSubscriptions.clear();
    final handler = _audioHandler;
    if (handler != null) {
      await handler.dispose();
      await _mediaCoordinator.deactivateMusic(handler);
    }
    await _player.dispose();
  }

  /// 设置监听器
  void _setupListeners() {
    // 播放状态监听
    _playerSubscriptions.add(
      _player.playerStateStream.listen((state) {
        if (_isClosing) return;
        isPlaying.value = state.playing;

        if (state.processingState == ProcessingState.loading ||
            state.processingState == ProcessingState.buffering) {
          isLoading.value = true;
        } else {
          isLoading.value = false;
        }

        // 同一个音源的 completed 事件只处理一次；系统媒体 Handler 仅负责广播。
        if (state.processingState == ProcessingState.completed &&
            _completedGeneration != _playGeneration) {
          _completedGeneration = _playGeneration;
          _handlePlayCompleted();
        }
      }),
    );

    // 位置监听
    _playerSubscriptions.add(
      _player.positionStream.listen((pos) {
        if (!_isClosing) position.value = pos;
      }),
    );

    // 时长监听
    _playerSubscriptions.add(
      _player.durationStream.listen((dur) {
        if (!_isClosing) duration.value = dur ?? Duration.zero;
      }),
    );

    // 缓冲位置监听
    _playerSubscriptions.add(
      _player.bufferedPositionStream.listen((pos) {
        if (!_isClosing) bufferedPosition.value = pos;
      }),
    );
  }

  /// 处理播放完成
  void _handlePlayCompleted() {
    onPlayCompleted?.call();
  }

  /// 当前代次的后台播放错误，仅通知展示层，不暴露媒体地址。
  VoidCallback? onPlaybackError;

  /// 选择新曲目时立即撤销旧准备任务，暂停旧音频并清空旧进度。
  Future<void> prepareTrack(Track track) async {
    final generation = ++_playGeneration;
    currentTrack.value = track;
    await _player.pause();
    if (generation != _playGeneration || _isClosing) return;
    position.value = Duration.zero;
    duration.value = Duration.zero;
    bufferedPosition.value = Duration.zero;
    isLoading.value = false;
  }

  /// 播放指定URL
  Future<void> play(String url, {Track? track}) async {
    final generation = ++_playGeneration;
    _completedGeneration = -1;
    try {
      if (_isClosing) return;
      final isLocalFile = _isLocalFilePath(url);
      final uri = Uri.tryParse(url.trim());
      if (!isLocalFile &&
          (uri == null ||
              (uri.scheme != 'http' && uri.scheme != 'https') ||
              uri.host.isEmpty)) {
        throw const FormatException('无效的音频地址');
      }
      isLoading.value = true;
      await _audioHandlerInitialization;
      if (generation != _playGeneration || _isClosing) return;
      if (_audioHandlerReady && _audioHandler != null) {
        await _mediaCoordinator.activateMusic(_audioHandler!);
      }
      if (generation != _playGeneration || _isClosing) return;

      if (track != null) {
        currentTrack.value = track;
        // 更新锁屏/通知栏信息
        if (_audioHandlerReady && _audioHandler != null) {
          debugPrint(
            '[MusicAudioService] 更新 MediaItem: ${track.title} - ${track.artist}',
          );
          await _audioHandler!.setCurrentTrack(track);
        } else {
          debugPrint('[MusicAudioService] AudioHandler 未就绪，跳过 MediaItem 更新');
        }
      }
      if (generation != _playGeneration || _isClosing) return;

      if (isLocalFile) {
        await _player.setFilePath(url);
      } else {
        await _player.setUrl(url);
      }
      if (generation != _playGeneration || _isClosing) return;

      // just_audio 的 play Future 会持续到暂停、停止或播放结束。
      // 这里已经完成媒体准备，发起播放后应立即返回，让歌曲级加载态及时结束；
      // 后续播放错误由后台 Future 自行收口。
      unawaited(
        _player.play().catchError((Object error, StackTrace stackTrace) {
          if (generation == _playGeneration && !_isClosing) {
            debugPrint('[MusicAudioService] 播放中断: ${error.runtimeType}');
            onPlaybackError?.call();
            isLoading.value = false;
            isPlaying.value = false;
          }
        }),
      );
      debugPrint('[MusicAudioService] 开始播放');
    } catch (e) {
      if (generation != _playGeneration || _isClosing) return;
      debugPrint('[MusicAudioService] Play error: $e');
      isLoading.value = false;
      isPlaying.value = false;
      rethrow;
    }
  }

  bool _isLocalFilePath(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return false;
    }
    return File(path).existsSync();
  }

  /// 暂停
  Future<void> pause() async {
    await _player.pause();
  }

  /// 恢复播放
  Future<void> resume() async {
    await _audioHandlerInitialization;
    if (_audioHandlerReady && _audioHandler != null) {
      await _mediaCoordinator.activateMusic(_audioHandler!);
    }
    await _player.play();
  }

  /// 切换播放/暂停
  Future<void> togglePlayPause() async {
    if (isPlaying.value) {
      await pause();
    } else {
      await resume();
    }
  }

  /// 停止
  Future<void> stop() async {
    _playGeneration++;
    _completedGeneration = -1;
    await _player.stop();
    currentTrack.value = null;
    // 清除锁屏/通知栏信息
    _audioHandler?.clearMediaItem();
    if (_audioHandler != null) {
      await _mediaCoordinator.deactivateMusic(_audioHandler!);
    }
  }

  /// 跳转到指定位置
  Future<void> seek(Duration position) async {
    await _player.seek(position);
  }

  /// 跳转到指定百分比位置
  Future<void> seekToPercent(double percent) async {
    if (duration.value.inMilliseconds > 0) {
      final pos = Duration(
        milliseconds: (duration.value.inMilliseconds * percent).round(),
      );
      await seek(pos);
    }
  }

  /// 设置音量
  Future<void> setVolume(double vol) async {
    volume.value = vol.clamp(0.0, 1.0);
    await _player.setVolume(volume.value);
  }

  /// 设置播放模式
  void setPlayMode(PlayMode mode) {
    playMode.value = mode;

    // 设置just_audio的循环模式
    switch (mode) {
      case PlayMode.singleLoop:
        _player.setLoopMode(LoopMode.one);
        _player.setShuffleModeEnabled(false);
        break;
      case PlayMode.shuffle:
        _player.setLoopMode(LoopMode.all);
        _player.setShuffleModeEnabled(true);
        break;
      case PlayMode.listLoop:
        _player.setLoopMode(LoopMode.off);
        _player.setShuffleModeEnabled(false);
        break;
    }
  }

  /// 切换播放模式
  void togglePlayMode() {
    switch (playMode.value) {
      case PlayMode.listLoop:
        setPlayMode(PlayMode.singleLoop);
        break;
      case PlayMode.singleLoop:
        setPlayMode(PlayMode.shuffle);
        break;
      case PlayMode.shuffle:
        setPlayMode(PlayMode.listLoop);
        break;
    }
  }

  /// 获取播放模式图标
  String getPlayModeIcon() {
    switch (playMode.value) {
      case PlayMode.listLoop:
        return '🔁';
      case PlayMode.singleLoop:
        return '🔂';
      case PlayMode.shuffle:
        return '🔀';
    }
  }

  /// 获取播放模式名称
  String getPlayModeName() {
    switch (playMode.value) {
      case PlayMode.listLoop:
        return '列表循环';
      case PlayMode.singleLoop:
        return '单曲循环';
      case PlayMode.shuffle:
        return '随机播放';
    }
  }

  /// 获取播放进度百分比 (0.0 - 1.0)
  double get progressPercent {
    if (duration.value.inMilliseconds == 0) return 0.0;
    return position.value.inMilliseconds / duration.value.inMilliseconds;
  }

  /// 是否有音频正在播放或暂停中
  bool get hasAudio => currentTrack.value != null;

  /// 是否支持后台播放（仅移动端）
  static bool get supportsBackgroundPlayback {
    return !kIsWeb && (Platform.isIOS || Platform.isAndroid);
  }
}
