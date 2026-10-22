import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:zhenhe/app/services/hls_ad_filter/hls_playback_preparer.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'hls_ad_filter_test.dart' show smallPlaylist;

class PlaylistAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final responses = <String, ResponseBody>{};
  bool wasCancelled = false;
  Completer<void>? hold;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    cancelFuture?.then((_) => wasCancelled = true);
    if (hold != null) await hold!.future;
    return responses[options.uri.path] ??
        ResponseBody.fromString(smallPlaylist(), 200);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late PlaylistAdapter adapter;
  late Dio dio;
  setUp(() {
    adapter = PlaylistAdapter();
    dio = Dio()..httpClientAdapter = adapter;
  });
  tearDown(() => dio.close(force: true));

  test('单变体主列表过滤后通过真实本机HTTP提供完整列表', () async {
    adapter.responses['/index.m3u8'] = ResponseBody.fromString(
      '#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=800000\nsub/mixed.m3u8\n',
      200,
    );
    final prepared = await HlsPlaybackPreparer(dio: dio).prepare(
      'https://media.example.test/index.m3u8',
      headers: {'Referer': 'https://media.example.test/'},
    );
    addTearDown(prepared.release);
    expect(prepared.isFiltered, isTrue);
    expect(adapter.requests.map((r) => r.uri.path), [
      '/index.m3u8',
      '/sub/mixed.m3u8',
    ]);
    expect(
      adapter.requests.last.headers['Referer'],
      'https://media.example.test/',
    );
    final client = HttpClient();
    addTearDown(() => client.close(force: true));
    final response = await (await client.getUrl(prepared.playbackUri)).close();
    expect(
      response.headers.contentType!.mimeType,
      'application/vnd.apple.mpegurl',
    );
    final bytes = await response.fold<List<int>>([], (a, b) => a..addAll(b));
    expect(response.contentLength, bytes.length);
    final text = utf8.decode(bytes);
    expect(text, contains('https://media.example.test/sub/film7000001.ts'));
    expect(text, isNot(contains('/ad/')));
    final head = await (await client.openUrl(
      'HEAD',
      prepared.playbackUri,
    )).close();
    expect(head.contentLength, bytes.length);
    expect(await head.fold<int>(0, (a, b) => a + b.length), 0);
    final missing = await (await client.getUrl(
      prepared.playbackUri.replace(path: '/unknown.m3u8'),
    )).close();
    expect(missing.statusCode, 404);
    await missing.drain<void>();
    final post = await (await client.postUrl(prepared.playbackUri)).close();
    expect(post.statusCode, 405);
    await post.drain<void>();
  });

  test('重定向后按实际目录解析保留切片', () async {
    adapter.responses['/index.m3u8'] = ResponseBody(
      Stream.value(Uint8List.fromList(utf8.encode(smallPlaylist()))),
      200,
      redirects: [
        RedirectRecord(
          302,
          'GET',
          Uri.parse('https://media.example.test/redirect/media.m3u8'),
        ),
      ],
    );
    final prepared = await HlsPlaybackPreparer(
      dio: dio,
    ).prepare('https://media.example.test/index.m3u8');
    addTearDown(prepared.release);
    final client = HttpClient();
    addTearDown(() => client.close(force: true));
    final text = await utf8.decoder
        .bind(await (await client.getUrl(prepared.playbackUri)).close())
        .join();
    expect(text, contains('/redirect/film7000000.ts'));
  });

  test('PiP使用权保留列表，最后一个使用者释放才关闭', () async {
    final prepared = await HlsPlaybackPreparer(
      dio: dio,
    ).prepare('https://media.example.test/index.m3u8');
    final pip = prepared.retain();
    await prepared.release();
    await prepared.release();
    final client = HttpClient();
    addTearDown(() => client.close(force: true));
    final response = await (await client.getUrl(prepared.playbackUri)).close();
    expect(response.statusCode, 200);
    await response.drain<void>();
    await pip.release();
    await pip.release();
    expect(prepared.isDisposed, isTrue);
    final newClient = HttpClient();
    addTearDown(() => newClient.close(force: true));
    await expectLater(
      newClient.getUrl(prepared.playbackUri).then((r) => r.close()),
      throwsA(isA<SocketException>()),
    );
  });

  for (final value in {
    '未命中': smallPlaylist().replaceAll('# ppvod-ad-injected v1', '# ordinary'),
    '多变体':
        '#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=1\na.m3u8\n#EXT-X-STREAM-INF:BANDWIDTH=2\nb.m3u8',
    '独立音轨':
        '#EXTM3U\n#EXT-X-MEDIA:TYPE=AUDIO,URI="audio.m3u8"\n#EXT-X-STREAM-INF:BANDWIDTH=1\na.m3u8',
    '循环主列表': '#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=1\nindex.m3u8',
    '非列表': '<html>error</html>',
  }.entries) {
    test('${value.key}直接回退原地址，不建立本地服务', () async {
      adapter.responses['/index.m3u8'] = ResponseBody.fromString(
        value.value,
        200,
      );
      final p = await HlsPlaybackPreparer(
        dio: dio,
      ).prepare('https://media.example.test/index.m3u8');
      addTearDown(p.release);
      expect(p.isFiltered, isFalse);
      expect(p.playbackUri.toString(), 'https://media.example.test/index.m3u8');
    });
  }
  test('非HLS不请求播放列表', () async {
    final p = await HlsPlaybackPreparer(
      dio: dio,
    ).prepare('https://media.example.test/movie.mp4');
    await p.release();
    expect(adapter.requests, isEmpty);
  });
  test('总预算到期后回退，并取消仍在等待的网络请求', () async {
    adapter.hold = Completer<void>();
    final p = await HlsPlaybackPreparer(
      dio: dio,
      budget: const Duration(milliseconds: 30),
    ).prepare('https://media.example.test/index.m3u8');
    await p.release();
    expect(p.isFiltered, isFalse);
    expect(adapter.wasCancelled, isTrue);
    adapter.hold!.complete();
    await Future<void>.delayed(const Duration(milliseconds: 10));
  });
  test('按实际流大小限制，不能依赖Content-Length', () async {
    var cancelled = false;
    final listening = Completer<void>();
    final stream = StreamController<Uint8List>(
      onCancel: () => cancelled = true,
      onListen: listening.complete,
    );
    adapter.responses['/index.m3u8'] = ResponseBody(stream.stream, 200);
    final future = HlsPlaybackPreparer(
      dio: dio,
      maxBytes: 128,
    ).prepare('https://media.example.test/index.m3u8');
    stream.add(Uint8List(129));
    final p = await future;
    await p.release();
    expect(p.isFiltered, isFalse);
    expect(cancelled, isTrue);
    await stream.close();
  });
  test('切集取消在慢速响应流中也立即失效', () async {
    var cancelled = false;
    final listening = Completer<void>();
    final stream = StreamController<Uint8List>(
      onCancel: () => cancelled = true,
      onListen: listening.complete,
    );
    adapter.responses['/index.m3u8'] = ResponseBody(stream.stream, 200);
    final token = CancelToken();
    final future = HlsPlaybackPreparer(
      dio: dio,
    ).prepare('https://media.example.test/index.m3u8', cancelToken: token);
    await listening.future;
    token.cancel('切集');
    await expectLater(future, throwsA(isA<DioException>()));
    expect(cancelled, isTrue);
    await stream.close();
  });
}
