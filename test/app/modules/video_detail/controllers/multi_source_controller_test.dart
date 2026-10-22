import 'dart:io';

import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/data/video_source_entity.dart';
import 'package:zhenhe/app/common/video_player/player_controller.dart';
import 'package:zhenhe/app/modules/search/controllers/search_controller.dart';
import 'package:zhenhe/app/modules/video_detail/controllers/multi_source_controller.dart';
import 'package:zhenhe/app/utils/network/http_manager.dart';
import 'package:zhenhe/app_session.dart';
import 'package:dio_cache_interceptor/dio_cache_interceptor.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  final tempPath = Directory.systemTemp
      .createTempSync('zhenhe_multi_source_test')
      .path;

  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          return tempPath;
        });
  });

  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
  });

  setUp(() async {
    Get.testMode = true;
    Get.reset();
    await GetStorage.init();
    await GetStorage.init('SearchHistory');
    await GetStorage.init('SourceFilter');
  });

  tearDown(() {
    Get.reset();
  });

  test('从搜索页进入详情后会追加后续完成的播放源', () async {
    app = AppSession();
    app.storage = GetStorage();
    app.sources = <VideoSourceEntity>[_buildSource('源一'), _buildSource('源二')];
    app.http = _TestHttp((path, {params, options, cancelToken}) async {
      if (path == API.dbNewListUrl) {
        return <String, dynamic>{'subjects': <dynamic>[]};
      }

      final sourceName = path.endsWith('源一') ? '源一' : '源二';
      await Future<void>.delayed(
        sourceName == '源一'
            ? const Duration(milliseconds: 10)
            : const Duration(milliseconds: 80),
      );

      return <String, dynamic>{
        'list': <Map<String, dynamic>>[
          <String, dynamic>{
            'vod_id': sourceName == '源一' ? 1 : 2,
            'vod_name': params?['wd'],
            'vod_year': '2024',
          },
        ],
      };
    });

    final searchController = Get.put(SearchXController());
    await Future<void>.delayed(const Duration(milliseconds: 10));

    final searchFuture = searchController.requestResult('主角');
    await Future<void>.delayed(const Duration(milliseconds: 30));

    expect(searchController.mergedSearchResult, hasLength(1));
    final firstMovie =
        searchController.mergedSearchResult.single.primarySource!;

    final multiSourceController = MultiSourceController();
    addTearDown(multiSourceController.onClose);
    multiSourceController.configureFromArguments(
      firstMovie,
      arguments: <String, dynamic>{
        'movie': firstMovie,
        'allSources': searchController.mergedSearchResult.single.allSources,
        'searchMergeKey': searchController.mergeKeyForMovie(firstMovie),
      },
    );

    expect(
      multiSourceController.alternativeSources.map((movie) => movie.sourceName),
      <String>['源一'],
    );
    expect(multiSourceController.isSearching.value, isTrue);

    await searchFuture;

    expect(
      multiSourceController.alternativeSources.map((movie) => movie.sourceName),
      <String>['源一', '源二'],
    );
    expect(multiSourceController.isSearching.value, isFalse);
  });

  test('手动切源时优先按当前集名映射剧集', () {
    final controller = MultiSourceController();
    addTearDown(controller.onClose);

    final currentEpisodes = <MovieEpisodeEntity>[
      _buildEpisode('第1集', 'https://a.example/1.m3u8'),
      _buildEpisode('第2集', 'https://a.example/2.m3u8'),
      _buildEpisode('第3集', 'https://a.example/3.m3u8'),
    ];
    final targetEpisodes = <MovieEpisodeEntity>[
      _buildEpisode('第1集', 'https://b.example/1.m3u8'),
      _buildEpisode('第3集', 'https://b.example/3.m3u8'),
      _buildEpisode('第2集', 'https://b.example/2.m3u8'),
    ];

    expect(
      controller.resolveSwitchEpisodeIndex(
        currentEpisodes: currentEpisodes,
        targetEpisodes: targetEpisodes,
        currentIndex: 1,
      ),
      2,
    );
  });

  test('手动切源目标源缺少同名剧集时按索引兜底并限制范围', () {
    final controller = MultiSourceController();
    addTearDown(controller.onClose);

    final currentEpisodes = <MovieEpisodeEntity>[
      _buildEpisode('第1集', 'https://a.example/1.m3u8'),
      _buildEpisode('第2集', 'https://a.example/2.m3u8'),
      _buildEpisode('第3集', 'https://a.example/3.m3u8'),
    ];
    final targetEpisodes = <MovieEpisodeEntity>[
      _buildEpisode('上', 'https://b.example/1.m3u8'),
      _buildEpisode('下', 'https://b.example/2.m3u8'),
    ];

    expect(
      controller.resolveSwitchEpisodeIndex(
        currentEpisodes: currentEpisodes,
        targetEpisodes: targetEpisodes,
        currentIndex: 2,
      ),
      1,
    );
  });

  test('自动兜底源切换时优先按当前集名映射剧集', () {
    final controller = PlayerController();

    final targetEpisodes = <MovieEpisodeEntity>[
      _buildEpisode('第1集', 'https://b.example/1.m3u8'),
      _buildEpisode('第3集', 'https://b.example/3.m3u8'),
      _buildEpisode('第2集', 'https://b.example/2.m3u8'),
    ];

    expect(
      controller.resolveFailoverEpisodeIndex(
        targetEpisodes: targetEpisodes,
        currentEpisodeName: '第2集',
        currentIndex: 1,
      ),
      2,
    );
  });

  test('自动兜底源切换找不到同名集时按索引兜底并限制范围', () {
    final controller = PlayerController();

    final targetEpisodes = <MovieEpisodeEntity>[
      _buildEpisode('上', 'https://b.example/1.m3u8'),
      _buildEpisode('下', 'https://b.example/2.m3u8'),
    ];

    expect(
      controller.resolveFailoverEpisodeIndex(
        targetEpisodes: targetEpisodes,
        currentEpisodeName: '第3集',
        currentIndex: 5,
      ),
      1,
    );
  });

  test('播放失败原因会转换成用户更容易理解的提示', () {
    final controller = PlayerController();

    expect(controller.formatPlaybackIssueReason('当前源为网页播放地址'), '当前源是网页播放地址');
    expect(controller.formatPlaybackIssueReason('timeout'), '当前源响应超时');
    expect(
      controller.formatPlaybackIssueReason(
        'PlatformException(VideoError, Failed to load video source)',
      ),
      '当前源暂时播放不了',
    );
  });

  test('自动兜底提示会说明原因和目标播放源', () {
    final controller = PlayerController();

    expect(
      controller.buildFailoverToast(sourceName: '源二', reason: '播放地址切换失败'),
      '当前源暂时播放不了，已自动切换到 源二',
    );
    expect(
      controller.buildFailoverToast(sourceName: '备用播放源'),
      '当前源暂时播放不了，已自动切换到 备用播放源',
    );
  });

  test('播放源质量标签会展示推荐和响应速度', () {
    final controller = MultiSourceController();
    addTearDown(controller.onClose);

    final source = MovieDetailEntity()
      ..sourceName = '优选源'
      ..sourceUrl = 'https://fast.example/api.php'
      ..flag = 101;
    controller.sourceResponseMs[source.sourceUrl] = 1200;

    final labels = controller
        .buildSourceQualityBadges(source, isCurrent: true)
        .map((badge) => badge.label)
        .toList();

    expect(labels, containsAll(<String>['当前', '推荐', '响应快']));
  });

  test('播放源质量标签会展示失败和自动避开状态', () {
    final controller = MultiSourceController();
    addTearDown(controller.onClose);

    final source = MovieDetailEntity()
      ..sourceName = '不稳定源'
      ..sourceUrl = 'https://slow.example/api.php';
    controller.sourceResponseMs[source.sourceUrl] = 9000;
    controller.markSourcePlaybackFailure(source, autoSkipped: true);

    final labels = controller
        .buildSourceQualityBadges(source, isCurrent: false)
        .map((badge) => badge.label)
        .toList();

    expect(labels, containsAll(<String>['已自动避开', '响应慢']));
    expect(labels, isNot(contains('失败过')));
  });

  test('VIP 智能排序会优先避开失败源并选择响应更快的候选源', () {
    app = AppSession();
    app.isVipUser.value = true;

    final controller = MultiSourceController();
    addTearDown(controller.onClose);

    final current = _buildMovie('当前源', 1, flag: 0, episodeCount: 2);
    final failedVip = _buildMovie('失败VIP源', 2, flag: 120, episodeCount: 10);
    final fastSource = _buildMovie('快速源', 3, flag: 80, episodeCount: 8);
    final slowSource = _buildMovie('慢速源', 4, flag: 80, episodeCount: 12);
    controller.currentMovie = current;
    controller.sourceResponseMs[fastSource.sourceUrl] = 900;
    controller.sourceResponseMs[slowSource.sourceUrl] = 9000;
    controller.markSourcePlaybackFailure(failedVip, autoSkipped: true);

    final sorted = controller.sortMovieSourcesForTesting([
      slowSource,
      failedVip,
      fastSource,
      current,
    ]);

    expect(sorted.map((source) => source.sourceName), <String>[
      '当前源',
      '快速源',
      '慢速源',
      '失败VIP源',
    ]);
  });

  test('免费用户保持原有源优先级排序，不使用响应速度重排', () {
    app = AppSession();
    app.isVipUser.value = false;

    final controller = MultiSourceController();
    addTearDown(controller.onClose);

    final current = _buildMovie('当前源', 1, flag: 0, episodeCount: 2);
    final vipSource = _buildMovie('高优先源', 2, flag: 120, episodeCount: 4);
    final fastSource = _buildMovie('快速普通源', 3, flag: 0, episodeCount: 10);
    controller.currentMovie = current;
    controller.sourceResponseMs[fastSource.sourceUrl] = 800;
    controller.markSourcePlaybackFailure(vipSource, autoSkipped: true);

    final sorted = controller.sortMovieSourcesForTesting([
      fastSource,
      vipSource,
      current,
    ]);

    expect(sorted.map((source) => source.sourceName), <String>[
      '当前源',
      '高优先源',
      '快速普通源',
    ]);
  });

  test('VIP 源质量标签会标记智能推荐候选源', () {
    app = AppSession();
    app.isVipUser.value = true;

    final controller = MultiSourceController();
    addTearDown(controller.onClose);

    final current = _buildMovie('当前源', 1, episodeCount: 2);
    final candidate = _buildMovie('候选源', 2, flag: 100, episodeCount: 4);
    controller.currentMovie = current;
    controller.alternativeSources.assignAll([current, candidate]);

    expect(controller.isVipSmartSourceEnabled, isTrue);
    expect(controller.alternativeSources, hasLength(2));
    expect(candidate.getEpisodeList(), isNotEmpty);
    expect(controller.isSourcePlaybackFailed(candidate), isFalse);
    expect(controller.isSmartRecommendedSource(candidate), isTrue);

    final labels = controller
        .buildSourceQualityBadges(
          candidate,
          isCurrent: false,
          isSmartRecommended: controller.isSmartRecommendedSource(candidate),
        )
        .map((badge) => badge.label)
        .toList();

    expect(labels, contains('智能推荐'));
  });

  test('播放器自动换源开关仅随 VIP 状态开启', () {
    app = AppSession();
    final controller = PlayerController();

    app.isVipUser.value = false;
    expect(controller.isVipAutoFailoverEnabledForTesting, isFalse);

    app.isVipUser.value = true;
    expect(controller.isVipAutoFailoverEnabledForTesting, isTrue);
  });
}

