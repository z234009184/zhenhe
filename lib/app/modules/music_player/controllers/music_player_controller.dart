import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../models/track_model.dart';
import '../models/lyric_model.dart';
import '../models/music_navigation.dart';
import '../services/music_api_service.dart';
import '../services/music_audio_service.dart';
import '../services/music_storage_service.dart';

/// 音乐播放器主控制器
class MusicPlayerController extends GetxController {
  late final MusicApiService _apiService;
  late final MusicAudioService _audioService;
  late final MusicStorageService _storageService;

  // ==================== 播放状态 ====================

  /// 当前播放的歌曲
  Track? get currentTrack => _audioService.currentTrack.value;

  /// 是否正在播放
  bool get isPlaying => _audioService.isPlaying.value;

  /// 是否正在加载
  bool get isLoading =>
      playbackError.value == null &&
      (loadingTrackUid.value != null || _audioService.isLoading.value);

  /// 当前播放位置
  Duration get position => _audioService.position.value;

  /// 总时长
  Duration get duration => _audioService.duration.value;

  /// 播放进度百分比
  double get progressPercent => _audioService.progressPercent;

  /// 音量
  double get volume => _audioService.volume.value;

  /// 播放模式
  PlayMode get playMode => _audioService.playMode.value;

  // ==================== 播放列表 ====================

  /// 当前播放列表
  final playlist = <Track>[].obs;

  /// 当前播放索引
  final currentIndex = 0.obs;

  /// 正在解析详情或准备音频的歌曲 ID，仅用于歌曲级加载反馈。
  final loadingTrackUid = RxnString();

  /// 当前歌单ID（当type为playlist时）
  final currentPlaylistId = RxnString();

  /// 类型化的当前播放集合来源。
  final currentCollection = MusicCollectionKind.queue.obs;

  // ==================== 歌词状态 ====================

  /// 歌词列表
  final lyrics = <LyricLine>[].obs;

  /// 当前歌词索引
  final currentLyricIndex = 0.obs;

  /// 是否手动滚动歌词中
  final isManualScrolling = false.obs;

  /// 手动滚动定时器
  Timer? _manualScrollTimer;
  Worker? _positionWorker;
  int _playGeneration = 0;

  // ==================== UI状态 ====================

  /// 是否显示全屏播放器
  final showFullPlayer = false.obs;
  final showFullLyrics = false.obs;
  final playbackError = RxnString();

  /// 新歌曲准备期间不暴露上一首的进度。
  bool get isPreparingTrack => loadingTrackUid.value != null;
  bool get canSeek =>
      !isPreparingTrack &&
      playbackError.value == null &&
      duration > Duration.zero;

  // ==================== 初始化 ====================

  @override
  void onInit() {
    super.onInit();
    _initServices();
    _setupListeners();
    _loadPlayMode();
  }

  @override
  void onClose() {
    _playGeneration++;
    _manualScrollTimer?.cancel();
    _positionWorker?.dispose();
    _audioService.onPlayCompleted = null;
    _audioService.onPlaybackError = null;
    _audioService.onSkipToNext = null;
    _audioService.onSkipToPrevious = null;
    super.onClose();
  }

  void _initServices() {
    _apiService = Get.find<MusicApiService>();
    _audioService = Get.find<MusicAudioService>();
    _storageService = Get.find<MusicStorageService>();
  }

  void _setupListeners() {
    // 监听播放位置变化，更新歌词高亮
    _positionWorker = ever(
      _audioService.position,
      (_) => _updateLyricHighlight(),
    );

    _audioService.onPlaybackError = () {
      if (!isClosed) playbackError.value = '播放中断，请重试';
    };

    // 监听播放完成
    _audioService.onPlayCompleted = _handlePlayCompleted;

    // 锁屏控制回调（上一曲/下一曲）
    _audioService.onSkipToNext = () => _runPlaybackCommand(playNext);
    _audioService.onSkipToPrevious = () => _runPlaybackCommand(playPrevious);
  }

  void _loadPlayMode() {
    final mode = _storageService.getPlayMode();
    switch (mode) {
      case 'single':
        _audioService.setPlayMode(PlayMode.singleLoop);
        break;
      case 'shuffle':
        _audioService.setPlayMode(PlayMode.shuffle);
        break;
      default:
        _audioService.setPlayMode(PlayMode.listLoop);
    }
  }

  // ==================== 播放控制 ====================

