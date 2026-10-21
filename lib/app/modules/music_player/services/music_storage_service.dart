import 'dart:convert';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '../models/track_model.dart';
import '../models/playlist_model.dart';

/// 音乐本地存储服务
class MusicStorageService extends GetxService {
  static const String _keyFavorites = 'music_favorites';
  static const String _keyPlaylists = 'music_playlists';
  static const String _keyPlayHistory = 'music_play_history';
  static const String _keySearchHistory = 'music_search_history';
  static const String _keyCurrentMode = 'app_mode'; // video / music
  static const String _keyPlayMode =
      'music_play_mode'; // list / single / shuffle
  static const String _keyVolume = 'music_volume';

  static const int maxPlayHistory = 100;
  static const int maxSearchHistory = 20;

  late final GetStorage _storage;

  /// 收藏列表
  final favorites = <Track>[].obs;

  /// 播放列表集合
  final playlists = <Playlist>[].obs;

  /// 播放历史
  final playHistory = <Track>[].obs;

  /// 搜索历史
  final searchHistory = <String>[].obs;

  @override
  void onInit() {
    super.onInit();
    _storage = GetStorage();
    _loadAll();
  }

  /// 加载所有数据
  void _loadAll() {
    _loadFavorites();
    _loadPlaylists();
    _loadPlayHistory();
    _loadSearchHistory();
  }

  // ==================== 收藏管理 ====================

