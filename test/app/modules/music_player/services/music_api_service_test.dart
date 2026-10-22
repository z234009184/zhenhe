import 'dart:async';
import 'dart:convert';

import 'package:zhenhe/app/modules/music_player/models/track_model.dart';
import 'package:zhenhe/app/modules/music_player/services/music_api_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  test('慢源未返回时先发布快源结果，超时后保留已有歌曲', () async {
    final adapter = _SlowMusicApiAdapter();
    final dio = Dio()..httpClientAdapter = adapter;
    final service = MusicApiService(dio: dio)..onInit();
    final partial = Completer<List<Track>>();
    final pending = service.search(
      '测试',
      sources: const {'netease': true, 'qq': true},
      onResults: (tracks) {
        if (tracks.isNotEmpty && !partial.isCompleted) partial.complete(tracks);
      },
    );
    final tracks = await partial.future.timeout(const Duration(seconds: 2));
    expect(tracks.single.source, 'netease');
    expect(adapter.qq.isCompleted, isFalse);
    adapter.qq.completeError(
      DioException.connectionTimeout(
        requestOptions: RequestOptions(path: '/search'),
        timeout: const Duration(seconds: 10),
      ),
    );
    expect(await pending, hasLength(1));
  });

  test('响应头尾部多余分号在进入 Dio 解析前被兼容', () async {
    final service = MusicApiService(
      dio: Dio()..httpClientAdapter = _SlowMusicApiAdapter(),
    )..onInit();
    final logs = <String>[];
    final original = debugPrint;
    debugPrint = (message, {wrapWidth}) {
      if (message != null) logs.add(message);
    };
    try {
      expect(
        await service.search('测试', sources: const {'netease': true}),
        hasLength(1),
      );
      expect(
        logs.where((line) => line.contains('Failed to parse the media type')),
        isEmpty,
      );
    } finally {
      debugPrint = original;
    }
  });

  test('网易云使用新版 meting 搜索结果并补全歌词', () async {
    final adapter = _MusicApiAdapter();
    final service = MusicApiService(dio: Dio()..httpClientAdapter = adapter);
    service.onInit();

    final tracks = await service.search(
      '测试歌曲',
      sources: const {'netease': true},
    );

    expect(tracks, hasLength(1));
    final track = tracks.single;
    expect(track.songId, '12345');
    expect(track.audioUrl, contains('type=url&id=12345'));

    await service.loadTrackDetails(track);

    expect(track.detailsLoaded, isTrue);
    expect(track.lrc, contains('[00:01.00]测试歌词'));
    expect(
      adapter.requestedUris.any(
        (uri) =>
            uri.host == 'api.vkeys.cn' || uri.queryParameters['type'] == 'song',
      ),
      isFalse,
    );
  });

  test('QQ 使用 song_mid 获取详情并在 Android 优先兼容音频', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final adapter = _MusicApiAdapter();
    final service = MusicApiService(dio: Dio()..httpClientAdapter = adapter);
    service.onInit();

    final tracks = await service.search('测试歌手', sources: const {'qq': true});
    final track = tracks.single;
    await service.loadTrackDetails(track);

    expect(track.songId, '001TESTMID0001');
    expect(track.audioUrl, 'https://stream.qq.test/song-hq.m4a');
    expect(track.quality, 'hq');
    expect(track.lrc, contains('QQ歌词'));
    expect(
      adapter.requestedUris.any((uri) => uri.host == 'apii.xianyuw.cn'),
      isFalse,
    );
  });

  test('旧版 QQ 收藏缺少 song_mid 时重新搜索匹配详情', () async {
    final adapter = _MusicApiAdapter();
    final service = MusicApiService(dio: Dio()..httpClientAdapter = adapter);
    service.onInit();
    final legacyTrack = Track(
      uid: 'qq-legacy-id',
      source: 'qq',
      songId: '123456',
      title: 'QQ测试歌曲',
      artist: 'QQ测试歌手',
      keyword: '测试歌手',
      displayIndex: 1,
    );

    await service.loadTrackDetails(legacyTrack);

    expect(legacyTrack.detailsLoaded, isTrue);
    expect(legacyTrack.audioUrl, isNotNull);
    expect(
      adapter.requestedUris
          .where((uri) => uri.host == 'tang.api.s01s.cn')
          .length,
      2,
    );
  });

  test('JOOX 替换失效咪咕源并验证播放地址可用性', () async {
    final adapter = _MusicApiAdapter();
    final service = MusicApiService(dio: Dio()..httpClientAdapter = adapter);
    service.onInit();

    expect(service.enabledSources.containsKey('migu'), isFalse);
    expect(service.enabledSources['joox'], isTrue);

    final tracks = await service.search('测试歌曲', sources: const {'joox': true});
    final track = tracks.single;
    await service.loadTrackDetails(track);

    expect(track.source, 'joox');
    expect(track.audioUrl, 'https://stream.joox.test/song.flac');
    expect(track.quality, 'lossless');
    expect(track.lrc, contains('JOOX歌词'));
    expect(adapter.requestedMethods.any((method) => method == 'HEAD'), isTrue);
  });
}

