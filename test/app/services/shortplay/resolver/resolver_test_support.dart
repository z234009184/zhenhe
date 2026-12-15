// 取址服务（resolver）客户端测试共用夹具与本地回环测试服务。
// 严格脱敏：不在日志或断言消息中暴露真实凭据。

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:zhenhe/app/data/shortplay/shortplay_danmaku.dart';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api.dart';

const String testSeriesId = '7410000100000000001';
const String testVideoId = '7410000200000000001';

const ShortplayEpisode testEpisode = ShortplayEpisode(
  seriesId: testSeriesId,
  videoId: testVideoId,
  index: 0,
  title: '第1集',
);

const String testKeyHex = 'abcdefabcdefabcdefabcdefabcdef12';
const String testFakeAnonKey = 'test_fake_anon_key_for_unit_test_only';

ShortplayMediaSource testSource({
  String tag = 'inner',
  String definition = '720p',
  List<String> definitions = const <String>['720p'],
}) => ShortplayMediaSource(
  url: Uri.parse('https://cdn.example.com/$tag.mp4?token=inner_secret'),
  keyHex: testKeyHex,
  codec: 'h264',
  definition: definition,
  definitions: definitions,
);

/// 记录调用并返回固定结果的本地旧链路（QuickJS/红果）替身。
class FakeShortplayInner implements ShortplaySource {
  FakeShortplayInner({ShortplayMediaSource? source})
    : source = source ?? testSource();

  final ShortplayMediaSource source;
  final List<String> calls = <String>[];
  bool disposed = false;

  @override
  Future<ShortplayMediaSource> resolve(
    ShortplayEpisode episode, {
    required CancelToken cancelToken,
  }) async {
    calls.add('resolve:${episode.videoId}');
    return source;
  }

  @override
  Future<ShortplayMediaSource> resolveQuality(
    ShortplayEpisode episode, {
    required String definition,
    required CancelToken cancelToken,
  }) async {
    calls.add('resolveQuality:${episode.videoId}:$definition');
    return source;
  }

  @override
  Future<List<ShortplaySeries>> fetchSeries({
    required CancelToken cancelToken,
  }) async {
    calls.add('fetchSeries');
    return const <ShortplaySeries>[];
  }

  @override
  Future<List<ShortplayEpisode>> fetchEpisodes(
    String seriesId, {
    required CancelToken cancelToken,
  }) async {
    calls.add('fetchEpisodes:$seriesId');
    return const <ShortplayEpisode>[testEpisode];
  }

  @override
  Future<ShortplayCatalogPage> fetchCatalog({
    required ShortplayCategory category,
    required ShortplayAudience audience,
    ShortplayCursor? cursor,
    required CancelToken cancelToken,
  }) async {
    calls.add('fetchCatalog');
    return const ShortplayCatalogPage(items: <ShortplaySeries>[]);
  }

  @override
  Future<ShortplayEpisodeDirectory> fetchEpisodeDirectory(
    String seriesId, {
    required CancelToken cancelToken,
  }) async {
    calls.add('fetchEpisodeDirectory:$seriesId');
    return const ShortplayEpisodeDirectory(
      episodes: <ShortplayEpisode>[testEpisode],
    );
  }

  @override
  Future<ShortplaySearchPage> searchSeries(
    String keyword, {
    int offset = 0,
    required CancelToken cancelToken,
  }) async {
    calls.add('searchSeries:$keyword:$offset');
    return const ShortplaySearchPage(items: <ShortplaySeries>[]);
  }

  @override
  Future<ShortplayShareInfo> fetchShareInfo(
    String text, {
    required CancelToken cancelToken,
  }) async {
    calls.add('fetchShareInfo');
    return const ShortplayShareInfo(videoId: testSeriesId);
  }

  @override
  Future<ShortplayDanmakuPage> fetchDanmaku({
    required String episodeId,
    String? seriesId,
    required int durationMs,
    int startOffsetMs = 0,
    String? cursor,
    required CancelToken cancelToken,
  }) async {
    calls.add('fetchDanmaku:$episodeId');
    throw const ShortplayApiException('弹幕暂不可用');
  }

  @override
  void dispose() {
    disposed = true;
  }
}

