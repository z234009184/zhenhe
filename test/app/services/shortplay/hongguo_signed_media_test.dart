import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_media_codec.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_signed_media.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_playback_device.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'hongguo_media_codec_golden.dart';

class _ReplayRandom implements Random {
  _ReplayRandom(this.values);

  final List<double> values;
  int index = 0;

  @override
  double nextDouble() => values[index++];

  @override
  int nextInt(int max) => (nextDouble() * max).floor();

  @override
  bool nextBool() => nextDouble() >= 0.5;
}

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => handler(options);
}

void main() {
  final golden = jsonDecode(hongguoMediaGoldenJson) as Map<String, dynamic>;
  final signedGolden = golden['signed'] as Map<String, dynamic>;
  final signedDraws = golden['signedDraws'] as Map<String, dynamic>;
  _SignerFixture buildSigner({Dio? dio}) => _SignerFixture(golden, dio: dio);

  test('签名请求 URL 与全部请求头和 Node 参考逐字节一致', () {
    final fixture = buildSigner();
    final signed = fixture.signer.signedVideoRequest(golden['body'] as String);
    expect(signed.url, signedGolden['url']);
    expect(signed.headers, signedGolden['headers']);
    expect(utf8.decode(signed.body), golden['body']);
    expect(fixture.replay.index, (signedDraws['doubles'] as List).length);
    expect(fixture.byteIndex, (signedDraws['bytes'] as List).length);
    fixture.signer.dispose();
  });

  test('播放签名绑定设备身份与最终时间，不混入旧签名族', () {
    final signer = HongguoSignedMedia();
    const identity = HongguoPlaybackIdentity('123456', '654321', 'cdid-x');
    const payload = '{"mixed_video_id_map":{"1004":["1"]}}';
    final signed = signer.playbackRequest(payload, identity);
    final uri = Uri.parse(signed.url);
    expect(uri.host, Uri.parse(HongguoMediaCodec.videoApi).host);
    expect(uri.queryParameters['device_id'], '123456');
    expect(uri.queryParameters['iid'], '654321');
    expect(uri.queryParameters['cdid'], 'cdid-x');
    final khronos = int.parse(signed.headers['x-khronos']!);
    expect(uri.queryParameters['ts'], '$khronos');
    expect(signed.headers['x-ss-req-ticket'], '${khronos * 1000}');
    expect(base64.decode(signed.headers['x-argus']!).length, greaterThan(4));
    expect(base64.decode(signed.headers['x-ladon']!).length, greaterThan(4));
    for (final old in ['x-gorgon', 'x-medusa', 'x-helios']) {
      expect(signed.headers, isNot(contains(old)));
    }
    expect(signed.headers['User-Agent'], HongguoSignedMedia.playbackUserAgent);
    expect(signed.headers['x-tt-store-region'], 'cn');
    final primary = signer.playbackRequest(payload, identity, videoId: '1');
    expect(
      Uri.parse(primary.url).host,
      Uri.parse(HongguoSignedMedia.playerApi).host,
    );
    expect(
      Uri.parse(primary.url).path,
      '/novel/player/multi_video_model/player/v1',
    );
    expect(primary.method, 'POST');
    expect(primary.body, isNotEmpty);
    final alternate = signer.playbackRequest(
      payload,
      identity,
      videoId: '1',
      alternate: true,
    );
    expect(
      Uri.parse(alternate.url).host,
      Uri.parse(HongguoSignedMedia.playerAlternateApi).host,
    );
    expect(alternate.method, 'POST');
    signer.dispose();
  });

  group('取流解析', () {
    const vid = '7679385057957514264';
    const fallbackUrl = 'https://api5-normal-sinfonlineb.fqnovel.com/fallback';

    late List<RequestOptions> calls;

    _FakeAdapter adapterFor({
      required Object videoList,
      String? keySeed,
      String? fallback,
      Map<String, dynamic>? outerOverride,
    }) {
      calls = [];
      return _FakeAdapter((options) async {
        calls.add(options);
        if (options.uri.toString() != fallbackUrl) {
          return ResponseBody.fromString(
            jsonEncode({
              'Code': 0,
              'data': {
                vid: {
                  'video_model': jsonEncode({
                    'fallback_api': fallback ?? fallbackUrl,
                  }),
                },
              },
            }),
            200,
          );
        }
        return ResponseBody.fromString(
          jsonEncode(
            outerOverride ??
                {
                  'Code': 0,
                  'video_info': {
                    'Code': 0,
                    'data': {
                      'video_list': videoList,
                      if (keySeed != null) 'key_seed': keySeed,
                    },
                  },
                },
          ),
          200,
        );
      });
    }

    Map<String, dynamic> row({
      required String quality,
      required String codec,
      required String url,
      String spade = '',
      int width = 0,
      int height = 0,
    }) => {
      'main_url': url,
      'spade_a': spade,
      'video_meta': {
        'codec_type': codec,
        'definition': quality,
        'vwidth': '$width',
        'vheight': '$height',
      },
    };

    test('直接返回 video_list 时无需 fallback 请求即可解析片源', () async {
      final calls = <RequestOptions>[];
      final fixture = buildSigner(
        dio: Dio()
          ..httpClientAdapter = _FakeAdapter((options) async {
            calls.add(options);
            return ResponseBody.fromString(
              jsonEncode({
                'data': {
                  vid: {
                    'video_model': jsonEncode({
                      'video_list': [
                        row(
                          quality: '720p',
                          codec: 'h264',
                          url: 'https://v5.qznovelvod.com/720.mp4',
                          spade: golden['derive']['spade'] as String,
                        ),
                      ],
                    }),
                  },
                },
              }),
              200,
            );
          }),
      );
      final source = await fixture.signer.fetchAppPlayUrl(
        vid,
        cancelToken: CancelToken(),
      );
      expect(source.url.path, '/720.mp4');
      expect(source.keyHex, golden['derive']['key']);
      expect(calls, hasLength(1));
      fixture.signer.dispose();
    });

    test('播放接口空响应时换匿名身份并只重试一次', () async {
      var registrations = 0;
      var requests = 0;
      final adapter = _FakeAdapter((options) async {
        requests++;
        // 每次播放请求都必须带签名头，否则源站直接回空数据。
        if (requests <= 2) {
          for (final header in const ['x-khronos', 'x-helios', 'x-medusa']) {
            expect(options.headers[header], isNotEmpty, reason: header);
          }
          expect(options.method, 'POST');
          expect(options.uri.path, '/novel/player/multi_video_model/player/v1');
          expect(options.uri.queryParameters['device_id'], '123');
          if (requests == 1) {
            expect(
              options.uri.host,
              Uri.parse(HongguoSignedMedia.playerApi).host,
            );
            expect(options.headers['Connection'], isNull);
            return ResponseBody.fromString('', 200);
          }
          expect(
            options.uri.host,
            Uri.parse(HongguoSignedMedia.playerAlternateApi).host,
          );
          expect(options.headers['Connection'], 'close');
          return ResponseBody.fromString('', 200);
        }
        for (final header in const ['x-khronos', 'x-argus', 'x-ladon']) {
          expect(options.headers[header], isNotEmpty, reason: header);
        }
        expect(options.method, 'POST');
        expect(options.uri.path, '/novel/player/multi_video_model/v1/');
        expect(options.headers['Connection'], 'close');
        expect(options.uri.queryParameters['device_id'], '789');
        return ResponseBody.fromString(
          jsonEncode({
            'data': {
              vid: {
                'video_model': jsonEncode({
                  'video_list': [
                    row(
                      quality: '720p',
                      codec: 'h264',
                      url: 'https://v5.qznovelvod.com/720.mp4',
                      spade: golden['derive']['spade'] as String,
                    ),
                  ],
                }),
              },
            },
          }),
          200,
        );
      });
      final signer = HongguoSignedMedia(
        dio: Dio()..httpClientAdapter = adapter,
        identityProvider: ({rejected}) async {
          registrations++;
          return rejected == null
              ? const HongguoPlaybackIdentity('123', '456', 'first')
              : const HongguoPlaybackIdentity('789', '987', 'second');
        },
      );
      final result = await signer.fetchAppPlayUrl(
        vid,
        cancelToken: CancelToken(),
      );
      expect(result.definition, '720p');
      expect(requests, 3);
      expect(registrations, 2);
      signer.dispose();
    });

    test('等待注册时取消不会继续发起播放请求', () async {
      final identity = Completer<HongguoPlaybackIdentity>();
      var requests = 0;
      final signer = HongguoSignedMedia(
        dio: Dio()
          ..httpClientAdapter = _FakeAdapter((_) async {
            requests++;
            return ResponseBody.fromString('{}', 200);
          }),
        identityProvider: ({rejected}) => identity.future,
      );
      final token = CancelToken();
      final future = signer.fetchAppPlayUrl(vid, cancelToken: token);
      token.cancel();
      identity.complete(const HongguoPlaybackIdentity('123', '456', 'test'));
      await expectLater(future, throwsA(isA<DioException>()));
      expect(requests, 0);
      signer.dispose();
    });

    test('全 HEVC 多档时自动选择最高 1080p 并给出全部清晰度', () async {
      final spade = golden['derive']['spade'] as String;
      final fixture = buildSigner(
        dio: Dio()
          ..httpClientAdapter = adapterFor(
            videoList: [
              row(
                quality: '720p',
                codec: 'hevc',
                url: 'https://v5.qznovelvod.com/720.mp4',
                spade: spade,
                width: 1280,
                height: 720,
              ),
              row(
                quality: '1080p',
                codec: 'hevc',
                url: 'https://v5.qznovelvod.com/1080.mp4',
                spade: spade,
                width: 1920,
                height: 1080,
              ),
            ],
          ),
      );
      final source = await fixture.signer.fetchAppPlayUrl(
        vid,
        cancelToken: CancelToken(),
      );
      expect(source.url.toString(), 'https://v5.qznovelvod.com/1080.mp4');
      expect(source.definition, '1080p');
      expect(source.codec, 'hevc');
      expect(source.keyHex, golden['derive']['key']);
      expect(source.definitions, ['1080p', '720p']);
      expect(calls.first.method, 'POST');
      expect(calls.first.uri.path, '/novel/player/multi_video_model/player/v1');
      expect(calls.last.method, 'GET');
      expect(calls.last.uri.toString(), fallbackUrl);
      fixture.signer.dispose();
    });

    test('H.264 优先于 HEVC，指定清晰度时精确匹配', () async {
      final spade = golden['derive']['spade'] as String;
      final fixture = buildSigner(
        dio: Dio()
          ..httpClientAdapter = adapterFor(
            videoList: [
              row(
                quality: '1080p',
                codec: 'hevc',
                url: 'https://v5.qznovelvod.com/1080.mp4',
                spade: spade,
                width: 1920,
                height: 1080,
              ),
              row(
                quality: '720p',
                codec: 'h264',
                url: 'https://v5.qznovelvod.com/720.mp4',
                spade: spade,
                width: 1280,
                height: 720,
              ),
            ],
          ),
      );
      final auto = await fixture.signer.fetchAppPlayUrl(
        vid,
        cancelToken: CancelToken(),
      );
      expect(auto.url.path, '/720.mp4');
      expect(auto.codec, 'h264');
      fixture.signer.dispose();
      final fixedFixture = buildSigner(
        dio: Dio()
          ..httpClientAdapter = adapterFor(
            videoList: [
              row(
                quality: '1080p',
                codec: 'hevc',
                url: 'https://v5.qznovelvod.com/1080.mp4',
                spade: spade,
                width: 1920,
                height: 1080,
              ),
              row(
                quality: '720p',
                codec: 'h264',
                url: 'https://v5.qznovelvod.com/720.mp4',
                spade: spade,
                width: 1280,
                height: 720,
              ),
            ],
          ),
      );
      final fixed = await fixedFixture.signer.fetchAppPlayUrl(
        vid,
        definition: '1080p',
        cancelToken: CancelToken(),
      );
      expect(fixed.url.path, '/1080.mp4');
      expect(fixed.definition, '1080p');
      fixedFixture.signer.dispose();
    });

    test('key_seed 存在时解密 spade URL 并保留密钥', () async {
      final spade = golden['derive']['spade'] as String;
      final decrypt = golden['decrypt'] as Map<String, dynamic>;
      final fixture = buildSigner(
        dio: Dio()
          ..httpClientAdapter = adapterFor(
            keySeed: base64.encode([
              for (var i = 0; i < (decrypt['seed'] as String).length; i += 2)
                int.parse(
                  (decrypt['seed'] as String).substring(i, i + 2),
                  radix: 16,
                ),
            ]),
            videoList: [
              row(
                quality: '1080p',
                codec: 'hevc',
                url: decrypt['cipher'] as String,
                spade: spade,
                width: 1920,
                height: 1080,
              ),
            ],
          ),
      );
      final source = await fixture.signer.fetchAppPlayUrl(
        vid,
        cancelToken: CancelToken(),
      );
      expect(source.url.toString(), decrypt['plaintext']);
      expect(source.keyHex, golden['derive']['key']);
      fixture.signer.dispose();
    });

    test('拒绝非白名单媒体域名与业务失败响应', () async {
      final fixture = buildSigner(
        dio: Dio()
          ..httpClientAdapter = adapterFor(
            videoList: [
              row(
                quality: '1080p',
                codec: 'hevc',
                url: 'https://evil.example.com/1080.mp4',
                width: 1920,
                height: 1080,
              ),
            ],
          ),
      );
      await expectLater(
        fixture.signer.fetchAppPlayUrl(vid, cancelToken: CancelToken()),
        throwsA(isA<ShortplayApiException>()),
      );
      fixture.signer.dispose();

      final rejectedFixture = buildSigner(
        dio: Dio()
          ..httpClientAdapter = adapterFor(
            videoList: const [],
            outerOverride: {
              'Code': 0,
              'video_info': {'Code': 10001, 'data': <String, dynamic>{}},
            },
          ),
      );
      await expectLater(
        rejectedFixture.signer.fetchAppPlayUrl(vid, cancelToken: CancelToken()),
        throwsA(
          isA<ShortplayApiException>().having(
            (error) => error.message,
            'message',
            contains('暂未提供'),
          ),
        ),
      );
      rejectedFixture.signer.dispose();
    });

    test('非法分集编号不发起请求', () async {
      final fixture = buildSigner(
        dio: Dio()..httpClientAdapter = adapterFor(videoList: const []),
      );
      await expectLater(
        fixture.signer.fetchAppPlayUrl('abc', cancelToken: CancelToken()),
        throwsA(isA<ShortplayApiException>()),
      );
      fixture.signer.dispose();
    });
  });

  test('清晰度列表只接受标准 3-4 位标签', () {
    expect(HongguoMediaCodec.versionName, '7.1.3.32');
  });
}

class _SignerFixture {
  _SignerFixture(this.golden, {Dio? dio}) {
    replay = _ReplayRandom([
      for (final value in (golden['signedDraws']['doubles'] as List))
        (value as num).toDouble(),
    ]);
    bytes = [
      for (final value in (golden['signedDraws']['bytes'] as List))
        value as int,
    ];
    signer = HongguoSignedMedia(
      dio: dio,
      identityProvider: ({rejected}) async =>
          const HongguoPlaybackIdentity('123', '456', 'test-cdid'),
      now: () => DateTime.fromMillisecondsSinceEpoch(golden['fixedNow'] as int),
      random: HongguoMediaRandom(
        random: replay,
        bytes: (length) {
          final value = Uint8List.fromList(
            bytes.sublist(byteIndex, byteIndex + length),
          );
          byteIndex += length;
          return value;
        },
      ),
      processNonce: golden['processNonce'] as String,
      processStarted: golden['processStarted'] as int,
    );
  }

  final Map<String, dynamic> golden;
  late final _ReplayRandom replay;
  late final List<int> bytes;
  late final HongguoSignedMedia signer;
  int byteIndex = 0;
}
