import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/music_navigation.dart';
import '../models/playlist_model.dart';
import '../models/track_model.dart';
import '../services/music_api_service.dart';
import '../services/music_storage_service.dart';
import 'music_player_controller.dart';

/// 音乐发现、资料库与搜索的页面状态。
///
/// 播放状态仍由 [MusicPlayerController] 独占，这里不会自动开始播放。
class MusicBrowseController extends GetxController {
  MusicBrowseController({
    MusicApiService? apiService,
    MusicStorageService? storageService,
  }) : _providedApiService = apiService,
       _providedStorageService = storageService;

  final MusicApiService? _providedApiService;
  final MusicStorageService? _providedStorageService;

  late final MusicApiService _apiService;
  late final MusicStorageService _storageService;

  final destination = MusicDestination.discover.obs;
  final isSearchVisible = false.obs;
  final selectedCollection = Rxn<MusicCollectionKind>();
  final selectedPlaylistId = RxnString();

  final searchController = TextEditingController();
  final searchFocusNode = FocusNode();
  final searchKeyword = ''.obs;
  final searchResults = <Track>[].obs;
  final isSearching = false.obs;
  final searchError = RxnString();

  final hotChart = Rxn<Map<String, dynamic>>();
  final newChart = Rxn<Map<String, dynamic>>();
  final soaringChart = Rxn<Map<String, dynamic>>();
  final originalChart = Rxn<Map<String, dynamic>>();
  final isChartsLoading = false.obs;
  final chartsError = RxnString();

  int _searchGeneration = 0;
  int _chartGeneration = 0;

  @override
  void onInit() {
    super.onInit();
    _apiService = _providedApiService ?? Get.find<MusicApiService>();
    _storageService =
        _providedStorageService ?? Get.find<MusicStorageService>();
    loadCharts();
  }

  @override
  void onClose() {
    _searchGeneration++;
    _chartGeneration++;
    searchController.dispose();
    searchFocusNode.dispose();
    super.onClose();
  }

  Map<String, bool> get enabledSources => _apiService.enabledSources;
  List<Track> get favorites => _storageService.favorites;
  List<Track> get playHistory => _storageService.playHistory;
  List<Playlist> get playlists => _storageService.playlists;
  List<String> get searchHistory => _storageService.searchHistory;

  void selectDestination(MusicDestination value) {
    destination.value = value;
    closeSearch();
  }

  void openCollection(MusicCollectionKind kind, {String? playlistId}) {
    destination.value = MusicDestination.library;
    selectedCollection.value = kind;
    selectedPlaylistId.value = playlistId;
    closeSearch();
  }

  void closeCollection() {
    selectedCollection.value = null;
    selectedPlaylistId.value = null;
  }

  void openSearch() {
    isSearchVisible.value = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!isClosed && !searchFocusNode.hasFocus) {
        searchFocusNode.requestFocus();
      }
    });
  }

  void closeSearch() {
    searchFocusNode.unfocus();
    isSearchVisible.value = false;
  }

  void clearSearch() {
    _searchGeneration++;
    searchController.clear();
    searchKeyword.value = '';
    searchResults.clear();
    searchError.value = null;
    isSearching.value = false;
  }

  Future<void> search([String? keyword]) async {
    final query = (keyword ?? searchController.text).trim();
    if (query.isEmpty) return;

    final generation = ++_searchGeneration;
    searchController.text = query;
    searchController.selection = TextSelection.collapsed(offset: query.length);
    searchFocusNode.unfocus();
    searchKeyword.value = query;
    searchError.value = null;
    searchResults.clear();
    isSearching.value = true;

    try {
      final sources = Map<String, bool>.from(_apiService.enabledSources);
      if (!sources.values.any((enabled) => enabled)) {
        if (generation == _searchGeneration) {
          searchResults.clear();
          searchError.value = '请至少启用一个音乐源';
        }
        return;
      }

      final results = await _apiService.search(
        query,
        sources: sources,
        onResults: (results) {
          if (generation != _searchGeneration || isClosed) return;
          searchResults.assignAll(results);
        },
      );
      if (generation != _searchGeneration || isClosed) return;
      searchResults.assignAll(results);
      _storageService.addSearchHistory(query);
    } catch (_) {
      if (generation != _searchGeneration || isClosed) return;
      searchResults.clear();
      searchError.value = '搜索失败，请稍后重试';
    } finally {
      if (generation == _searchGeneration && !isClosed) {
        isSearching.value = false;
      }
    }
  }

  Future<void> searchFromHistory(String keyword) async {
    openSearch();
    await search(keyword);
  }

  void removeSearchHistory(String keyword) {
    _storageService.removeSearchHistory(keyword);
  }

  void clearSearchHistory() {
    _storageService.clearSearchHistory();
  }

  void toggleSource(String source) {
    final current = _apiService.enabledSources[source] ?? false;
    _apiService.enabledSources[source] = !current;
  }

  Future<void> loadCharts() async {
    final generation = ++_chartGeneration;
    isChartsLoading.value = true;
    chartsError.value = null;

    try {
      final results = await Future.wait([
        _apiService.getSongChart('hot'),
        _apiService.getSongChart('new'),
        _apiService.getSongChart('soaring'),
        _apiService.getSongChart('original'),
      ]);
      if (generation != _chartGeneration || isClosed) return;

      hotChart.value = results[0];
      newChart.value = results[1];
      soaringChart.value = results[2];
      originalChart.value = results[3];
      if (results.every((chart) => chart == null)) {
        chartsError.value = '榜单暂时无法加载';
      }
    } catch (_) {
      if (generation != _chartGeneration || isClosed) return;
      chartsError.value = '榜单加载失败，请稍后重试';
    } finally {
      if (generation == _chartGeneration && !isClosed) {
        isChartsLoading.value = false;
      }
    }
  }
}