  void _loadFavorites() {
    try {
      final data = _storage.read<String>(_keyFavorites);
      if (data != null) {
        final list = jsonDecode(data) as List;
        favorites.value = list
            .map((e) => Track.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (e) {
      print('Load favorites error: $e');
    }
  }

  void _saveFavorites() {
    try {
      final data = jsonEncode(favorites.map((e) => e.toJson()).toList());
      _storage.write(_keyFavorites, data);
    } catch (e) {
      print('Save favorites error: $e');
    }
  }

  /// 是否已收藏
  bool isFavorite(Track track) {
    return favorites.any((t) => t.uid == track.uid);
  }

  /// 切换收藏状态
  bool toggleFavorite(Track track) {
    final index = favorites.indexWhere((t) => t.uid == track.uid);
    if (index >= 0) {
      favorites.removeAt(index);
      _saveFavorites();
      return false;
    } else {
      favorites.insert(0, track);
      _saveFavorites();
      return true;
    }
  }

  /// 添加收藏
  void addFavorite(Track track) {
    if (!isFavorite(track)) {
      favorites.insert(0, track);
      _saveFavorites();
    }
  }

  /// 移除收藏
  void removeFavorite(Track track) {
    favorites.removeWhere((t) => t.uid == track.uid);
    _saveFavorites();
  }

  // ==================== 歌单管理 ====================

  void _loadPlaylists() {
    try {
      final data = _storage.read<String>(_keyPlaylists);
      if (data != null) {
        final list = jsonDecode(data) as List;
        playlists.value = list
            .map((e) => Playlist.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (e) {
      print('Load playlists error: $e');
    }
  }

  void _savePlaylists() {
    try {
      final data = jsonEncode(playlists.map((e) => e.toJson()).toList());
      _storage.write(_keyPlaylists, data);
    } catch (e) {
      print('Save playlists error: $e');
    }
  }

  /// 创建歌单
  Playlist createPlaylist(String name) {
    final id = 'pl-${DateTime.now().millisecondsSinceEpoch}';
    final playlist = Playlist(id: id, name: name);
    playlists.add(playlist);
    _savePlaylists();
    return playlist;
  }

  /// 删除歌单
  void deletePlaylist(String id) {
    playlists.removeWhere((p) => p.id == id);
    _savePlaylists();
  }

  /// 重命名歌单
  void renamePlaylist(String id, String newName) {
    final playlist = playlists.firstWhereOrNull((p) => p.id == id);
    if (playlist != null) {
      playlist.name = newName;
      playlist.updatedAt = DateTime.now();
      playlists.refresh();
      _savePlaylists();
    }
  }

  /// 向歌单添加歌曲
  bool addTrackToPlaylist(String playlistId, Track track) {
    final playlist = playlists.firstWhereOrNull((p) => p.id == playlistId);
    if (playlist != null && !playlist.containsTrack(track)) {
      playlist.addTrack(track);
      playlists.refresh();
      _savePlaylists();
      return true;
    }
    return false;
  }

  /// 从歌单移除歌曲
  void removeTrackFromPlaylist(String playlistId, Track track) {
    final playlist = playlists.firstWhereOrNull((p) => p.id == playlistId);
    if (playlist != null) {
      playlist.removeTrack(track);
      playlists.refresh();
      _savePlaylists();
    }
  }

  // ==================== 播放历史 ====================

  void _loadPlayHistory() {
    try {
      final data = _storage.read<String>(_keyPlayHistory);
      if (data != null) {
        final list = jsonDecode(data) as List;
        playHistory.value = list
            .map((e) => Track.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (e) {
      print('Load play history error: $e');
    }
  }

  void _savePlayHistory() {
    try {
      final data = jsonEncode(playHistory.map((e) => e.toJson()).toList());
      _storage.write(_keyPlayHistory, data);
    } catch (e) {
      print('Save play history error: $e');
    }
  }

  /// 添加播放历史
  void addPlayHistory(Track track) {
    // 移除已存在的相同歌曲
    playHistory.removeWhere((t) => t.uid == track.uid);
    // 添加到最前面
    playHistory.insert(0, track);
    // 限制数量
    if (playHistory.length > maxPlayHistory) {
      playHistory.removeRange(maxPlayHistory, playHistory.length);
    }
    _savePlayHistory();
  }

  /// 清空播放历史
  void clearPlayHistory() {
    playHistory.clear();
    _savePlayHistory();
  }

  // ==================== 搜索历史 ====================

  void _loadSearchHistory() {
    try {
      final data = _storage.read<String>(_keySearchHistory);
      if (data != null) {
        final list = jsonDecode(data) as List;
        searchHistory.value = list.cast<String>();
      }
    } catch (e) {
      print('Load search history error: $e');
    }
  }

  void _saveSearchHistory() {
    try {
      final data = jsonEncode(searchHistory);
      _storage.write(_keySearchHistory, data);
    } catch (e) {
      print('Save search history error: $e');
    }
  }

  /// 添加搜索历史
  void addSearchHistory(String keyword) {
    if (keyword.isEmpty) return;
    // 移除已存在的相同关键词
    searchHistory.remove(keyword);
    // 添加到最前面
    searchHistory.insert(0, keyword);
    // 限制数量
    if (searchHistory.length > maxSearchHistory) {
      searchHistory.removeRange(maxSearchHistory, searchHistory.length);
    }
    _saveSearchHistory();
  }

  /// 删除搜索历史项
  void removeSearchHistory(String keyword) {
    searchHistory.remove(keyword);
    _saveSearchHistory();
  }

  /// 清空搜索历史
  void clearSearchHistory() {
    searchHistory.clear();
    _saveSearchHistory();
  }

  // ==================== 应用模式 ====================

  /// 获取当前模式
  String getCurrentMode() {
    return _storage.read<String>(_keyCurrentMode) ?? 'video';
  }

  /// 设置当前模式
  void setCurrentMode(String mode) {
    _storage.write(_keyCurrentMode, mode);
  }

  /// 是否为音乐模式
  bool isMusicMode() {
    return getCurrentMode() == 'music';
  }

  // ==================== 播放设置 ====================

  /// 获取播放模式
  String getPlayMode() {
    return _storage.read<String>(_keyPlayMode) ?? 'list';
  }

  /// 设置播放模式
  void setPlayMode(String mode) {
    _storage.write(_keyPlayMode, mode);
  }

  /// 获取音量
  double getVolume() {
    return _storage.read<double>(_keyVolume) ?? 1.0;
  }

  /// 设置音量
  void setVolume(double volume) {
    _storage.write(_keyVolume, volume);
  }
}
