// 红果短剧 QuickJS 双入口（fetchEpisodeList + resolve）自动化单元测试。
// 覆盖：
// 1. 64 位大整数防截断（19 位 series_id/vid/item_id/video_id 尾数精度、2^53 边界、字符串字面量与浮点数不误伤）；
// 2. 双入口导出合同与存量 1.0.0+26112701 向后兼容；
// 3. HongguoShortplayApi 分集与播放共享单一 ShortplayBundleManager / ShortplayJsRuntime；
// 4. 拒绝空列表、残缺 5 集预览、v1_ 混淆串、跨剧集串台与重复 ID（含 Web 兜底侧）；
// 5. 远端坏包回退内置双入口包 + 连续 3 次失败熔断 + 存量 1.0.0 单入口远端包平滑兼容 + Runtime 刷新租约并发保护。
//
// 严格脱敏：禁止输出任何真实密钥、签名值、token、cookie、完整带签 URL 或完整 keyHex。

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:ed25519_edwards/ed25519_edwards.dart' as ed;
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_js_playback_resolver.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_shortplay_api.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_signed_media.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_web_api.dart';
import 'package:zhenhe/app/services/shortplay/js/shortplay_bundle_manager.dart';
import 'package:zhenhe/app/services/shortplay/js/shortplay_js_runtime.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api.dart';

const _builtinBundlePath =
    'assets/shortplay_bundles/hongguo_playback_builtin.bundle.js';
const _seriesId = '7706908220253555737';
const _ep1Vid = '7706908220253555738';
const _ep2Vid = '7706908220253555739';
const _ep3Vid = '7706908220253555740';
const _spade = 'orwsx1e/KvBRix/HUrwv93+NAsN7uQLEebwE83mOMsNhuymjow==';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);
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

