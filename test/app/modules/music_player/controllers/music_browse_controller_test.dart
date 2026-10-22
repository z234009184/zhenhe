import 'dart:async';

import 'package:zhenhe/app/modules/music_player/controllers/music_browse_controller.dart';
import 'package:zhenhe/app/modules/music_player/models/music_navigation.dart';
import 'package:zhenhe/app/modules/music_player/models/track_model.dart';
import 'package:zhenhe/app/modules/music_player/services/music_api_service.dart';
import 'package:zhenhe/app/modules/music_player/services/music_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(Get.reset);

  test('搜索只更新结果，不依赖播放器也不会自动播放', () async {
    final api = _FakeMusicApiService();
    final storage = _FakeMusicStorageService();
    final controller = MusicBrowseController(
      apiService: api,
      storageService: storage,
    );
    controller.onInit();

    await controller.search('夜曲');

    expect(controller.searchResults.single.title, '夜曲');
    expect(storage.recordedSearches, ['夜曲']);
    expect(Get.isRegistered<dynamic>(), isFalse);

    controller.onClose();
  });

  test('较早搜索晚返回时不会覆盖最新结果', () async {
    final api = _DeferredMusicApiService();
    final controller = MusicBrowseController(
      apiService: api,
      storageService: _FakeMusicStorageService(),
    );
    controller.onInit();

    final first = controller.search('旧关键词');
    final second = controller.search('新关键词');
    api.complete('新关键词');
    await second;
    api.complete('旧关键词');
    await first;

    expect(controller.searchKeyword.value, '新关键词');
    expect(controller.searchResults.single.title, '新关键词');

    controller.onClose();
  });

  test('分批结果立即可见，旧搜索和清空后的回调不能回写', () async {
    final api = _DeferredMusicApiService();
    final controller = MusicBrowseController(
      apiService: api,
      storageService: _FakeMusicStorageService(),
    )..onInit();
    final first = controller.search('旧');
    api.callbacks['旧']!([
      Track(uid: '1', source: 'netease', title: '旧', artist: ''),
    ]);
    expect(controller.searchResults, hasLength(1));
    expect(controller.isSearching.value, isTrue);
    final second = controller.search('新');
    expect(controller.searchResults, isEmpty);
    api.callbacks['旧']!([
      Track(uid: '1', source: 'netease', title: '旧', artist: ''),
    ]);
    expect(controller.searchResults, isEmpty);
    controller.clearSearch();
    api.callbacks['新']!([
      Track(uid: '2', source: 'netease', title: '新', artist: ''),
    ]);
    expect(controller.searchResults, isEmpty);
    api.complete('旧');
    api.complete('新');
    await Future.wait([first, second]);
    expect(controller.searchResults, isEmpty);
    controller.onClose();
  });

  test('目的地和资料库集合使用类型化状态', () {
    final controller = MusicBrowseController(
      apiService: _FakeMusicApiService(),
      storageService: _FakeMusicStorageService(),
    );
    controller.onInit();

    controller.openCollection(
      MusicCollectionKind.playlist,
      playlistId: 'playlist-1',
    );

    expect(controller.destination.value, MusicDestination.library);
    expect(controller.selectedCollection.value, MusicCollectionKind.playlist);
    expect(controller.selectedPlaylistId.value, 'playlist-1');

    controller.closeCollection();
    expect(controller.selectedCollection.value, isNull);

    controller.onClose();
  });
}

class _FakeMusicApiService extends MusicApiService {
  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<List<Track>> search(
    String keyword, {
    int limit = 10,
    int page = 1,
    Map<String, bool>? sources,
    void Function(List<Track>)? onResults,
  }) async {
    return [
      Track(uid: keyword, source: 'netease', title: keyword, artist: '测试歌手'),
    ];
  }

  @override
  Future<Map<String, dynamic>?> getSongChart(String type) async {
    return {'name': type, 'songs': <Map<String, dynamic>>[]};
  }
}

class _DeferredMusicApiService extends _FakeMusicApiService {
  final Map<String, Completer<List<Track>>> _requests = {};
  final callbacks = <String, void Function(List<Track>)?>{};

  @override
  Future<List<Track>> search(
    String keyword, {
    int limit = 10,
    int page = 1,
    Map<String, bool>? sources,
    void Function(List<Track>)? onResults,
  }) {
    callbacks[keyword] = onResults;
    return (_requests[keyword] ??= Completer<List<Track>>()).future;
  }

  void complete(String keyword) {
    _requests[keyword]!.complete([
      Track(uid: keyword, source: 'netease', title: keyword, artist: '测试歌手'),
    ]);
  }
}

class _FakeMusicStorageService extends MusicStorageService {
  final recordedSearches = <String>[];

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  void addSearchHistory(String keyword) {
    recordedSearches.add(keyword);
    searchHistory
      ..remove(keyword)
      ..insert(0, keyword);
  }

  @override
  void removeSearchHistory(String keyword) {
    searchHistory.remove(keyword);
  }

  @override
  void clearSearchHistory() {
    searchHistory.clear();
  }
}