  /// 播放指定歌曲
  Future<void> playTrack(Track track) async {
    final generation = ++_playGeneration;
    loadingTrackUid.value = track.uid;
    playbackError.value = null;
    resetLyricScroll();

    try {
      // 更新当前歌曲
      _audioService.currentTrack.value = track;

      // 加载歌词
      lyrics.clear();
      currentLyricIndex.value = -1;

      // 使上一次音频准备任务失效，避免详情加载期间旧音频继续启动。
      await _audioService.prepareTrack(track);
      if (generation != _playGeneration || isClosed) return;

      // 加载歌曲详情
      await _apiService.loadTrackDetails(track);
      if (generation != _playGeneration || isClosed) return;

      if (track.audioUrl == null) {
        playbackError.value = '无法获取音频链接，请重试';
        return;
      }

      _audioService.currentTrack.refresh();

      // 解析歌词
      if (track.lrc != null) {
        lyrics.value = LrcParser.parse(track.lrc);
      }

      // 开始播放
      await _audioService.play(track.audioUrl!, track: track);
      if (generation != _playGeneration || isClosed) return;

      // 添加播放历史
      _storageService.addPlayHistory(track);
    } catch (e) {
      if (generation != _playGeneration || isClosed) return;
      debugPrint('歌曲加载失败: ${e.runtimeType}');
      playbackError.value = '歌曲加载失败，请重试';
    } finally {
      if (generation == _playGeneration && loadingTrackUid.value == track.uid) {
        loadingTrackUid.value = null;
      }
    }
  }

  bool isTrackLoading(Track track) => loadingTrackUid.value == track.uid;

  /// 从类型化集合开始播放，并让本控制器继续独占播放队列。
  Future<void> playCollection(
    MusicCollectionKind kind,
    List<Track> tracks,
    int index, {
    String? playlistId,
  }) async {
    if (tracks.isEmpty) {
      Get.snackbar('提示', '播放列表为空');
      return;
    }

    currentCollection.value = kind;
    currentPlaylistId.value = playlistId;
    playlist.assignAll(List<Track>.of(tracks));
    currentIndex.value = index.clamp(0, tracks.length - 1);
    await playTrack(playlist[currentIndex.value]);
  }

  /// 搜索点击只在入口展开，异步结果不改变展示状态。
  Future<void> playSearchResults(List<Track> tracks, int index) async {
    if (tracks.isEmpty) return;
    openFullPlayer();
    await playCollection(
      MusicCollectionKind.searchResults,
      List<Track>.of(tracks),
      index,
    );
  }

  Future<void> retryCurrentTrack() async {
    final track = currentTrack;
    if (track != null && !isPreparingTrack) await playTrack(track);
  }

  /// 播放/暂停切换
  Future<void> togglePlayPause() async {
    if (isPreparingTrack) return;
    if (playbackError.value != null) {
      await retryCurrentTrack();
      return;
    }
    await _audioService.togglePlayPause();
  }

  /// 停止播放
  Future<void> stopPlayback() async {
    _playGeneration++;
    loadingTrackUid.value = null;
    playbackError.value = null;
    closeFullPlayer();
    await _audioService.stop();
  }

  /// 播放下一首
  Future<void> playNext() async {
    if (playlist.isEmpty) return;

    int nextIndex;
    switch (playMode) {
      case PlayMode.singleLoop:
        // 单曲循环时重新播放当前歌曲
        await _audioService.seek(Duration.zero);
        await _audioService.resume();
        return;
      case PlayMode.shuffle:
        // 随机播放
        if (playlist.length == 1) {
          nextIndex = 0;
        } else {
          do {
            nextIndex = Random().nextInt(playlist.length);
          } while (nextIndex == currentIndex.value);
        }
        break;
      case PlayMode.listLoop:
        nextIndex = (currentIndex.value + 1) % playlist.length;
        break;
    }

    currentIndex.value = nextIndex;
    await playTrack(playlist[nextIndex]);
  }

  /// 播放上一首
  Future<void> playPrevious() async {
    if (playlist.isEmpty) return;

    int prevIndex;
    switch (playMode) {
      case PlayMode.singleLoop:
        await _audioService.seek(Duration.zero);
        await _audioService.resume();
        return;
      case PlayMode.shuffle:
        if (playlist.length == 1) {
          prevIndex = 0;
        } else {
          do {
            prevIndex = Random().nextInt(playlist.length);
          } while (prevIndex == currentIndex.value);
        }
        break;
      case PlayMode.listLoop:
        prevIndex =
            (currentIndex.value - 1 + playlist.length) % playlist.length;
        break;
    }

    currentIndex.value = prevIndex;
    await playTrack(playlist[prevIndex]);
  }

  /// 处理播放完成
  void _handlePlayCompleted() {
    if (isPreparingTrack || playbackError.value != null) return;
    _runPlaybackCommand(playNext);
  }

  void _runPlaybackCommand(Future<void> Function() command) {
    unawaited(
      command().catchError((Object error, StackTrace stackTrace) {
        debugPrint('Playback command error: $error');
      }),
    );
  }

