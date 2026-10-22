import 'dart:convert';
import 'dart:io';

import 'package:zhenhe/app/services/casting/cast_media_relay.dart';
import 'package:zhenhe/app/services/casting/cast_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late HttpServer upstream;
  late CastMediaRelay relay;

  setUp(() async {
    upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    relay = CastMediaRelay();
  });

  tearDown(() async {
    await relay.stop();
    await upstream.close(force: true);
  });

  test('代理转发 Range 并保留 206 元数据', () async {
    upstream.listen((request) async {
      expect(request.headers.value(HttpHeaders.rangeHeader), 'bytes=2-5');
      request.response
        ..statusCode = HttpStatus.partialContent
        ..headers.set(HttpHeaders.contentRangeHeader, 'bytes 2-5/8')
        ..contentLength = 4
        ..add(utf8.encode('2345'));
      await request.response.close();
    });
    final url = await relay.start(
      media: CastMediaRequest(
        url: 'http://127.0.0.1:${upstream.port}/video.mp4',
        title: '测试',
        mimeType: 'video/mp4',
        isLive: false,
      ),
      receiverEndpoint: '',
    );
    final client = HttpClient();
    final request = await client.getUrl(Uri.parse(url));
    request.headers.set(HttpHeaders.rangeHeader, 'bytes=2-5');
    final response = await request.close();

    expect(response.statusCode, HttpStatus.partialContent);
    expect(
      response.headers.value(HttpHeaders.contentRangeHeader),
      'bytes 2-5/8',
    );
    expect(await utf8.decoder.bind(response).join(), '2345');
    client.close(force: true);
  });

  test('HLS 相对地址和 URI 属性改写到带令牌的代理地址', () async {
    upstream.listen((request) async {
      request.response.headers.contentType = ContentType(
        'application',
        'vnd.apple.mpegurl',
      );
      request.response.write('''#EXTM3U
#EXT-X-KEY:METHOD=AES-128,URI="key.bin?token=abc"
#EXT-X-MAP:URI="init.mp4"
segment.ts?part=1
''');
      await request.response.close();
    });
    final url = await relay.start(
      media: CastMediaRequest(
        url: 'http://127.0.0.1:${upstream.port}/live/index.m3u8?auth=x',
        title: '直播',
        mimeType: 'application/vnd.apple.mpegurl',
        isLive: true,
      ),
      receiverEndpoint: '',
    );
    final client = HttpClient();
    final response = await (await client.getUrl(Uri.parse(url))).close();
    final body = await utf8.decoder.bind(response).join();

    expect(body, contains('URI="http://'));
    expect(body, contains('/cast/'));
    expect(body, isNot(contains('URI="key.bin')));
    expect(body, isNot(contains('\nsegment.ts')));
    client.close(force: true);
  });

  test('HLS 主列表的音轨和 I-Frame URI 均被改写', () async {
    upstream.listen((request) async {
      request.response.headers.contentType = ContentType(
        'application',
        'x-mpegURL',
      );
      request.response.write('''#EXTM3U
#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="audio",URI="audio/zh.m3u8?sig=1"
#EXT-X-I-FRAME-STREAM-INF:BANDWIDTH=1000,URI="iframe/index.m3u8"
#EXT-X-STREAM-INF:BANDWIDTH=2000,AUDIO="audio"
video/main.m3u8?token=2
''');
      await request.response.close();
    });
    final url = await relay.start(
      media: CastMediaRequest(
        url: 'http://127.0.0.1:${upstream.port}/master.m3u8',
        title: '直播',
        mimeType: 'application/vnd.apple.mpegurl',
        isLive: true,
      ),
      receiverEndpoint: '',
    );
    final client = HttpClient();
    final response = await (await client.getUrl(Uri.parse(url))).close();
    final body = await utf8.decoder.bind(response).join();

    expect(RegExp(r'/cast/').allMatches(body).length, 3);
    expect(body, isNot(contains('URI="audio/')));
    expect(body, isNot(contains('URI="iframe/')));
    expect(body, isNot(contains('\nvideo/main')));
    client.close(force: true);
  });

  test('错误令牌不会访问上游', () async {
    var upstreamRequests = 0;
    upstream.listen((request) async {
      upstreamRequests++;
      await request.response.close();
    });
    final url = await relay.start(
      media: CastMediaRequest(
        url: 'http://127.0.0.1:${upstream.port}/video.mp4',
        title: '测试',
        mimeType: 'video/mp4',
        isLive: false,
      ),
      receiverEndpoint: '',
    );
    final uri = Uri.parse(url);
    final invalid = uri.replace(path: '/cast/invalid-token');
    final client = HttpClient();
    final response = await (await client.getUrl(invalid)).close();

    expect(response.statusCode, HttpStatus.forbidden);
    expect(upstreamRequests, 0);
    client.close(force: true);
  });
}