VideoSourceEntity _buildSource(String name) {
  return VideoSourceEntity(
    name: name,
    url: 'https://example.com/$name',
    flag: 0,
  );
}

MovieDetailEntity _buildMovie(
  String sourceName,
  int vodId, {
  int flag = 0,
  int episodeCount = 1,
}) {
  return MovieDetailEntity()
    ..vodId = vodId
    ..vodName = '测试影片'
    ..sourceName = sourceName
    ..sourceUrl = 'https://example.com/$sourceName'
    ..flag = flag
    ..vodPlayUrl = List<String>.generate(
      episodeCount,
      (index) => '第${index + 1}集\$https://v.example/$vodId/$index.m3u8',
    ).join('#');
}

class _TestHttp extends Http {
  _TestHttp(this._handler) {
    cacheOptions = const CacheOptions(store: null);
  }

  final Future<dynamic> Function(
    String path, {
    Map<String, dynamic>? params,
    Options? options,
    CancelToken? cancelToken,
  })
  _handler;

  @override
  Future<T> get<T>(
    String path, {
    Map<String, dynamic>? params,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    final result = await _handler(
      path,
      params: params,
      options: options,
      cancelToken: cancelToken,
    );
    return result as T;
  }
}

MovieEpisodeEntity _buildEpisode(String name, String url) {
  return MovieEpisodeEntity()
    ..name = name
    ..url = url;
}
