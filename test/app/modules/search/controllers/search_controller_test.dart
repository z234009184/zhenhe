import 'dart:async';
import 'dart:io';

import 'package:zhenhe/app/data/video_source_entity.dart';
import 'package:zhenhe/app/modules/search/controllers/search_controller.dart';
import 'package:zhenhe/app/services/vip_service.dart';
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
      .createTempSync('zhenhe_search_test')
      .path;

  late SearchXController controller;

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

  Future<void> createController({
    required Future<dynamic> Function(
      String path, {
      Map<String, dynamic>? params,
      Options? options,
      CancelToken? cancelToken,
    })
    handler,
    List<VideoSourceEntity>? sources,
    Duration searchRequestTimeout = const Duration(seconds: 15),
    VipSearchValidator? vipSearchValidator,
    SearchSourceLoader? searchSourceLoader,
  }) async {
    app = AppSession();
    app.http = _TestHttp(handler);
    app.storage = GetStorage();
    app.sources = sources ?? <VideoSourceEntity>[_buildSource('测试源')];

    controller = Get.put(
      SearchXController(
        searchRequestTimeout: searchRequestTimeout,
        vipSearchValidator: vipSearchValidator,
        searchSourceLoader: searchSourceLoader,
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }

  test('requestResult 会等待整轮搜索完成后再返回', () async {
    await createController(
      handler: (path, {params, options, cancelToken}) async {
        if (path == API.dbNewListUrl) {
          return <String, dynamic>{'subjects': <dynamic>[]};
        }
        return _delayedResponse(
          path,
          delay: const Duration(milliseconds: 80),
          cancelToken: cancelToken,
          data: <String, dynamic>{
            'list': <Map<String, dynamic>>[
              <String, dynamic>{'vod_id': 1, 'vod_name': params?['wd']},
            ],
          },
        );
      },
    );

    var finished = false;
    final future = controller.requestResult('海边的曼彻斯特');
    future.then((_) => finished = true);

    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(finished, isFalse);
    expect(controller.isSearchLoading.value, isTrue);

    await future;

    expect(finished, isTrue);
    expect(controller.isSearchLoading.value, isFalse);
    expect(controller.searchResultState.value, SearchResultState.success);
    expect(controller.searchResult.single.vodName, '海边的曼彻斯特');
  });

  test('每次正式搜索都会强校验并按服务端决策选择资源层级', () async {
    final normalSource = _buildSource('普通源');
    final vipSource = _buildSource('会员源')..vipOnly = true;
    var validationCount = 0;
    var vipRequestCount = 0;
    var normalRequestCount = 0;

    await createController(
      sources: <VideoSourceEntity>[normalSource, vipSource],
      vipSearchValidator: () async {
        validationCount++;
        return validationCount == 1
            ? const VipAccessDecision.vip()
            : const VipAccessDecision.free();
      },
      searchSourceLoader: ({required allowVip}) async {
        return allowVip
            ? <VideoSourceEntity>[normalSource, vipSource]
            : <VideoSourceEntity>[normalSource];
      },
      handler: (path, {params, options, cancelToken}) async {
        if (path == API.dbNewListUrl) {
          return <String, dynamic>{'subjects': <dynamic>[]};
        }
        if (path.endsWith('会员源')) {
          vipRequestCount++;
        } else {
          normalRequestCount++;
        }
        return <String, dynamic>{'list': <dynamic>[]};
      },
    );

    await controller.requestResult('第一次');
    await controller.requestResult('第二次');

    expect(validationCount, 2);
    expect(vipRequestCount, 1);
    expect(normalRequestCount, 2);
  });

  test('VIP 校验不可用时仍使用普通源完成搜索', () async {
    final normalSource = _buildSource('普通源');
    final vipSource = _buildSource('会员源')..vipOnly = true;
    bool? requestedVipAccess;

    await createController(
      sources: <VideoSourceEntity>[normalSource, vipSource],
      vipSearchValidator: () async => const VipAccessDecision.unavailable(),
      searchSourceLoader: ({required allowVip}) async {
        requestedVipAccess = allowVip;
        return <VideoSourceEntity>[normalSource];
      },
      handler: (path, {params, options, cancelToken}) async {
        if (path == API.dbNewListUrl) {
          return <String, dynamic>{'subjects': <dynamic>[]};
        }
        return <String, dynamic>{
          'list': <Map<String, dynamic>>[
            <String, dynamic>{'vod_id': 1, 'vod_name': '普通结果'},
          ],
        };
      },
    );

    await controller.requestResult('降级搜索');

    expect(requestedVipAccess, isFalse);
    expect(controller.searchResultState.value, SearchResultState.success);
    expect(controller.searchResult.single.vodName, '普通结果');
  });

  test('旧搜索迟到的 VIP 校验结果不会触发资源加载或覆盖新搜索', () async {
    final firstDecision = Completer<VipAccessDecision>();
    final secondDecision = Completer<VipAccessDecision>();
    var validationCount = 0;
    final requestedAccessTiers = <bool>[];
    final normalSource = _buildSource('普通源');

    await createController(
      sources: <VideoSourceEntity>[normalSource],
      vipSearchValidator: () {
        validationCount++;
        return validationCount == 1
            ? firstDecision.future
            : secondDecision.future;
      },
      searchSourceLoader: ({required allowVip}) async {
        requestedAccessTiers.add(allowVip);
        return <VideoSourceEntity>[normalSource];
      },
      handler: (path, {params, options, cancelToken}) async {
        if (path == API.dbNewListUrl) {
          return <String, dynamic>{'subjects': <dynamic>[]};
        }
        return <String, dynamic>{'list': <dynamic>[]};
      },
    );

    final oldSearch = controller.requestResult('旧搜索');
    final currentSearch = controller.requestResult('新搜索');
    secondDecision.complete(const VipAccessDecision.free());
    await currentSearch;

    firstDecision.complete(const VipAccessDecision.vip());
    await oldSearch;

    expect(validationCount, 2);
    expect(requestedAccessTiers, <bool>[false]);
    expect(controller.keyWord.value, '新搜索');
  });

  test('快速切换关键词时旧请求不会回写新结果', () async {
    await createController(
      handler: (path, {params, options, cancelToken}) async {
        if (path == API.dbNewListUrl) {
          return <String, dynamic>{'subjects': <dynamic>[]};
        }

        final keyword = params?['wd'] as String? ?? '';
        final delay = keyword == '旧关键词'
            ? const Duration(milliseconds: 120)
            : const Duration(milliseconds: 20);

        return _delayedResponse(
          path,
          delay: delay,
          cancelToken: cancelToken,
          data: <String, dynamic>{
            'list': <Map<String, dynamic>>[
              <String, dynamic>{'vod_id': 1, 'vod_name': keyword},
            ],
          },
        );
      },
    );

    final oldFuture = controller.requestResult('旧关键词');
    await Future<void>.delayed(const Duration(milliseconds: 10));
    final newFuture = controller.requestResult('新关键词');

    await newFuture;

    expect(controller.keyWord.value, '新关键词');
    expect(controller.isSearchLoading.value, isFalse);
    expect(controller.searchResultState.value, SearchResultState.success);
    expect(
      controller.searchResult.map((movie) => movie.vodName).toList(),
      everyElement('新关键词'),
    );

    await oldFuture;

    expect(controller.keyWord.value, '新关键词');
    expect(
      controller.searchResult.map((movie) => movie.vodName).toList(),
      everyElement('新关键词'),
    );
  });

  test('全部源都失败时会收口为错误态', () async {
    await createController(
      handler: (path, {params, options, cancelToken}) async {
        if (path == API.dbNewListUrl) {
          return <String, dynamic>{'subjects': <dynamic>[]};
        }

        throw DioException(
          requestOptions: RequestOptions(path: path),
          type: DioExceptionType.badResponse,
          error: '500',
        );
      },
      sources: <VideoSourceEntity>[_buildSource('源一'), _buildSource('源二')],
    );

    await controller.requestResult('异常关键词');

    expect(controller.isSearchLoading.value, isFalse);
    expect(controller.searchResult, isEmpty);
    expect(controller.mergedSearchResult, isEmpty);
    expect(controller.searchResultState.value, SearchResultState.error);
    expect(controller.searchErrorMessage.value, isNotEmpty);
  });

  test('全部为空结果时进入空结果态而不是错误态', () async {
    await createController(
      handler: (path, {params, options, cancelToken}) async {
        if (path == API.dbNewListUrl) {
          return <String, dynamic>{'subjects': <dynamic>[]};
        }

        return <String, dynamic>{'list': <dynamic>[]};
      },
      sources: <VideoSourceEntity>[_buildSource('源一'), _buildSource('源二')],
    );

    await controller.requestResult('空关键词');

    expect(controller.isSearchLoading.value, isFalse);
    expect(controller.searchResult, isEmpty);
    expect(controller.searchResultState.value, SearchResultState.empty);
    expect(controller.searchErrorMessage.value, isEmpty);
  });

  test('搜索同时启动 8 个源且空位释放后立即补入待搜索源', () async {
    var activeRequests = 0;
    var maxActiveRequests = 0;
    var startedRequests = 0;
    final responses = List<Completer<dynamic>>.generate(
      10,
      (_) => Completer<dynamic>(),
    );
    final emptyResult = <String, dynamic>{'list': <dynamic>[]};

    await createController(
      sources: List<VideoSourceEntity>.generate(
        10,
        (index) => _buildSource('源$index'),
      ),
      handler: (path, {params, options, cancelToken}) async {
        if (path == API.dbNewListUrl) {
          return <String, dynamic>{'subjects': <dynamic>[]};
        }

        final requestIndex = startedRequests++;
        activeRequests++;
        if (activeRequests > maxActiveRequests) {
          maxActiveRequests = activeRequests;
        }

        try {
          return await responses[requestIndex].future;
        } finally {
          activeRequests--;
        }
      },
    );

    final search = controller.requestResult('并发测试');
    try {
      await Future<void>.delayed(Duration.zero);
      expect(startedRequests, 8);
      expect(activeRequests, 8);

      // 其余请求仍挂起，单个名额释放后就应补入下一个源。
      responses[0].complete(emptyResult);
      await Future<void>.delayed(Duration.zero);
      expect(startedRequests, 9);
      expect(activeRequests, 8);

      responses[1].complete(emptyResult);
      await Future<void>.delayed(Duration.zero);
      expect(startedRequests, 10);
      expect(activeRequests, 8);
      expect(maxActiveRequests, 8);
    } finally {
      for (final response in responses) {
        if (!response.isCompleted) response.complete(emptyResult);
      }
      await search;
    }

    expect(activeRequests, 0);
    expect(controller.searchCompletedCount.value, 10);
    expect(controller.searchResultState.value, SearchResultState.empty);
  });

  test('搜索源按优先级启动且搜索请求使用内存型 uncached Store', () async {
    final requestedSources = <String>[];
    CacheStore? requestStore;
    await createController(
      sources: <VideoSourceEntity>[
        _buildSource('低优先级', flag: 0),
        _buildSource('高优先级', flag: 100),
        _buildSource('中优先级', flag: 50),
      ],
      handler: (path, {params, options, cancelToken}) async {
        if (path == API.dbNewListUrl) {
          return <String, dynamic>{'subjects': <dynamic>[]};
        }
        requestedSources.add(path);
        requestStore = (options?.extra?[extraKey] as CacheOptions?)?.store;
        return _delayedResponse(
          path,
          delay: const Duration(milliseconds: 20),
          cancelToken: cancelToken,
          data: <String, dynamic>{'list': <dynamic>[]},
        );
      },
    );

    await controller.requestResult('优先级');

    expect(requestedSources.first, endsWith('高优先级'));
    expect(requestedSources[1], endsWith('中优先级'));
    expect(requestStore, isA<MemCacheStore>());
  });

  test('首个快速源返回后会在慢源完成前发布结果', () async {
    await createController(
      sources: <VideoSourceEntity>[
        _buildSource('快速源', flag: 100),
        _buildSource('慢速源'),
      ],
      handler: (path, {params, options, cancelToken}) async {
        if (path == API.dbNewListUrl) {
          return <String, dynamic>{'subjects': <dynamic>[]};
        }
        final isFast = path.endsWith('快速源');
        return _delayedResponse(
          path,
          delay: Duration(milliseconds: isFast ? 15 : 180),
          cancelToken: cancelToken,
          data: <String, dynamic>{
            'list': <Map<String, dynamic>>[
              <String, dynamic>{
                'vod_id': isFast ? 1 : 2,
                'vod_name': isFast ? '快速结果' : '慢速结果',
              },
            ],
          },
        );
      },
    );

    final future = controller.requestResult('渐进搜索');
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(controller.isSearchLoading.value, isTrue);
    expect(
      controller.searchResult.map((movie) => movie.vodName),
      contains('快速结果'),
    );

    await future;
    expect(controller.searchResult.length, 2);
  });

  test('单条坏数据不会丢弃同源有效结果', () async {
    await createController(
      handler: (path, {params, options, cancelToken}) async {
        if (path == API.dbNewListUrl) {
          return <String, dynamic>{'subjects': <dynamic>[]};
        }
        return <String, dynamic>{
          'data': <String, dynamic>{
            'list': <dynamic>[
              'bad item',
              <String, dynamic>{'vod_id': 1, 'vod_name': '有效结果'},
            ],
          },
        };
      },
    );

    await controller.requestResult('容错');

    expect(controller.searchResultState.value, SearchResultState.success);
    expect(controller.searchResult.single.vodName, '有效结果');
  });

  test('部分失败会保留结果且重试时只请求失败源', () async {
    var stableAttempts = 0;
    var unstableAttempts = 0;
    var vipValidationCount = 0;
    await createController(
      sources: <VideoSourceEntity>[
        _buildSource('稳定源', flag: 100),
        _buildSource('波动源'),
      ],
      vipSearchValidator: () async {
        vipValidationCount++;
        return const VipAccessDecision.free();
      },
      handler: (path, {params, options, cancelToken}) async {
        if (path == API.dbNewListUrl) {
          return <String, dynamic>{'subjects': <dynamic>[]};
        }
        if (path.endsWith('稳定源')) {
          stableAttempts++;
          return <String, dynamic>{
            'list': <Map<String, dynamic>>[
              <String, dynamic>{'vod_id': 1, 'vod_name': '稳定结果'},
            ],
          };
        }
        unstableAttempts++;
        if (unstableAttempts == 1) {
          throw DioException(
            requestOptions: RequestOptions(path: path),
            type: DioExceptionType.connectionError,
          );
        }
        return <String, dynamic>{
          'list': <Map<String, dynamic>>[
            <String, dynamic>{'vod_id': 2, 'vod_name': '重试结果'},
          ],
        };
      },
    );

    await controller.requestResult('部分失败');

    expect(controller.searchResultState.value, SearchResultState.success);
    expect(controller.failedSources.single.name, '波动源');
    expect(controller.searchResult.length, 1);

    await controller.retryFailedSources();

    expect(stableAttempts, 1);
    expect(unstableAttempts, 2);
    expect(vipValidationCount, 2);
    expect(controller.failedSources, isEmpty);
    expect(
      controller.searchResult.map((movie) => movie.vodName),
      containsAll(<String>['稳定结果', '重试结果']),
    );
  });

  test('全部影视源被关闭时进入独立无源状态', () async {
    final source = _buildSource('关闭源');
    await GetStorage(
      'SourceFilter',
    ).write('source_${source.url}_${source.flag}', false);
    var sourceRequestCount = 0;
    await createController(
      sources: <VideoSourceEntity>[source],
      handler: (path, {params, options, cancelToken}) async {
        if (path == API.dbNewListUrl) {
          return <String, dynamic>{'subjects': <dynamic>[]};
        }
        sourceRequestCount++;
        return <String, dynamic>{'list': <dynamic>[]};
      },
    );

    await controller.requestResult('无源');

    expect(controller.searchResultState.value, SearchResultState.noSources);
    expect(sourceRequestCount, 0);
  });

  test('搜索时会去掉关键词中间空格', () async {
    String? requestedKeyword;
    await createController(
      handler: (path, {params, options, cancelToken}) async {
        if (path == API.dbNewListUrl) {
          return <String, dynamic>{'subjects': <dynamic>[]};
        }

        requestedKeyword = params?['wd'] as String?;
        return <String, dynamic>{
          'list': <Map<String, dynamic>>[
            <String, dynamic>{'vod_id': 1, 'vod_name': requestedKeyword},
          ],
        };
      },
    );

    await controller.requestResult('现在就出发 第二季');

    expect(requestedKeyword, '现在就出发第二季');
    expect(controller.textEditingController.text, '现在就出发第二季');
    expect(controller.keyWord.value, '现在就出发第二季');
  });

  test('合并结果只合并严格同名影片', () async {
    await createController(
      sources: <VideoSourceEntity>[_buildSource('源一'), _buildSource('源二')],
      handler: (path, {params, options, cancelToken}) async {
        if (path == API.dbNewListUrl) {
          return <String, dynamic>{'subjects': <dynamic>[]};
        }

        if (path.endsWith('源一')) {
          return <String, dynamic>{
            'list': <Map<String, dynamic>>[
              <String, dynamic>{'vod_id': 1, 'vod_name': '主角'},
            ],
          };
        }

        return <String, dynamic>{
          'list': <Map<String, dynamic>>[
            <String, dynamic>{'vod_id': 2, 'vod_name': '主角解说'},
          ],
        };
      },
    );

    await controller.requestResult('主角');

    expect(controller.mergedSearchResult.length, 2);
    expect(
      controller.mergedSearchResult.map((movie) => movie.vodName).toList(),
      containsAll(<String>['主角', '主角解说']),
    );
  });

  test('搜索结果按标题匹配度优先排序', () async {
    await createController(
      handler: (path, {params, options, cancelToken}) async {
        if (path == API.dbNewListUrl) {
          return <String, dynamic>{'subjects': <dynamic>[]};
        }

        return <String, dynamic>{
          'list': <Map<String, dynamic>>[
            <String, dynamic>{'vod_id': 1, 'vod_name': '某某主角外传'},
            <String, dynamic>{'vod_id': 2, 'vod_name': '主角'},
            <String, dynamic>{'vod_id': 3, 'vod_name': '主角们'},
          ],
        };
      },
    );

    await controller.requestResult('主角');

    expect(
      controller.searchResult.map((movie) => movie.vodName).toList(),
      <String>['主角', '主角们', '某某主角外传'],
    );
    expect(controller.mergedSearchResult.first.vodName, '主角');
  });

  test('清空搜索会取消旧请求并回到初始态', () async {
    await createController(
      handler: (path, {params, options, cancelToken}) async {
        if (path == API.dbNewListUrl) {
          return <String, dynamic>{'subjects': <dynamic>[]};
        }

        return _delayedResponse(
          path,
          delay: const Duration(milliseconds: 120),
          cancelToken: cancelToken,
          data: <String, dynamic>{
            'list': <Map<String, dynamic>>[
              <String, dynamic>{'vod_id': 1, 'vod_name': params?['wd']},
            ],
          },
        );
      },
    );

    final future = controller.requestResult('会被清空');
    await Future<void>.delayed(const Duration(milliseconds: 10));

    controller.clearSearch();
    await future;

    expect(controller.showResult.value, isFalse);
    expect(controller.isSearchLoading.value, isFalse);
    expect(controller.searchResultState.value, SearchResultState.idle);
    expect(controller.searchResult, isEmpty);
    expect(controller.mergedSearchResult, isEmpty);
    expect(controller.searchErrorMessage.value, isEmpty);
  });

  test('搜索超时会同步取消底层 Dio 请求', () async {
    CancelToken? sourceCancelToken;
    final pendingResponse = Completer<dynamic>();
    await createController(
      searchRequestTimeout: const Duration(milliseconds: 20),
      handler: (path, {params, options, cancelToken}) async {
        if (path == API.dbNewListUrl) {
          return <String, dynamic>{'subjects': <dynamic>[]};
        }
        sourceCancelToken = cancelToken;
        return pendingResponse.future;
      },
    );

    await controller.requestResult('超时测试');

    expect(sourceCancelToken?.isCancelled, isTrue);
    expect(controller.searchResultState.value, SearchResultState.error);
    expect(controller.failedSources, hasLength(1));
    pendingResponse.complete(<String, dynamic>{'list': <dynamic>[]});
  });

  test('Dio 超时异常会显示资源源超时提示', () async {
    await createController(
      handler: (path, {params, options, cancelToken}) async {
        if (path == API.dbNewListUrl) {
          return <String, dynamic>{'subjects': <dynamic>[]};
        }
        throw DioException(
          requestOptions: RequestOptions(path: path),
          type: DioExceptionType.receiveTimeout,
        );
      },
    );

    await controller.requestResult('Dio 超时测试');

    expect(controller.searchResultState.value, SearchResultState.error);
    expect(controller.failedSources, hasLength(1));
    expect(controller.searchErrorMessage.value, contains('资源源 测试源 请求超时，请稍后重试'));
  });

  test('页面关闭后在途请求不会回写结果', () async {
    await createController(
      handler: (path, {params, options, cancelToken}) async {
        if (path == API.dbNewListUrl) {
          return <String, dynamic>{'subjects': <dynamic>[]};
        }
        return _delayedResponse(
          path,
          delay: const Duration(milliseconds: 80),
          cancelToken: cancelToken,
          data: <String, dynamic>{
            'list': <Map<String, dynamic>>[
              <String, dynamic>{'vod_id': 1, 'vod_name': '不应回写'},
            ],
          },
        );
      },
    );

    final future = controller.requestResult('关闭页面');
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await Get.delete<SearchXController>();
    await future;

    expect(controller.searchResult, isEmpty);
    expect(controller.mergedSearchResult, isEmpty);
  });
}

VideoSourceEntity _buildSource(String name, {int flag = 0}) {
  return VideoSourceEntity(
    name: name,
    url: 'https://example.com/$name',
    flag: flag,
  );
}

Future<dynamic> _delayedResponse(
  String path, {
  required Duration delay,
  required dynamic data,
  CancelToken? cancelToken,
}) async {
  await Future<void>.delayed(delay);

  if (cancelToken?.isCancelled ?? false) {
    throw DioException(
      requestOptions: RequestOptions(path: path),
      type: DioExceptionType.cancel,
      error: 'cancelled',
    );
  }

  return data;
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