class CapturedRequest {
  const CapturedRequest({
    required this.method,
    required this.path,
    required this.headers,
    required this.body,
  });

  final String method;
  final String path;
  final Map<String, String> headers;
  final Map<String, dynamic>? body;
}

/// 本地回环 HTTP 服务，用于真实验证请求体、鉴权头、状态码与超时。
class TestResolverServer {
  TestResolverServer._(this._server);

  final HttpServer _server;
  final List<CapturedRequest> requests = <CapturedRequest>[];
  Future<void> Function(HttpRequest request, TestResolverServer server)?
  handler;

  int get port => _server.port;
  String get baseUrl => 'http://127.0.0.1:$port';
  int get requestCount => requests.length;
  int get connectionCount => _server.connectionsInfo().total;

  static Future<TestResolverServer> start([
    Future<void> Function(HttpRequest request, TestResolverServer server)?
    handler,
  ]) async {
    final socket = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final instance = TestResolverServer._(socket)..handler = handler;
    socket.listen((request) async {
      final raw = await utf8.decoder.bind(request).join();
      Map<String, dynamic>? body;
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) body = Map<String, dynamic>.from(decoded);
      } catch (_) {
        body = null;
      }
      final headers = <String, String>{};
      request.headers.forEach((name, values) {
        headers[name.toLowerCase()] = values.join(',');
      });
      instance.requests.add(
        CapturedRequest(
          method: request.method,
          path: request.uri.path,
          headers: headers,
          body: body,
        ),
      );
      try {
        await instance.handler?.call(request, instance);
      } catch (_) {
        // 客户端超时或取消断开连接时忽略写回异常。
      }
    });
    return instance;
  }

  Future<void> respond(
    HttpRequest request,
    int status,
    Object body, {
    Duration? delay,
  }) async {
    if (delay != null) await Future<void>.delayed(delay);
    request.response.statusCode = status;
    request.response.headers.contentType = ContentType.json;
    request.response.write(jsonEncode(body));
    await request.response.close();
  }

  Future<void> respondRaw(
    HttpRequest request,
    int status,
    String rawBody, {
    Duration? delay,
  }) async {
    if (delay != null) await Future<void>.delayed(delay);
    request.response.statusCode = status;
    request.response.headers.contentType = ContentType.text;
    request.response.write(rawBody);
    await request.response.close();
  }

  Future<void> close() => _server.close(force: true);
}

Map<String, dynamic> resolverResponse({List<Map<String, dynamic>>? streams}) =>
    <String, dynamic>{
      'source': 'mydouyin',
      'streams':
          streams ??
          <Map<String, dynamic>>[
            <String, dynamic>{
              'quality': '1080p',
              'codec': 'hevc',
              'url': 'https://cdn.example.com/1080.mp4?token=service_secret',
              'key_hex': testKeyHex,
              'kid': 'k1',
            },
            <String, dynamic>{
              'quality': '720p',
              'codec': 'h264',
              'url': 'https://cdn.example.com/720.mp4?token=service_secret',
              'key_hex': testKeyHex,
              'kid': 'k1',
            },
            <String, dynamic>{
              'quality': '480p',
              'codec': 'h264',
              'url': 'https://cdn.example.com/480.mp4?token=service_secret',
              'key_hex': testKeyHex,
              'kid': 'k1',
            },
          ],
      'expires_at': DateTime.utc(
        2026,
        12,
        15,
      ).add(const Duration(hours: 6)).toIso8601String(),
    };

Map<String, dynamic> episodeJson(
  String videoId,
  int index, {
  String? title,
  int durationMs = 90000,
  String contentType = 'video/mp4',
}) => <String, dynamic>{
  'video_id': videoId,
  'index': index,
  'title': title ?? '第$index集',
  'duration_ms': durationMs,
  'content_type': contentType,
};

Map<String, dynamic> episodesJson({
  String seriesId = testSeriesId,
  String title = '测试短剧标题',
  required List<Map<String, dynamic>> episodes,
  int? total,
}) => <String, dynamic>{
  'series': <String, dynamic>{'id': seriesId, 'title': title},
  'episodes': episodes,
  'total': total ?? episodes.length,
};