  /// 跳转到指定位置
  Future<void> seek(Duration position) async {
    await _audioService.seek(position);
  }

  /// 跳转到指定百分比位置
  Future<void> seekToPercent(double percent) async {
    await _audioService.seekToPercent(percent);
  }

  /// 设置音量
  Future<void> setVolume(double vol) async {
    await _audioService.setVolume(vol);
    _storageService.setVolume(vol);
  }

  /// 切换播放模式
  void togglePlayMode() {
    _audioService.togglePlayMode();

    // 保存设置
    switch (playMode) {
      case PlayMode.listLoop:
        _storageService.setPlayMode('list');
        break;
      case PlayMode.singleLoop:
        _storageService.setPlayMode('single');
        break;
      case PlayMode.shuffle:
        _storageService.setPlayMode('shuffle');
        break;
    }

    Get.snackbar(
      '播放模式',
      _audioService.getPlayModeName(),
      duration: const Duration(seconds: 1),
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  // ==================== 收藏功能 ====================

  /// 是否已收藏当前歌曲
  bool get isCurrentTrackFavorite {
    final track = currentTrack;
    return track != null && _storageService.isFavorite(track);
  }

  /// 切换当前歌曲收藏状态
  void toggleCurrentFavorite() {
    final track = currentTrack;
    if (track == null) return;

    final added = _storageService.toggleFavorite(track);
    Get.snackbar(
      added ? '已收藏' : '已取消收藏',
      track.title,
      duration: const Duration(seconds: 1),
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  /// 指定歌曲是否已收藏
  bool isFavorite(Track track) {
    return _storageService.isFavorite(track);
  }

  /// 切换指定歌曲收藏状态
  void toggleFavorite(Track track) {
    _storageService.toggleFavorite(track);
  }

  // ==================== 歌词功能 ====================

  /// 更新歌词高亮
  void _updateLyricHighlight() {
    if (lyrics.isEmpty || isPreparingTrack) return;

    final currentTime = position.inMilliseconds / 1000;
    final newIndex = LrcParser.getCurrentIndex(lyrics, currentTime);

    if (newIndex != currentLyricIndex.value) {
      currentLyricIndex.value = newIndex;
    }
  }

  /// 点击歌词跳转
  Future<void> seekToLyric(int index) async {
    if (index < 0 || index >= lyrics.length) return;

    final generation = _playGeneration;
    final time = lyrics[index].time;
    await _audioService.seek(Duration(milliseconds: (time * 1000).round()));
    if (generation != _playGeneration || isClosed) return;
    currentLyricIndex.value = index;
    resetLyricScroll();
  }

  /// 开始手动滚动歌词
  void startManualScroll() {
    isManualScrolling.value = true;
    _manualScrollTimer?.cancel();
  }

  /// 结束手动滚动歌词（3秒后恢复自动滚动）
  void endManualScroll() {
    _manualScrollTimer?.cancel();
    _manualScrollTimer = Timer(const Duration(seconds: 3), () {
      isManualScrolling.value = false;
      _updateLyricHighlight();
    });
  }

  // ==================== UI控制 ====================

  void resetLyricScroll() {
    _manualScrollTimer?.cancel();
    isManualScrolling.value = false;
  }

  void openLyrics() {
    resetLyricScroll();
    showFullLyrics.value = true;
  }

  void closeLyrics() {
    showFullLyrics.value = false;
    resetLyricScroll();
  }

  bool dismissPlayerLayer() {
    if (showFullLyrics.value) {
      closeLyrics();
      return true;
    }
    if (showFullPlayer.value) {
      closeFullPlayer();
      return true;
    }
    return false;
  }

  /// 打开全屏播放器
  void openFullPlayer() {
    closeLyrics();
    showFullPlayer.value = true;
  }

  /// 关闭全屏播放器
  void closeFullPlayer() {
    closeLyrics();
    showFullPlayer.value = false;
  }

  // ==================== 便捷访问 ====================

  /// 收藏列表
  List<Track> get favorites => _storageService.favorites;

  /// 播放历史
  List<Track> get playHistory => _storageService.playHistory;

  /// 搜索历史
  List<String> get searchHistoryList => _storageService.searchHistory;

  /// 歌单列表
  List get playlists => _storageService.playlists;

  /// 格式化当前位置
  String get positionText => LrcParser.formatDuration(position);

  /// 格式化总时长
  String get durationText => LrcParser.formatDuration(duration);

  /// 是否有音频
  bool get hasAudio => currentTrack != null;

  /// 播放模式图标
  String get playModeIcon => _audioService.getPlayModeIcon();

  /// 播放模式名称
  String get playModeName => _audioService.getPlayModeName();
}