ResponseBody _rawJsonResp(String rawJson, {int statusCode = 200}) =>
    ResponseBody.fromString(
      rawJson,
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

ResponseBody _jsonResp(Object data, {int statusCode = 200}) =>
    _rawJsonResp(jsonEncode(data), statusCode: statusCode);

Map<String, dynamic> _signedManifest({
  required ed.PrivateKey signingKey,
  required String version,
  required String bundleCode,
  required String bundleUrl,
  int contractVersion = 2,
  List<String> capabilities = const <String>['resolve', 'fetchEpisodeList'],
}) {
  final sha256 = ShortplayBundleManager.sha256OfString(bundleCode);
  final canonical = '$version|$sha256|1.0.0';
  final sig = base64.encode(
    ed.sign(signingKey, Uint8List.fromList(utf8.encode(canonical))),
  );
  return {
    'version': version,
    'contractVersion': contractVersion,
    'capabilities': capabilities,
    'bundleFile': '$version.bundle.js',
    'bundleUrl': bundleUrl,
    'sha256': sha256,
    'minHostVersion': '1.0.0',
    'signature': sig,
  };
}

void main() {
  late Directory tempDir;
  late String builtinBundleSource;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('shortplay-dual-entry-');
    builtinBundleSource = File(_builtinBundlePath).readAsStringSync();
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('1. 64 位大整数防截断（Dart 桥接层 + QuickJS 引擎层）', () {
    test('未加引号的 19 位十进制整数与 2^53 边界零精度丢失，且不污染字符串字面量与浮点数', () {
      const rawJson =
          '{'
          '"code":0,'
          '"safe_max":9007199254740991,'
          '"unsafe_plus_1":9007199254740992,'
          '"unsafe_plus_2":9007199254740993,'
          '"negative_big":-7706908220253555737,'
          '"duration":68.123456789012345,'
          '"intro":"简介内含伪造文本 \\"vid\\": 7706908220253555737, 9999999999999999999 不得被加引号",'
          '"array_ids":[7706908220253555737,7706908220253555738,7706908220253555739],'
          '"data":{"video_data":{'
          '"series_id":7706908220253555737,'
          '"series_title":"测试短剧",'
          '"episode_cnt":3,'
          '"video_list":['
          '{"vid":7706908220253555738,"vid_index":1,"title":"第1集"},'
          '{"vid":7706908220253555739,"vid_index":2,"title":"第2集"},'
          '{"vid":7706908220253555740,"vid_index":3,"title":"第3集"}'
          ']}}}'
          '';

      // 1) Dart 侧静态保护验证
      final dartProtected = ShortplayJsRuntime.preserveLargeJsonIntegers(
        rawJson,
      );
      final dartDecoded = jsonDecode(dartProtected) as Map<String, dynamic>;
      expect(dartDecoded['safe_max'], 9007199254740991);
      expect(dartDecoded['unsafe_plus_1'], '9007199254740992');
      expect(dartDecoded['unsafe_plus_2'], '9007199254740993');
      expect(dartDecoded['negative_big'], '-7706908220253555737');
      expect(dartDecoded['duration'], isA<double>());
      expect(
        dartDecoded['intro'],
        '简介内含伪造文本 "vid": 7706908220253555737, 9999999999999999999 不得被加引号',
      );
      expect(dartDecoded['array_ids'], [
        '7706908220253555737',
        '7706908220253555738',
        '7706908220253555739',
      ]);

      // 2) QuickJS 侧双入口解析验证（直接喂裸 64 位整数 JSON，验证尾数 738/739/740 绝不坍缩成 700）
      final runtime = ShortplayJsRuntime()..loadBundle(builtinBundleSource);
      addTearDown(runtime.dispose);

      final jsSafe =
          jsonDecode(
                runtime.evalString(
                  'globalThis.__shortplayBundle.resolver.preserveLargeJsonIntegers(${jsonEncode(rawJson)})',
                ),
              )
              as Map<String, dynamic>;
      expect(jsSafe['unsafe_plus_1'], '9007199254740992');
      expect(jsSafe['unsafe_plus_2'], '9007199254740993');
      expect(jsSafe['array_ids'], [_seriesId, _ep1Vid, _ep2Vid]);

      final parsedDir = runtime.parseEpisodeListResponse(rawJson, _seriesId);
      expect(parsedDir['status'], 'ok');
      final result = parsedDir['result'] as Map<String, dynamic>;
      expect(result['seriesId'], _seriesId);
      final episodes = (result['episodes'] as List)
          .cast<Map<String, dynamic>>();
      expect(episodes.map((e) => e['videoId']).toList(), [
        _ep1Vid,
        _ep2Vid,
        _ep3Vid,
      ]);
      expect(episodes.map((e) => e['itemId']).toList(), [
        _ep1Vid,
        _ep2Vid,
        _ep3Vid,
      ]);
    });
  });

  group('2. 双入口合同导出与向后兼容', () {
    test('内置 2.0.0 bundle 同时导出顶层 fetchEpisodeList + resolve 并保持 1.0.0 兼容方法', () {
      final runtime = ShortplayJsRuntime()..loadBundle(builtinBundleSource);
      addTearDown(runtime.dispose);

      expect(runtime.bundleContractVersion, 2);
      expect(runtime.supportsEpisodeList, isTrue);

      final contractShape =
          jsonDecode(
                runtime.evalString('''
          JSON.stringify({
            version: globalThis.__shortplayBundle.version,
            contractVersion: globalThis.__shortplayBundle.contractVersion,
            capabilities: globalThis.__shortplayBundle.capabilities,
            topFetchType: typeof globalThis.__shortplayBundle.fetchEpisodeList,
            topResolveType: typeof globalThis.__shortplayBundle.resolve,
            legacyMethods: [
              'buildRegisterRequest',
              'parseRegisterResponse',
              'buildPlaybackRoutes',
              'parsePlaybackResponse',
              'parseFallbackResponse'
            ].every(k => typeof globalThis.__shortplayBundle.resolver[k] === 'function')
          })
        '''),
              )
              as Map<String, dynamic>;

      expect(contractShape['version'], '2.0.0');
      expect(contractShape['contractVersion'], 2);
      expect(contractShape['capabilities'], ['resolve', 'fetchEpisodeList']);
      expect(contractShape['topFetchType'], 'function');
      expect(contractShape['topResolveType'], 'function');
      expect(contractShape['legacyMethods'], isTrue);

      // 通过同步宿主桥直接驱动 JS 顶层双入口函数
      runtime.setSyncHttpTransport((req) {
        final url = req['url'] as String? ?? '';
        if (url.contains('device_register')) {
          return '{"code":0,"device_id":7700000000000000001,"install_id":7700000000000000002}';
        }
        if (url.contains('video_detail/v1')) {
          return '{"code":0,"data":{"video_data":{'
              '"series_id":$_seriesId,'
              '"series_title":"双入口测试剧",'
              '"series_cover":"https://img.example.com/cover.jpg",'
              '"episode_cnt":2,'
              '"series_status":"1",'
              '"video_list":['
              '{"vid":$_ep2Vid,"vid_index":2,"title":"大结局"},'
              '{"vid":$_ep1Vid,"vid_index":1,"title":"开篇"}'
              ']}}}';
        }
        if (url.contains('preload/v1')) {
          return jsonEncode({
            'code': 0,
            'data': {
              '1004': {
                _ep1Vid: {
                  'video_model': jsonEncode({
                    'video_id': _ep1Vid,
                    'video_list': {
                      'v1': {
                        'codec_type': 'h264',
                        'definition': '1080p',
                        'vwidth': 1080,
                        'vheight': 1920,
                        'spade_a': _spade,
                        'main_url': 'https://v3.fqnovelvod.com/ep1/1080p.mp4',
                      },
                    },
                  }),
                },
              },
            },
          });
        }
        return '';
      });

      final epList = runtime.invokeFetchEpisodeList(_seriesId);
      expect(epList['seriesId'], _seriesId);
      expect(epList['title'], '双入口测试剧');
      expect(epList['status'], '已完结');
      expect(epList['episodeCount'], 2);
      final eps = (epList['episodes'] as List).cast<Map<String, dynamic>>();
      expect(eps[0]['videoId'], _ep1Vid);
      expect(eps[0]['index'], 0);
      expect(eps[1]['videoId'], _ep2Vid);
      expect(eps[1]['index'], 1);

      final media = runtime.invokeResolve(_ep1Vid);
      expect(media['definition'], '1080p');
      expect(media['codec'], 'h264');
      expect((media['keyHex'] as String).length, 32);
    });
  });

  group('3. 客户端业务接入、共享 Runtime 与脏数据拒绝', () {
    ShortplayBundleManager createOfflineManager({String? builtinSource}) =>
        ShortplayBundleManager(
          cacheDir: tempDir,
          manifestUri: Uri.parse('http://127.0.0.1:1/manifest.json'),
          remoteManifestUrlLoader: () async => null,
          builtinVersion: '2.0.0-builtin',
          builtinSource: builtinSource ?? builtinBundleSource,
        );

    test(
      'HongguoShortplayApi 分集目录、分享识别与播放取流共享单一 BundleManager 与 Runtime',
      () async {
        var manifestCalls = 0;
        final adapter = _FakeAdapter((options) {
          final path = options.uri.path;
          if (path.endsWith('/manifest.json')) {
            manifestCalls++;
            return ResponseBody.fromString('offline', 503);
          }
          if (path.contains('device_register')) {
            return _rawJsonResp(
              '{"code":0,"device_id":1234567890123456789,"install_id":2234567890123456789}',
            );
          }
          if (path.contains('video_detail/v1')) {
            return _rawJsonResp(
              '{"code":0,"data":{"video_data":{'
              '"series_id":$_seriesId,'
              '"series_title":"共享运行时短剧",'
              '"series_cover":"https://img.example.com/c.jpg",'
              '"series_intro":"全集完整简介",'
              '"episode_cnt":2,'
              '"category_list":[{"name":"逆袭"},{"name":"都市"}],'
              '"video_list":['
              '{"vid":$_ep1Vid,"vid_index":1,"title":"第1集"},'
              '{"vid":$_ep2Vid,"vid_index":2,"title":"第2集"}'
              ']}}}',
            );
          }
          if (path.contains('preload/v1')) {
            return _jsonResp({
              'code': 0,
              'data': {
                '1004': {
                  _ep2Vid: {
                    'video_model': jsonEncode({
                      'video_id': _ep2Vid,
                      'video_list': {
                        'v1': {
                          'codec_type': 'hevc',
                          'definition': '1080p',
                          'vwidth': 1080,
                          'vheight': 1920,
                          'spade_a': _spade,
                          'main_url': 'https://v6.qznovelvod.com/ep2.mp4',
                        },
                      },
                    }),
                  },
                },
              },
            });
          }
          return ResponseBody.fromString('', 404);
        });

        final dio = Dio()..httpClientAdapter = adapter;
        final sharedManager = ShortplayBundleManager(
          cacheDir: tempDir,
          manifestUri: Uri.parse('https://bundle.example.com/manifest.json'),
          remoteManifestUrlLoader: () async => null,
          builtinVersion: '2.0.0-builtin',
          builtinSource: builtinBundleSource,
          dio: dio,
        );
        final sharedResolver = HongguoJsPlaybackResolver(
          dio: dio,
          bundleManager: sharedManager,
        );
        final api = HongguoShortplayApi(
          dio: dio,
          jsResolver: sharedResolver,
          fallbackToWebOnJsError: false,
          signedMedia: HongguoSignedMedia(
            dio: dio,
            jsResolver: sharedResolver,
            fallbackToDartOnJsError: false,
          ),
        );
        addTearDown(api.dispose);

        final dir = await api.fetchEpisodeDirectory(
          _seriesId,
          cancelToken: CancelToken(),
        );
        expect(dir.episodes.length, 2);
        expect(dir.episodes.map((e) => e.videoId), [_ep1Vid, _ep2Vid]);
        expect(dir.series?.title, '共享运行时短剧');
        expect(dir.series?.tags, ['逆袭', '都市']);

        final media = await api.resolve(
          dir.episodes[1],
          cancelToken: CancelToken(),
        );
        expect(media.definition, '1080p');
        expect(media.url.host, 'v6.qznovelvod.com');

        final share = await api.fetchShareInfo(
          '复制口令打开短剧 $_seriesId 观看全集',
          cancelToken: CancelToken(),
        );
        expect(share.videoId, _seriesId);
        expect(share.title, '共享运行时短剧');

        // 30 分钟窗口内三次业务调用共享同一份已加载 Bundle，仅拉取过 1 次 manifest
        expect(manifestCalls, 1);
      },
    );

    test('严格拒绝 v1_ 混淆串、空列表、残缺 5 集预览与跨剧串台（JS 侧与 Web 侧双门禁）', () async {
      late String detailPayload;
      final adapter = _FakeAdapter((options) {
        final path = options.uri.path;
        if (path.contains('device_register')) {
          return _jsonResp({
            'code': 0,
            'device_id_str': '1234567890123456789',
            'install_id_str': '2234567890123456789',
          });
        }
        if (path.contains('video_detail/v1')) {
          return _rawJsonResp(detailPayload);
        }
        if (options.uri.host == 'hongguoduanju.com' &&
            path.contains('/player/')) {
          return ResponseBody.fromString(
            '<html>"series_name":"混淆剧","episode_cnt":71,'
            '"vid_list":["v1_5DC8VBWf1","v1_2VMvyadqP"]</html>',
            200,
          );
        }
        return ResponseBody.fromString('', 404);
      });

      final dio = Dio()..httpClientAdapter = adapter;
      final resolver = HongguoJsPlaybackResolver(
        dio: dio,
        bundleManager: createOfflineManager(),
      );
      addTearDown(resolver.dispose);

      // Case A: 含 v1_ 混淆串（即使前面混有真实数字 ID 也整包拒绝，绝不返回残缺列表）
      detailPayload = jsonEncode({
        'code': 0,
        'data': {
          'video_data': {
            'series_id': _seriesId,
            'episode_cnt': 2,
            'video_list': [
              {'vid': _ep1Vid, 'vid_index': 1},
              {'vid': 'v1_5DC8VBWf1abc', 'vid_index': 2},
            ],
          },
        },
      });
      await expectLater(
        resolver.fetchEpisodeList(_seriesId, cancelToken: CancelToken()),
        throwsA(
          isA<ShortplayApiException>().having(
            (e) => e.message,
            'message',
            contains('混淆'),
          ),
        ),
      );

      // Case B: 残缺预览（声明 71 集，仅返回 2 个合法数字 ID）
      detailPayload = jsonEncode({
        'code': 0,
        'data': {
          'video_data': {
            'series_id': _seriesId,
            'episode_cnt': 71,
            'video_list': [
              {'vid': _ep1Vid, 'vid_index': 1},
              {'vid': _ep2Vid, 'vid_index': 2},
            ],
          },
        },
      });
      await expectLater(
        resolver.fetchEpisodeList(_seriesId, cancelToken: CancelToken()),
        throwsA(
          isA<ShortplayApiException>().having(
            (e) => e.message,
            'message',
            contains('不完整'),
          ),
        ),
      );

      // Case C: 空列表
      detailPayload = jsonEncode({
        'code': 0,
        'data': {
          'video_data': {
            'series_id': _seriesId,
            'episode_cnt': 0,
            'video_list': const [],
          },
        },
      });
      await expectLater(
        resolver.fetchEpisodeList(_seriesId, cancelToken: CancelToken()),
        throwsA(isA<ShortplayApiException>()),
      );

      // Case D: WebApi 对官网 5 集预览与 v1_ 混淆同样严格拒绝
      final webDio = Dio()
        ..httpClientAdapter = _FakeAdapter((options) {
          if (options.uri.path.endsWith('preview')) {
            return ResponseBody.fromString('', 404);
          }
          return ResponseBody.fromString(
            '<html>"series_name":"残缺预览剧","episode_cnt":71,'
            '"accessible_episode_cnt":2,'
            '"vid_list":["$_ep1Vid","$_ep2Vid"]</html>',
            200,
          );
        });
      final webApi = HongguoWebApi(dio: webDio);
      await expectLater(
        webApi.fetchDirectory(_seriesId, cancelToken: CancelToken()),
        throwsA(
          isA<ShortplayApiException>().having(
            (e) => e.message,
            'message',
            contains('残缺预览'),
          ),
        ),
      );
    });
  });

  group('4. 坏包回退、3 次熔断、存量 1.0.0 远端包兼容与 Runtime 并发租约保护', () {
    late HttpServer server;
    late ed.KeyPair keyPair;
    late String pubKeyBase64;
    late Map<String, dynamic> manifestPayload;
    late Map<String, String> bundleFiles;

    setUp(() async {
      keyPair = ed.generateKey();
      pubKeyBase64 = base64.encode(keyPair.publicKey.bytes);
      manifestPayload = {};
      bundleFiles = {};
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        if (req.uri.path == '/manifest.json') {
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(jsonEncode(manifestPayload));
          await req.response.close();
          return;
        }
        final code = bundleFiles[req.uri.path];
        if (code != null) {
          req.response
            ..statusCode = HttpStatus.ok
            ..write(code);
          await req.response.close();
          return;
        }
        req.response.statusCode = HttpStatus.notFound;
        await req.response.close();
      });
    });

    tearDown(() async {
      await server.close(force: true);
    });

    Dio createMockApiDio({Duration registerDelay = Duration.zero}) {
      return Dio()
        ..httpClientAdapter = _FakeAdapter((options) async {
          final path = options.uri.path;
          if (path.contains('device_register')) {
            if (registerDelay > Duration.zero) {
              await Future<void>.delayed(registerDelay);
            }
            return _jsonResp({
              'code': 0,
              'device_id_str': '1234567890123456789',
              'install_id_str': '2234567890123456789',
            });
          }
          if (path.contains('video_detail/v1')) {
            return _jsonResp({
              'code': 0,
              'data': {
                'video_data': {
                  'series_id': _seriesId,
                  'series_title': '保底恢复短剧',
                  'episode_cnt': 2,
                  'video_list': [
                    {'vid': _ep1Vid, 'vid_index': 1, 'title': '第1集'},
                    {'vid': _ep2Vid, 'vid_index': 2, 'title': '第2集'},
                  ],
                },
              },
            });
          }
          if (path.contains('preload/v1')) {
            return _jsonResp({
              'code': 0,
              'data': {
                '1004': {
                  _ep1Vid: {
                    'video_model': jsonEncode({
                      'video_id': _ep1Vid,
                      'video_list': {
                        'v1': {
                          'codec_type': 'h264',
                          'definition': '1080p',
                          'vwidth': 1080,
                          'vheight': 1920,
                          'main_url': 'https://v3.fqnovelvod.com/ok.mp4',
                        },
                      },
                    }),
                  },
                },
              },
            });
          }
          return ResponseBody.fromString('', 404);
        });
    }

    test('远端坏双入口包异常时自动回退内置保底包，连续 3 次触发熔断', () async {
      // 模拟一个签名合法但分集解析抛错的坏 2.0.1 远端包
      const brokenV2Bundle = '''
        globalThis.__shortplayBundle = {
          version: "2.0.1-broken",
          contractVersion: 2,
          capabilities: ["resolve", "fetchEpisodeList"],
          resolver: {
            buildRegisterRequest: function() { throw new Error("remote_v2_broken"); },
            parseRegisterResponse: function() { throw new Error("remote_v2_broken"); },
            buildEpisodeListRoutes: function() { throw new Error("remote_v2_broken"); },
            parseEpisodeListResponse: function() { throw new Error("remote_v2_broken"); },
            buildPlaybackRoutes: function() { throw new Error("remote_v2_broken"); },
            parsePlaybackResponse: function() { throw new Error("remote_v2_broken"); },
            parseFallbackResponse: function() { throw new Error("remote_v2_broken"); }
          }
        };
      ''';
      bundleFiles['/2.0.1-broken.bundle.js'] = brokenV2Bundle;
      manifestPayload = _signedManifest(
        signingKey: keyPair.privateKey,
        version: '2.0.1-broken',
        bundleCode: brokenV2Bundle,
        bundleUrl: '/2.0.1-broken.bundle.js',
      );

      final manager = ShortplayBundleManager(
        cacheDir: tempDir,
        manifestUri: Uri.parse('http://127.0.0.1:${server.port}/manifest.json'),
        remoteManifestUrlLoader: () async => null,
        publicKeyBase64: pubKeyBase64,
        builtinVersion: '2.0.0-builtin',
        builtinSource: builtinBundleSource,
        circuitBreakerThreshold: 3,
      );
      final apiDio = createMockApiDio();
      final resolver = HongguoJsPlaybackResolver(
        dio: apiDio,
        bundleManager: manager,
      );
      addTearDown(resolver.dispose);

      // 连续 3 次请求：每次均通过内置双入口包无感恢复成功，第 3 次后远端坏包进入熔断状态
      for (var i = 1; i <= 3; i++) {
        final dir = await resolver.fetchEpisodeList(
          _seriesId,
          cancelToken: CancelToken(),
        );
        expect(dir.episodes.length, 2);
        expect(dir.series?.title, '保底恢复短剧');
        expect(manager.isVersionTripped('2.0.1-broken'), i >= 3);
      }

      final afterTrip = await manager.load();
      expect(afterTrip.source, BundleLoadSource.circuitBreakerBuiltin);
      expect(afterTrip.version, '2.0.0-builtin');
    });

    test('远端仍托管 1.0.0 单入口包时，fetchEpisodeList 平滑走内置双入口包且不误伤熔断计数', () async {
      // 模拟线上尚未升级、仍托管 1.0.0 单入口包（仅含播放 5 方法，无分集方法）
      final singleEntryV1 =
          '''
        $builtinBundleSource
        delete globalThis.__shortplayBundle.fetchEpisodeList;
        delete globalThis.__shortplayBundle.resolver.fetchEpisodeList;
        delete globalThis.__shortplayBundle.resolver.buildEpisodeListRoutes;
        delete globalThis.__shortplayBundle.resolver.parseEpisodeListResponse;
        globalThis.__shortplayBundle.version = "1.0.0";
        globalThis.__shortplayBundle.contractVersion = 1;
      ''';
      bundleFiles['/1.0.0.bundle.js'] = singleEntryV1;
      manifestPayload = _signedManifest(
        signingKey: keyPair.privateKey,
        version: '1.0.0',
        bundleCode: singleEntryV1,
        bundleUrl: '/1.0.0.bundle.js',
        contractVersion: 1,
        capabilities: const <String>['resolve'],
      );

      final manager = ShortplayBundleManager(
        cacheDir: tempDir,
        manifestUri: Uri.parse('http://127.0.0.1:${server.port}/manifest.json'),
        remoteManifestUrlLoader: () async => null,
        publicKeyBase64: pubKeyBase64,
        builtinVersion: '2.0.0-builtin',
        builtinSource: builtinBundleSource,
        circuitBreakerThreshold: 2,
      );
      final resolver = HongguoJsPlaybackResolver(
        dio: createMockApiDio(),
        bundleManager: manager,
      );
      addTearDown(resolver.dispose);

      for (var i = 0; i < 3; i++) {
        final dir = await resolver.fetchEpisodeList(
          _seriesId,
          cancelToken: CancelToken(),
        );
        expect(dir.episodes.length, 2);
      }
      // 1.0.0 单入口包不应被误判熔断，且 resolve 仍正常可用
      expect(manager.isVersionTripped('1.0.0'), isFalse);
      final media = await resolver.resolve(_ep1Vid, cancelToken: CancelToken());
      expect(media.definition, '1080p');
    });

    test('Bundle 静默刷新切换期间，在途请求受引用计数租约保护不抛 runtime_disposed', () async {
      final v200 = builtinBundleSource;
      final v201 = '$builtinBundleSource\n// v2.0.1 refresh';
      bundleFiles['/2.0.0.bundle.js'] = v200;
      bundleFiles['/2.0.1.bundle.js'] = v201;
      manifestPayload = _signedManifest(
        signingKey: keyPair.privateKey,
        version: '2.0.0',
        bundleCode: v200,
        bundleUrl: '/2.0.0.bundle.js',
      );

      final manager = ShortplayBundleManager(
        cacheDir: tempDir,
        manifestUri: Uri.parse('http://127.0.0.1:${server.port}/manifest.json'),
        remoteManifestUrlLoader: () async => null,
        publicKeyBase64: pubKeyBase64,
        builtinVersion: '2.0.0-builtin',
        builtinSource: builtinBundleSource,
      );
      final resolver = HongguoJsPlaybackResolver(
        dio: createMockApiDio(registerDelay: const Duration(milliseconds: 80)),
        bundleManager: manager,
        bundleRefreshInterval: const Duration(milliseconds: 10),
      );
      addTearDown(resolver.dispose);

      // 启动第 1 个慢请求（持有 2.0.0 runtime 租约等待网络返回）
      final inFlightEpisodeFuture = resolver.fetchEpisodeList(
        _seriesId,
        cancelToken: CancelToken(),
      );
      await Future<void>.delayed(const Duration(milliseconds: 25));

      // 此时远端切换到 2.0.1，第 2 个并发请求触发刷新并切换新 runtime
      manifestPayload = _signedManifest(
        signingKey: keyPair.privateKey,
        version: '2.0.1',
        bundleCode: v201,
        bundleUrl: '/2.0.1.bundle.js',
      );
      final concurrentResolveFuture = resolver.resolve(
        _ep1Vid,
        cancelToken: CancelToken(),
      );

      final results = await Future.wait<Object>([
        inFlightEpisodeFuture,
        concurrentResolveFuture,
      ]);
      final dir = results[0] as ShortplayEpisodeDirectory;
      final media = results[1] as ShortplayMediaSource;
      expect(dir.episodes.length, 2);
      expect(media.definition, '1080p');
    });

    test('ShortplayJsRuntime 按单次求值刷新超时预算，长驻复用跨过 evalTimeout 后仍正常可用', () async {
      // 1) 精确验证 deadline 按次刷新：使用亚毫秒级轻量 JS 求值，彻底消除重型加密计算在冷机/并发下的耗时抖动
      final runtime = ShortplayJsRuntime(
        evalTimeout: const Duration(milliseconds: 120),
      );
      addTearDown(runtime.dispose);

      // 连续两次等待跨过单次 evalTimeout（160ms > 120ms），验证绝不误触发构造期绝对墙钟死亡时间
      await Future<void>.delayed(const Duration(milliseconds: 160));
      expect(runtime.evalString('1 + 1'), '2');

      await Future<void>.delayed(const Duration(milliseconds: 160));
      expect(
        runtime.evalString('Buffer.from("7a68", "hex").toString("utf8")'),
        'zh',
      );

      // 同时真正的同步死循环仍被 120ms 预算可靠拦截
      expect(
        () => runtime.evalString('while (true) {}'),
        throwsA(isA<ShortplayJsException>()),
      );

      // 2) 配合充裕预算（2000ms）验证完整双入口 Bundle 的 5 路 v5 签名构建正常可用
      final bundledRuntime = ShortplayJsRuntime(
        evalTimeout: const Duration(milliseconds: 2000),
      )..loadBundle(builtinBundleSource);
      addTearDown(bundledRuntime.dispose);

      final routes = bundledRuntime.buildEpisodeListRoutes({
        'device_id': '1234567890123456789',
        'iid': '2234567890123456789',
        'cdid': 'test-cdid',
      }, _seriesId);
      expect(routes, hasLength(5));
    });
  });
}
