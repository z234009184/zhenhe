import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_shortplay_api.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

const _series = '7679367796244892696';
const _video = '7679385177390337048';
const _spade = 'orwsx1e/KvBRix/HUrwv93+NAsN7uQLEebwE83mOMsNhuymjow==';

class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.handler);
  final FutureOr<ResponseBody> Function(RequestOptions options) handler;
  final calls = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add(options);
    return await handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody htmlBody(String html) => ResponseBody.fromString(
  html,
  200,
  headers: {
    Headers.contentTypeHeader: ['text/html; charset=utf-8'],
  },
);

ResponseBody jsonBody(Object data) => ResponseBody.fromString(
  jsonEncode(data),
  200,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

String routerHtml(Map<String, dynamic> data) =>
    '<html><script>window._ROUTER_DATA = ${jsonEncode(data)};</script></html>';

String catalogHtml({
  required String contentType,
  required List<Map<String, dynamic>> rows,
  int totalPages = 1,
}) => routerHtml({
  'loaderData': {
    'category_(content_type)/page': {
      'isSuccess': true,
      'categoryRoute': {'contentType': contentType},
      'recommendList': rows,
      'pagination': {'pageNum': 1, 'totalPages': totalPages},
    },
  },
});

String directoryHtml({String title = '示例短剧'}) =>
    '<html><script>window._ROUTER_DATA = '
    '{"loaderData":{}};</script>'
    '"series_name":${jsonEncode(title)},'
    '"series_cover":"https:\\/\\/img.example.com\\/cover.jpg",'
    '"accessible_episode_cnt":2,'
    '"vid_list":["$_video","7679385177390337049"]'
    '</html>';

void main() {
  HongguoShortplayApi apiWith(FakeAdapter adapter) =>
      HongguoShortplayApi(dio: Dio()..httpClientAdapter = adapter);

  test('目录走官网分类页，按 totalPages 推进页码', () async {
    final adapter = FakeAdapter(
      (options) => htmlBody(
        catalogHtml(
          contentType: 'real-drama',
          rows: [
            {
              'series_id': _series,
              'series_name': '第一部',
              'series_cover': 'https://img.example.com/a.jpg',
              'episode_cnt': 12,
              'tags': ['都市'],
            },
            {'series_id': '7692043430955863102', 'series_name': '第二部'},
            {'series_id': 'bad', 'series_name': '无效'},
          ],
          totalPages: 2,
        ),
      ),
    );
    final api = apiWith(adapter);
    final first = await api.fetchCatalog(
      category: ShortplayCategory.recommend,
      audience: ShortplayAudience.all,
      cancelToken: CancelToken(),
    );
    expect(first.items.map((item) => item.title), ['第一部', '第二部']);
    expect(first.items.first.episodeCount, 12);
    expect(first.nextCursor?.offset, 2);
    expect(first.nextCursor?.sessionId, '');
    expect(adapter.calls.single.method, 'GET');
    expect(adapter.calls.single.uri.path, '/category/real-drama');
    expect(adapter.calls.single.uri.query, isEmpty);

    final second = await api.fetchCatalog(
      category: ShortplayCategory.recommend,
      audience: ShortplayAudience.all,
      cursor: first.nextCursor,
      cancelToken: CancelToken(),
    );
    expect(second.nextCursor, isNull);
    expect(adapter.calls.last.uri.queryParameters['page'], '2');
    api.dispose();
  });

  test('真人剧/漫剧/AI 剧映射到官网分类', () async {
    final adapter = FakeAdapter(
      (options) => htmlBody(
        catalogHtml(
          contentType: options.uri.pathSegments.last,
          rows: [
            {'series_id': _series, 'series_name': '分类剧'},
          ],
        ),
      ),
    );
    final api = apiWith(adapter);
    for (final category in [
      ShortplayCategory.live,
      ShortplayCategory.comic,
      ShortplayCategory.ai,
    ]) {
      final page = await api.fetchCatalog(
        category: category,
        audience: ShortplayAudience.all,
        cancelToken: CancelToken(),
      );
      expect(page.items.single.title, '分类剧');
    }
    expect(adapter.calls.map((call) => call.uri.path), [
      '/category/real-drama',
      '/category/comic-drama',
      '/category/ai-drama',
    ]);
    api.dispose();
  });

  test('目录结构异常或没有有效条目时报错', () async {
    final broken = FakeAdapter((_) => htmlBody('<html>空壳</html>'));
    final api = apiWith(broken);
    expect(
      () => api.fetchCatalog(
        category: ShortplayCategory.recommend,
        audience: ShortplayAudience.all,
        cancelToken: CancelToken(),
      ),
      throwsA(isA<ShortplayApiException>()),
    );
    api.dispose();

    final invalid = FakeAdapter(
      (_) => htmlBody(
        catalogHtml(
          contentType: 'real-drama',
          rows: [
            {'series_id': 'bad', 'series_name': '无效'},
          ],
        ),
      ),
    );
    final second = apiWith(invalid);
    expect(
      () => second.fetchCatalog(
        category: ShortplayCategory.recommend,
        audience: ShortplayAudience.all,
        cancelToken: CancelToken(),
      ),
      throwsA(isA<ShortplayApiException>()),
    );
    second.dispose();
  });

  test('分集页解析 vid_list，下标即集数', () async {
    final adapter = FakeAdapter((_) => htmlBody(directoryHtml()));
    final api = apiWith(adapter);
    final directory = await api.fetchEpisodeDirectory(
      _series,
      cancelToken: CancelToken(),
    );
    expect(directory.episodes.map((episode) => episode.videoId), [
      _video,
      '7679385177390337049',
    ]);
    expect(directory.episodes.first.index, 0);
    expect(directory.episodes.last.title, '第2集');
    expect(directory.series?.title, '示例短剧');
    expect(
      directory.series?.cover.toString(),
      'https://img.example.com/cover.jpg',
    );
    expect(directory.series?.episodeCount, 2);
    expect(adapter.calls.single.uri.path, '/player/$_series');
    api.dispose();
  });

  test('非法短剧标识不发起请求', () async {
    final adapter = FakeAdapter((_) => htmlBody(directoryHtml()));
    final api = apiWith(adapter);
    expect(
      () => api.fetchEpisodeDirectory('123', cancelToken: CancelToken()),
      throwsA(isA<ShortplayApiException>()),
    );
    expect(adapter.calls, isEmpty);
    api.dispose();
  });

  test('播放解析使用匿名设备并返回 1080p 密钥', () async {
    final adapter = FakeAdapter((options) {
      if (options.uri.path == '/service/2/device_register/') {
        return jsonBody({'device_id_str': '123', 'install_id_str': '456'});
      }
      if (options.uri.path != '/fallback') {
        expect(options.method, 'POST');
        expect(options.uri.path, '/novel/player/multi_video_model/player/v1');
        expect(options.uri.queryParameters['device_id'], '123');
        expect(options.uri.queryParameters['iid'], '456');
        expect(options.data, isNotNull);
        return jsonBody({
          'Code': 0,
          'data': {
            _video: {
              'video_model': jsonEncode({
                'fallback_api':
                    'https://api5-normal-sinfonlineb.fqnovel.com/fallback',
              }),
            },
          },
        });
      }
      expect(options.uri.host, 'api5-normal-sinfonlineb.fqnovel.com');
      return jsonBody({
        'Code': 0,
        'video_info': {
          'Code': 0,
          'data': {
            'video_list': [
              {
                'main_url': 'https://v5.qznovelvod.com/1080.mp4',
                'spade_a': _spade,
                'video_meta': {
                  'codec_type': 'hevc',
                  'definition': '1080p',
                  'vwidth': 1920,
                  'vheight': 1080,
                },
              },
              {
                'main_url': 'https://v5.qznovelvod.com/720.mp4',
                'spade_a': _spade,
                'video_meta': {
                  'codec_type': 'hevc',
                  'definition': '720p',
                  'vwidth': 1280,
                  'vheight': 720,
                },
              },
            ],
          },
        },
      });
    });
    final api = apiWith(adapter);
    final source = await api.resolve(
      const ShortplayEpisode(
        seriesId: _series,
        videoId: _video,
        index: 0,
        title: '第1集',
      ),
      cancelToken: CancelToken(),
    );
    expect(source.url.toString(), 'https://v5.qznovelvod.com/1080.mp4');
    expect(source.definition, '1080p');
    expect(source.codec, 'hevc');
    expect(source.definitions, ['1080p', '720p']);
    expect(source.keyHex, 'cedbf8ce755de37df7acaebae7de249b');
    api.dispose();
  });

  test('弹幕接口暂时直接拒绝且不发起请求', () async {
    final adapter = FakeAdapter((_) => throw StateError('弹幕不应发起请求'));
    final api = apiWith(adapter);
    await expectLater(
      api.fetchDanmaku(
        episodeId: _video,
        seriesId: _series,
        durationMs: 90000,
        cancelToken: CancelToken(),
      ),
      throwsA(
        isA<ShortplayApiException>().having(
          (error) => error.message,
          'message',
          '弹幕暂不可用',
        ),
      ),
    );
    expect(adapter.calls, isEmpty);
    api.dispose();
  });

  test('搜索读取官网搜索接口 JSON，按 hasMore 给出下一页游标', () async {
    final adapter = FakeAdapter(
      (_) => jsonBody({
        'searchList': [
          {
            'doc_type': 23,
            'name': '带花括号的剧',
            'keyword': _series,
            'video_data': {
              'series_id': _series,
              'series_title': '带{花括号}的剧',
              'episode_cnt': '12',
              'series_cover': 'https://img.example.com/s.jpg',
            },
          },
          {'video_data': {}, 'keyword': 'bad'},
        ],
        'totalCount': '104',
        'pageNum': 1,
        'totalPages': 11,
        'hasMore': true,
      }),
    );
    final api = apiWith(adapter);
    final page = await api.searchSeries('穿越', cancelToken: CancelToken());
    expect(page.items.single.title, '带{花括号}的剧');
    expect(page.items.single.episodeCount, 12);
    expect(page.nextOffset, 1);
    final uri = adapter.calls.single.uri;
    expect(uri.path, '/api/search/result');
    expect(uri.queryParameters, {'aid': '8662', 'query': '穿越', 'page': '1'});
    api.dispose();
  });

  test('搜索翻页使用 offset 映射官网页码，末页不返回游标', () async {
    final adapter = FakeAdapter(
      (_) => jsonBody({
        'searchList': [
          {
            'video_data': {'series_id': _series, 'series_title': '末页剧'},
          },
        ],
        'hasMore': false,
      }),
    );
    final api = apiWith(adapter);
    final page = await api.searchSeries(
      '穿越',
      offset: 2,
      cancelToken: CancelToken(),
    );
    expect(page.items.single.title, '末页剧');
    expect(page.nextOffset, isNull);
    expect(adapter.calls.single.uri.queryParameters['page'], '3');
    api.dispose();
  });

  test('搜索结构异常时给出可重试错误', () async {
    final adapter = FakeAdapter((_) => htmlBody('<html>空壳</html>'));
    final api = apiWith(adapter);
    expect(
      () => api.searchSeries('穿越', cancelToken: CancelToken()),
      throwsA(isA<ShortplayApiException>()),
    );
    api.dispose();
  });

  test('分享识别跳过无效候选并返回有效剧名', () async {
    final adapter = FakeAdapter((options) {
      if (options.uri.path != '/player/$_series') {
        return ResponseBody.fromString('', 404);
      }
      return htmlBody(directoryHtml(title: '分享剧'));
    });
    final api = apiWith(adapter);
    final info = await api.fetchShareInfo(
      '快来看 1111111111111111111 和 7679367796244892696 这部剧',
      cancelToken: CancelToken(),
    );
    expect(info.videoId, _series);
    expect(info.title, '分享剧');
    expect(adapter.calls, hasLength(2));
    api.dispose();
  });

  test('分享文本没有数字标识时直接报错', () async {
    final adapter = FakeAdapter((_) => jsonBody({'code': 0}));
    final api = apiWith(adapter);
    expect(
      () => api.fetchShareInfo('没有编号', cancelToken: CancelToken()),
      throwsA(isA<ShortplayApiException>()),
    );
    expect(adapter.calls, isEmpty);
    api.dispose();
  });
}
