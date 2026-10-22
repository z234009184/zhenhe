import 'dart:io';

import 'package:zhenhe/app/data/merged_movie_entity.dart';
import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/data/movie_suggest_entity.dart';
import 'package:zhenhe/app/data/video_source_entity.dart';
import 'package:zhenhe/app/modules/search/controllers/search_controller.dart';
import 'package:zhenhe/app/modules/search/views/search_view.dart';
import 'package:zhenhe/app/utils/network/http_manager.dart';
import 'package:zhenhe/app_session.dart';
import 'package:dio_cache_interceptor/dio_cache_interceptor.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  final tempPath = Directory.systemTemp
      .createTempSync('zhenhe_search_view_test')
      .path;

  late SearchXController controller;

  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          pathProviderChannel,
          (call) async => tempPath,
        );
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

    app = AppSession()
      ..http = _WidgetTestHttp()
      ..storage = GetStorage()
      ..isLargeScreenDevice = false
      ..sources = <VideoSourceEntity>[
        VideoSourceEntity(
          name: '测试源',
          url: 'https://example.com/source',
          flag: 0,
        ),
      ];
    controller = Get.put(SearchXController());
  });

  tearDown(Get.reset);

  testWidgets('初始页展示热门推荐且无源状态提供明确操作', (tester) async {
    await tester.pumpWidget(_buildApp());
    await tester.pump();

    expect(find.text('热门推荐'), findsOneWidget);
    expect(find.text('搜索电影、剧集、动漫或综艺'), findsOneWidget);

    controller.showResult.value = true;
    controller.searchResultState.value = SearchResultState.noSources;
    await tester.pump();

    expect(find.text('没有启用的播放源'), findsOneWidget);
    expect(find.text('检查播放源'), findsOneWidget);
  });

  testWidgets('结果网格按手机平板桌面宽度切换一二三列', (tester) async {
    final merged = _buildMergedMovie();
    controller.mergedSearchResult.assignAll(<MergedMovieEntity>[merged]);
    controller.showResult.value = true;
    controller.searchResultState.value = SearchResultState.success;

    for (final entry in <(double, int)>[(390, 1), (820, 2), (1280, 3)]) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(entry.$1, 800);
      await tester.pumpWidget(_buildApp());
      await tester.pump();

      final grid = tester.widget<SliverGrid>(find.byType(SliverGrid));
      final delegate =
          grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
      expect(delegate.crossAxisCount, entry.$2);
    }

    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });

  testWidgets('搜索页在明暗主题下均可构建结果与部分失败提示', (tester) async {
    final merged = _buildMergedMovie();
    controller.mergedSearchResult.assignAll(<MergedMovieEntity>[merged]);
    controller.failedSources.assign(
      VideoSourceEntity(
        name: '失败源',
        url: 'https://example.com/failed',
        flag: 0,
      ),
    );
    controller.showResult.value = true;
    controller.searchResultState.value = SearchResultState.success;

    await tester.pumpWidget(_buildApp(themeMode: ThemeMode.light));
    await tester.pump();
    expect(find.text('1 个播放源暂不可用，已有结果不受影响'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(_buildApp(themeMode: ThemeMode.dark));
    await tester.pump();
    expect(find.text('测试影片'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('联想、加载、空结果和错误状态均提供对应反馈', (tester) async {
    await tester.pumpWidget(_buildApp());
    await tester.pump();

    controller.maybeSearchSuggest.assign(
      MovieSuggestEntity()
        ..title = '联想影片'
        ..year = '2026'
        ..type = '剧情',
    );
    await tester.pump();
    expect(find.text('搜索建议'), findsOneWidget);
    expect(find.text('联想影片'), findsOneWidget);

    controller.maybeSearchSuggest.clear();
    controller.showResult.value = true;
    controller.searchResultState.value = SearchResultState.loading;
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('正在搜索播放源…'), findsOneWidget);

    controller.searchResultState.value = SearchResultState.empty;
    await tester.pump();
    expect(find.text('没有找到相关内容'), findsOneWidget);
    expect(find.text('重新搜索'), findsOneWidget);

    controller.searchErrorMessage.value = '网络暂时不可用';
    controller.searchResultState.value = SearchResultState.error;
    await tester.pump();
    expect(find.text('搜索暂时失败'), findsOneWidget);
    expect(find.text('网络暂时不可用'), findsOneWidget);
  });
}

Widget _buildApp({ThemeMode themeMode = ThemeMode.system}) {
  return GetMaterialApp(
    theme: ThemeData.light(),
    darkTheme: ThemeData.dark(),
    themeMode: themeMode,
    home: const SearchView(),
  );
}

MergedMovieEntity _buildMergedMovie() {
  final movie = MovieDetailEntity()
    ..vodId = 1
    ..vodName = '测试影片'
    ..vodYear = '2026'
    ..vodClass = '剧情'
    ..vodPic = ''
    ..sourceName = '测试源'
    ..sourceUrl = 'https://example.com/source';
  return MergedMovieEntity()
    ..sources = <MovieDetailEntity>[movie]
    ..selectPrimarySource();
}

class _WidgetTestHttp extends Http {
  _WidgetTestHttp() {
    cacheOptions = const CacheOptions(store: null);
  }

  @override
  Future<T> get<T>(
    String path, {
    Map<String, dynamic>? params,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    if (path == API.dbNewListUrl) {
      return <String, dynamic>{'subjects': <dynamic>[]} as T;
    }
    if (path == API.maybeSearch) {
      return <dynamic>[] as T;
    }
    return <String, dynamic>{'list': <dynamic>[]} as T;
  }
}