class _MusicApiAdapter implements HttpClientAdapter {
  final List<Uri> requestedUris = [];
  final List<String> requestedMethods = [];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requestedUris.add(options.uri);
    requestedMethods.add(options.method);

    if (options.method == 'HEAD') {
      return _response('', contentType: 'audio/flac');
    }

    if (options.uri.host == 'api.qijieya.cn') {
      if (options.uri.queryParameters['type'] == 'search') {
        return _jsonResponse([
          {
            'name': '测试歌曲',
            'artist': '测试歌手',
            'url':
                'https://api.qijieya.cn/meting/?server=netease&type=url&id=12345',
            'pic':
                'https://api.qijieya.cn/meting/?server=netease&type=pic&id=cover',
            'lrc':
                'https://api.qijieya.cn/meting/?server=netease&type=lrc&id=12345',
          },
        ]);
      }
      if (options.uri.queryParameters['type'] == 'lrc') {
        return _response('[00:01.00]测试歌词', contentType: 'text/plain');
      }
    }

    if (options.uri.host == 'tang.api.s01s.cn') {
      if (options.uri.queryParameters.containsKey('mid')) {
        return _jsonResponse({
          'song_mid': '001TESTMID0001',
          'song_title': 'QQ测试歌曲',
          'singer_name': 'QQ测试歌手',
          'album_name': 'QQ测试专辑',
          'album_pic': 'http://image.qq.test/cover.jpg',
          'song_play_url_sq': 'http://stream.qq.test/song.flac',
          'song_play_url_hq': 'http://stream.qq.test/song-hq.m4a',
          'song_lyric': '[00:01.00]QQ歌词',
        });
      }
      return _jsonResponse([
        {
          'song_title': 'QQ测试歌曲',
          'singer_name': 'QQ测试歌手',
          'song_mid': '001TESTMID0001',
          'pay': '免费',
        },
      ]);
    }

    if (options.uri.host == 'apicx.asia') {
      if (options.uri.queryParameters.containsKey('n')) {
        return _jsonResponse({
          'code': 200,
          'data': {
            '歌曲名称': 'JOOX测试歌曲',
            '歌手': 'JOOX测试歌手',
            '专辑': 'JOOX测试专辑',
            '歌词内容': '[00:01.00]JOOX歌词',
            '播放链接': {'无损FLAC': 'https://stream.joox.test/song.flac'},
          },
        });
      }
      return _jsonResponse({
        'code': 200,
        'data': {
          'songs': [
            {
              '歌曲名称': 'JOOX测试歌曲',
              '歌手': 'JOOX测试歌手',
              '专辑': 'JOOX测试专辑',
              '歌曲ID': '10001',
              'songmid': 'JOOXMID10001',
            },
          ],
        },
      });
    }

    return ResponseBody.fromString('Not Found', 404);
  }

  ResponseBody _jsonResponse(Object value) =>
      _response(jsonEncode(value), contentType: 'application/json');

  ResponseBody _response(String body, {required String contentType}) {
    return ResponseBody.fromString(
      body,
      200,
      headers: {
        Headers.contentTypeHeader: [contentType],
        Headers.contentLengthHeader: [utf8.encode(body).length.toString()],
      },
    );
  }
}

class _SlowMusicApiAdapter extends _MusicApiAdapter {
  final qq = Completer<ResponseBody>();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.uri.host == 'tang.api.s01s.cn') return qq.future;
    final response = await super.fetch(options, requestStream, cancelFuture);
    response.headers[Headers.contentTypeHeader] = [
      'application/json; charset=utf-8;',
    ];
    return response;
  }
}
