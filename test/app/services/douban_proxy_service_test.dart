import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zhenhe/app/services/douban_proxy_service.dart';
import 'package:zhenhe/app/utils/network/http_manager.dart';
import 'package:zhenhe/app_session.dart';

/// douban_cache_get 返回空结果时，客户端必须按未命中处理并自愈。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const sharedPreferencesChannel = MethodChannel(
    'plugins.flutter.io/shared_preferences',
  );
  const searchPath = '/j/search_subjects';
  const searchUrl = 'https://movie.douban.com/j/search_subjects';

  final doubanRequests = <Map<String, dynamic>>[];
  final cacheWrites = <Map<String, dynamic>>[];
  var cacheGetResponse = <String, dynamic>{};
  late dynamic Function(Map<String, dynamic> query) doubanResponder;

  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(sharedPreferencesChannel, (call) async {
          if (call.method.startsWith('getAll')) return <String, Object>{};
          return true;
        });

    await Supabase.initialize(
      url: 'https://backend-fixture.invalid',
      publishableKey: 'fixture-public-key',
      debug: false,
      authOptions: const FlutterAuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        final isCacheGet = request.url.path.endsWith('/douban_cache_get');
        final isCacheSet = request.url.path.endsWith('/douban_cache_set');
        if (isCacheSet) {
          cacheWrites.add(
            request.body.isEmpty
                ? <String, dynamic>{}
                : jsonDecode(request.body) as Map<String, dynamic>,
          );
        }
        return http.Response(
          jsonEncode(isCacheGet ? cacheGetResponse : <String, dynamic>{}),
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );

    Http.dio = Dio()
      ..httpClientAdapter = _FakeDoubanAdapter((query) {
        doubanRequests.add(Map<String, dynamic>.from(query));
        return doubanResponder(query);
      });
  });

  tearDownAll(() async {
    await Supabase.instance.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(sharedPreferencesChannel, null);
  });

  setUp(() {
    Get.testMode = true;
    app = AppSession()..supabase = Supabase.instance;
    doubanRequests.clear();
    cacheWrites.clear();
    cacheGetResponse = <String, dynamic>{};
  });

  tearDown(() {
    Get.reset();
  });

  test('命中空缓存视为未命中：按 recommend→rank 回落一次，并用原始参数覆盖缓存', () async {
    cacheGetResponse = <String, dynamic>{
      'success': true,
      'cached': true,
      'data': <String, dynamic>{'subjects': <dynamic>[]},
    };
    doubanResponder = (query) => query['sort'] == 'rank'
        ? <String, dynamic>{
            'subjects': [
              {'id': '1', 'title': 'rank 数据'},
            ],
          }
        : <String, dynamic>{'subjects': <dynamic>[]};

    final result =
        await DoubanProxyService.request(searchPath, searchUrl, {
              'type': 'movie',
              'tag': '搞笑',
              'sort': 'recommend',
              'page_start': 0,
            })
            as Map?;

    expect(doubanRequests.map((e) => e['sort']).toList(), [
      'recommend',
      'rank',
    ]);
    expect(doubanRequests[1]['tag'], '搞笑');
    expect(doubanRequests[1]['type'], 'movie');
    expect(result?['subjects'], hasLength(1));

    await pumpEventQueue();

    expect(cacheWrites, hasLength(1));
    expect(cacheWrites.single['p_path'], searchPath);
    // 用原始参数（sort=recommend）为 key 覆盖那行空缓存
    expect((cacheWrites.single['p_params'] as Map)['sort'], 'recommend');
    expect((cacheWrites.single['p_data'] as Map)['subjects'], hasLength(1));
  });

  test('命中非空缓存立即返回：不请求豆瓣、不写缓存', () async {
    cacheGetResponse = <String, dynamic>{
      'success': true,
      'cached': true,
      'data': <String, dynamic>{
        'subjects': [
          {'id': 'cached', 'title': '缓存数据'},
        ],
      },
    };
    doubanResponder = (_) => <String, dynamic>{'subjects': <dynamic>[]};

    final result =
        await DoubanProxyService.request(searchPath, searchUrl, {
              'type': 'movie',
              'tag': '热门',
              'sort': 'recommend',
              'page_start': 0,
            })
            as Map?;

    expect(result?['subjects'], hasLength(1));
    expect((result?['subjects'] as List).single['id'], 'cached');

    await pumpEventQueue();

    expect(doubanRequests, isEmpty);
    expect(cacheWrites, isEmpty);
  });

  test('豆瓣非空结果只请求一次，并写一次缓存', () async {
    doubanResponder = (_) => <String, dynamic>{
      'subjects': [
        {'id': '2', 'title': '正常数据'},
      ],
    };

    final result =
        await DoubanProxyService.request(searchPath, searchUrl, {
              'type': 'movie',
              'tag': '热门',
              'sort': 'recommend',
              'page_start': 0,
            })
            as Map?;

    expect(doubanRequests, hasLength(1));
    expect(result?['subjects'], hasLength(1));

    await pumpEventQueue();

    expect(cacheWrites, hasLength(1));
    expect((cacheWrites.single['p_params'] as Map)['sort'], 'recommend');
  });

  test('recommend 与 rank 都为空：只请求两次且不写缓存', () async {
    doubanResponder = (_) => <String, dynamic>{'subjects': <dynamic>[]};

    final result =
        await DoubanProxyService.request(searchPath, searchUrl, {
              'type': 'movie',
              'tag': '冷门',
              'sort': 'recommend',
              'page_start': 0,
            })
            as Map?;

    expect(doubanRequests.map((e) => e['sort']).toList(), [
      'recommend',
      'rank',
    ]);
    expect(result?['subjects'], isEmpty);

    await pumpEventQueue();

    expect(cacheWrites, isEmpty);
  });

  test('没有 sort 参数的空结果：不补参数、不回落、不写缓存', () async {
    doubanResponder = (_) => <String, dynamic>{'subjects': <dynamic>[]};

    final result =
        await DoubanProxyService.request(searchPath, searchUrl, {
              'type': 'movie',
              'tag': '无排序',
              'page_start': 0,
            })
            as Map?;

    expect(doubanRequests, hasLength(1));
    expect(doubanRequests.single.containsKey('sort'), isFalse);
    expect(result?['subjects'], isEmpty);

    await pumpEventQueue();

    expect(cacheWrites, isEmpty);
  });

  test('分页非首屏的空结果不回落：只请求一次、不写缓存、返回空', () async {
    doubanResponder = (_) => <String, dynamic>{'subjects': <dynamic>[]};

    final result =
        await DoubanProxyService.request(searchPath, searchUrl, {
              'type': 'movie',
              'tag': '搞笑',
              'sort': 'recommend',
              'page_start': 40,
              'page_limit': 20,
            })
            as Map?;

    expect(doubanRequests, hasLength(1));
    expect(doubanRequests.single['sort'], 'recommend');
    expect(result?['subjects'], isEmpty);

    await pumpEventQueue();

    expect(cacheWrites, isEmpty);
  });

  test('分页偏移别名 start > 0 时不回落', () async {
    doubanResponder = (_) => <String, dynamic>{'subjects': <dynamic>[]};

    final result =
        await DoubanProxyService.request(searchPath, searchUrl, {
              'type': 'movie',
              'tag': '搞笑',
              'sort': 'recommend',
              'start': 20,
            })
            as Map?;

    expect(doubanRequests, hasLength(1));
    expect(doubanRequests.single['sort'], 'recommend');
    expect(result?['subjects'], isEmpty);

    await pumpEventQueue();

    expect(cacheWrites, isEmpty);
  });
}

/// 假豆瓣适配器：按请求参数返回预设 JSON，并记录每次请求参数。
class _FakeDoubanAdapter implements HttpClientAdapter {
  _FakeDoubanAdapter(this.handler);

  final dynamic Function(Map<String, dynamic> query) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final body = handler(options.queryParameters);
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
