// M1 Golden 回归测试：基于 third_party/jsf（QuickJS 1.1.0）
// 1. 核对现有 Dart 侧 hongguo_media_codec_golden / hongguo_video_tab_golden 全量向量；
// 2. 核对上游 8.4.0 ArgusBean551 (4 vectors) / Ladon / Simon (原生 BigInt) / playback-v5 (32 f13 + 4 CarrierV5)；
// 3. 核对单文件打包产物 assets/shortplay_bundles/hongguo_playback_builtin.bundle.js 可在 QuickJS 中完整加载并产出有效请求。

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/services/shortplay/js/shortplay_js_runtime.dart';

import 'hongguo_media_codec_golden.dart';

// 合并自原 hongguo_video_tab_golden.dart（合成身份 device_id=123456、固定时间 1800000000），
// 仅用于验证 JS 侧 `app_source_codec.signedVideoTabLegacyRequest` 回归向量。
const _legacyVideoTabGoldenJson = r'''
{
  "url": "https://api5-normal-sinfonlineb.fqnovel.com/reading/bookapi/video_tab/multi_video_model/v1/?ac=wifi&channel=update_64&aid=8662&app_name=novelread&version_code=73932&version_name=7.3.9.32&device_platform=android&os=android&ssmix=a&device_type=25053RT47C&device_brand=Redmi&language=zh&os_api=36&os_version=16&manifest_version_code=73932&resolution=1280*2772&dpi=520&update_version_code=73932&host_abi=arm64-v8a&dragon_device_type=phone&pv_player=73932&compliance_status=0&need_personal_recommend=1&player_so_load=1&is_android_pad_screen=0&device_id=123456&iid=654321&cdid=synthetic&video_id=7700946421087751193&video_id_type=0&device_level=1&need_all_video_definition=1&need_mp4_align=0&use_os_player=0&video_platform=1024&source=0&from_video_id=&ts=1800000000&_rticket=1800000000002",
  "body": null,
  "headers": {
    "User-Agent": "com.phoenix.read/73932 (Linux; U; Android 16; zh_CN; 25053RT47C; Build/BP2A.250605.031.A3; Cronet/TTNetVersion:04657795 2026-01-23 QuicVersion:c67e9834 2025-09-08)",
    "Accept": "application/json; charset=utf-8,application/x-protobuf",
    "x-ss-req-ticket": "1800000000002",
    "sdk-version": "2",
    "x-xs-from-web": "0",
    "passport-sdk-version": "50561",
    "x-ss-dp": "8662",
    "x-khronos": "1800000000",
    "x-gorgon": "840400404001327708d46d3ff2d66235404121f548b97cf70471",
    "x-ladon": "a0nSAA==",
    "x-argus": "ANJJaw==",
    "x-helios": "AAAAQHc08bIWYv30mat2Oe+5pTXlYrNwGsGtI+hn8Ro1cDwL",
    "x-medusa": "A9JJa/c6FpHXBZVQ1viBG1cdKHMAAAAB8BUAAABIA1eLOIWbAiKAX5+l+yKOBR5/uDxWAnysDjICeubcojzNaVVaeRTDePErMprCs81/6Wnrh6IVkd+hFm+2UNUp5OXJ22yMbs6lApH3279adCvmZvAXOzsLJsUXjMX4Cd2hQ4qqC51/QbwRBU79N1uRYfH/Z46KyWn42TaGwq/cRYurutjyKbEEhbpqFe/ulgfnFrXUW7GmMpxPxEDNpMi9US4HLD5IYQ0ZieNuGWsF0QMHiBkgXN0cvb0sSUF6MguMNRGaFQLRn6Xpr+Idb3wqW6+tmshQHnbNlbZSJfaJtt04CzWgTZ6dR5UbnBGuDgl2WCCAr14FgxZ5lijDaYfejg8D0cJrT2pnNwflHRC3YdUr+BRVScOt09BzerpjMrhK1i3G8DTbOlakv3/DdWYP7LKBXYyVjz9sn+5ocm8KjYaGYP1Yo5p1+Q05tHugi9AMdWF+Q2t8a3qtFhDm9icvF0SHxfLrUP2aKAw2H3nykT55TWv/P28+LkUpHGrmYxPntOeIF4JG0dpQKcrVs6v0HZm4EQ20SGMWWHKILoLgyAzV+/8Wws/+UfnPMpnZkgsYRPYjBzba5vUkemf44y5gbZafIgdfVCNRstIkWquetUOoBPAmtDr3/dNAVCFphVJ3fSY/tVDNjYv4vvMbPcvCb4mZFmMgJI+TguqV1edbR5WA+X9Nxsl5sSgGFhIeh0/lnwsP97wBU5cALakYHZdAXXuIB6lKbWADcfnl2j4jCgo2L1QD9jJD9LICKgwN/zf0tNv6S3BNsuH/g2vPx5PZRlYIdkzcP4U2gpdWYo9yPmGjPbOHf9km8TiOyxLm9fytdV6ax9AATSXIvLwWrNGpfpQJlQLdJAwNAI3XlUKrDfTuIgalY6UU3CSJwZE51caiFG4Opf336Hr/3skqXXUEmJsYjGrLPQrPwv//v////76/AEA=",
    "x-tt-dt": "",
    "x-tt-store-region": "cn",
    "x-tt-store-region-src": "did",
    "x-tt-request-tag": "t=0;n=0"
  },
  "method": "GET"
}
''';

const _upstreamDir = 'tool/shortplay_bundle/upstream_js';
const _builtinBundlePath =
    'assets/shortplay_bundles/hongguo_playback_builtin.bundle.js';

ShortplayJsRuntime _createBundledRuntime({
  Uint8List Function(int length)? randomBytes,
}) {
  final runtime = ShortplayJsRuntime(randomBytesProvider: randomBytes);
  final bundleSource = File(_builtinBundlePath).readAsStringSync();
  runtime.loadBundle(bundleSource, filename: _builtinBundlePath);
  return runtime;
}

void main() {
  final golden = jsonDecode(hongguoMediaGoldenJson) as Map<String, dynamic>;
  final videoTabGolden =
      jsonDecode(_legacyVideoTabGoldenJson) as Map<String, dynamic>;

  group('M1.1 third_party/jsf QuickJS 核对 Dart 侧 Golden 向量', () {
    test(
      'pythonUrlEncode / xGorgon / branchOf / helios / hashF13(16) / AesV3 / xmxor / buildMedusa / derive / decrypt',
      () {
        final runtime = _createBundledRuntime();
        addTearDown(runtime.dispose);

        // 1. pythonUrlEncode
        final pyEnc = runtime.evalString('''
          (function() {
            const codec = require('./app_source_codec');
            return codec.pythonUrlEncode({ a: "x y!*'()~", b: '中文', c: '100%' });
          })();
        ''');
        expect(pyEnc, golden['pythonEncode']);

        // 2. xGorgon & branchOf
        final query = golden['query'] as String;
        final body = golden['body'] as String;
        final khronos = golden['khronos'] as int;
        final gorgonAndBranch =
            jsonDecode(
                  runtime.evalString('''
            (function() {
              const codec = require('./app_source_codec');
              return JSON.stringify({
                xGorgon: codec.xGorgon(${jsonEncode(query)}, Buffer.from(${jsonEncode(body)}), $khronos, 0xabcd),
                branch: codec.branchOf('https://x/?' + ${jsonEncode(query)}, Buffer.from(${jsonEncode(body)}), $khronos)
              });
            })();
          '''),
                )
                as Map<String, dynamic>;
        expect(gorgonAndBranch['xGorgon'], golden['xGorgon']);
        expect(gorgonAndBranch['branch'], golden['branch']);

        // 3. helios
        final heliosGolden = golden['helios'] as Map<String, dynamic>;
        final heliosDoubles = heliosGolden['draws']['doubles'] as List;
        final heliosOut = runtime.evalString('''
          (function() {
            const codec = require('./app_source_codec');
            const origRandom = Math.random;
            const draws = ${jsonEncode(heliosDoubles)};
            let idx = 0;
            Math.random = () => draws[idx++];
            try {
              return codec.helios($khronos);
            } finally {
              Math.random = origRandom;
            }
          })();
        ''');
        expect(heliosOut, heliosGolden['value']);

        // 4. hashF13 (main + 16 hashCases across branch 0/1/2)
        final hashF13Golden = golden['hashF13'] as Map<String, dynamic>;
        final hashCases = golden['hashCases'] as List;
        final hashResults =
            jsonDecode(
                  runtime.evalString('''
            (function() {
              const codec = require('./app_source_codec');
              const qSm3 = Buffer.from(${jsonEncode(hashF13Golden['querySm3'])}, 'hex');
              const bMd5 = Buffer.from(${jsonEncode(hashF13Golden['bodyMd5'])}, 'hex');
              const tsB = Buffer.from(${jsonEncode(hashF13Golden['ts'])}, 'hex');
              const mainVal = codec.hashF13(qSm3, bMd5, tsB, $khronos).toString('hex');
              const cases = ${jsonEncode(hashCases)}.map(item => {
                const b = Buffer.alloc(4);
                b.writeUInt32LE(item.khronos, 0);
                return codec.hashF13(qSm3, bMd5, b, item.khronos).toString('hex');
              });
              return JSON.stringify({ mainVal, cases });
            })();
          '''),
                )
                as Map<String, dynamic>;
        expect(hashResults['mainVal'], hashF13Golden['value']);
        final actualCases = hashResults['cases'] as List;
        for (var i = 0; i < hashCases.length; i++) {
          expect(actualCases[i], hashCases[i]['value'], reason: 'hashCase #$i');
        }

        // 5. AesV3
        final aesGolden = golden['aes'] as Map<String, dynamic>;
        final aesOut = runtime.evalString('''
          (function() {
            const codec = require('./app_source_codec');
            return new codec.AesV3(Buffer.from(${jsonEncode(aesGolden['key'])}, 'hex'), $khronos)
              .encrypt(Buffer.from(${jsonEncode(aesGolden['data'])}, 'hex'), Buffer.from(${jsonEncode(aesGolden['iv'])}, 'hex'))
              .toString('hex');
          })();
        ''');
        expect(aesOut, aesGolden['value']);

        // 6. xmxor
        final xmxorGolden = golden['xmxor'] as Map<String, dynamic>;
        final xmxorOut = runtime.evalString('''
          (function() {
            const codec = require('./app_source_codec');
            return codec.xmxor(
              Buffer.from(${jsonEncode(xmxorGolden['data'])}, 'hex'),
              Buffer.from(${jsonEncode(xmxorGolden['key'])}, 'hex')
            ).toString('hex');
          })();
        ''');
        expect(xmxorOut, xmxorGolden['value']);

        // 7. buildMedusa
        final medusaGolden = golden['medusa'] as Map<String, dynamic>;
        final medusaOut = runtime.evalString('''
          (function() {
            const codec = require('./app_source_codec');
            codec.setProcessContext(${jsonEncode(golden['processNonce'])}, ${golden['processStarted']});
            const origRandom = Math.random;
            const origNow = Date.now;
            const draws = ${jsonEncode(medusaGolden['draws']['doubles'])};
            let idx = 0;
            Math.random = () => draws[idx++];
            Date.now = () => ${golden['fixedNow']};
            try {
              return codec.buildMedusa(
                ${jsonEncode(golden['signed']['url'])},
                Buffer.from(${jsonEncode(body)}),
                $khronos,
                { device_id: ${jsonEncode(medusaGolden['deviceId'])}, version_name: '7.1.3.32' }
              );
            } finally {
              Math.random = origRandom;
              Date.now = origNow;
            }
          })();
        ''');
        expect(medusaOut, medusaGolden['value']);

        // 8. deriveContentKey & decryptSpadeUrl
        final deriveGolden = golden['derive'] as Map<String, dynamic>;
        final decryptGolden = golden['decrypt'] as Map<String, dynamic>;
        final spadeOut =
            jsonDecode(
                  runtime.evalString('''
            (function() {
              const codec = require('./app_source_codec');
              return JSON.stringify({
                key: codec.deriveContentKey(${jsonEncode(deriveGolden['spade'])}).toString('hex'),
                plaintext: codec.decryptSpadeUrl(${jsonEncode(decryptGolden['cipher'])}, Buffer.from(${jsonEncode(decryptGolden['seed'])}, 'hex'))
              });
            })();
          '''),
                )
                as Map<String, dynamic>;
        expect(spadeOut['key'], deriveGolden['key']);
        expect(spadeOut['plaintext'], decryptGolden['plaintext']);
      },
    );

    test('完整 signedVideoRequest 与 video_tab 请求 URL 及全部请求头逐字节一致', () {
      final signedDraws = golden['signedDraws'] as Map<String, dynamic>;
      final replayBytes = (signedDraws['bytes'] as List).cast<int>();
      var byteOffset = 0;
      final runtime = _createBundledRuntime(
        randomBytes: (n) {
          final slice = Uint8List.fromList(
            replayBytes.sublist(byteOffset, byteOffset + n),
          );
          byteOffset += n;
          return slice;
        },
      );
      addTearDown(runtime.dispose);

      final signedOut =
          jsonDecode(
                runtime.evalString('''
          (function() {
            const codec = require('./app_source_codec');
            codec.setProcessContext(${jsonEncode(golden['processNonce'])}, ${golden['processStarted']});
            const origRandom = Math.random;
            const origNow = Date.now;
            const draws = ${jsonEncode(signedDraws['doubles'])};
            let idx = 0;
            Math.random = () => draws[idx++];
            Date.now = () => ${golden['fixedNow']};
            try {
              const res = codec.signedVideoRequest(${jsonEncode(golden['body'])});
              return JSON.stringify({ url: res.url, headers: res.headers });
            } finally {
              Math.random = origRandom;
              Date.now = origNow;
            }
          })();
        '''),
              )
              as Map<String, dynamic>;
      expect(signedOut['url'], golden['signed']['url']);
      expect(signedOut['headers'], golden['signed']['headers']);
      expect(byteOffset, replayBytes.length);

      final videoTabOut =
          jsonDecode(
                runtime.evalString('''
          (function() {
            const codec = require('./app_source_codec');
            codec.setProcessContext('AQEBAQEBAQEBAQEBAQEBAQEB', 1800000000000);
            const origRandom = Math.random;
            const origNow = Date.now;
            Math.random = () => 0.25;
            Date.now = () => 1800000000000;
            try {
              const res = codec.signedVideoTabLegacyRequest(
                { device_id: '123456', iid: '654321', cdid: 'synthetic' },
                '7700946421087751193'
              );
              return JSON.stringify({ url: res.url, headers: res.headers, method: res.method });
            } finally {
              Math.random = origRandom;
              Date.now = origNow;
            }
          })();
        '''),
              )
              as Map<String, dynamic>;
      expect(videoTabOut['url'], videoTabGolden['url']);
      expect(videoTabOut['method'], videoTabGolden['method']);
      expect(videoTabOut['headers'], videoTabGolden['headers']);
    });
  });

  group('M1.2 上游 8.4.0 现行 JS（ArgusBean551 / Ladon / Simon / V5 32+4）逐字节一致', () {
    test(
      'playback-signature: ArgusBean551 (4 vectors) + Ladon + Simon 原生 BigInt',
      () {
        final runtime = _createBundledRuntime();
        addTearDown(runtime.dispose);

        final result =
            jsonDecode(
                  runtime.evalString(r'''
          (function() {
            const sig = require('./playback-signature');
            const GOLDEN = [
              {
                query: "aid=1967&device_id=dev_aaaaaaaa&iid=111",
                ts: 1700000000, randField: 659662259,
                want: "8oHyrVYEy1xDCDlx64ko40qC6JC9VYY/ZkjJzEl50iSFDw8Yfph1hupLxfKrA9GswSEz0Yi4goA7OQ4u+H8ECdOaQDL4GduQ3LULSq9Q4iSEGbS3L6G24GXChtnmPr6n46M2PLlKpXvF7uE0lhH4yD+X69FpdM41gQwx5Y5U3NdwXFaxlqYFszyp7dlUE6BEBWqwDsiAH8Jk9TGKr/jfHt4fVmMc9zRyNRdGeV0x6aP//x7aV+8Po8a/9KK3UNG5KEpmIgzRT6NUttkBP9gRNUh3"
              },
              {
                query: "aid=1967&device_id=dev_bbbbbbbbbbbbbbbb&iid=222",
                ts: 1700000001, randField: 1315257197,
                want: "8oGWgilKQHD4eCdd0VB0vBSbTAkv/3xWE2YWJkxic35CgXkxrUlMTz05HJAak5b5Xx9yxohnoAAcEX//MI9t7XBBtnPwOTaJzkJgBLaYOOotfI7YuqhsEbE5BB363bhKz/Qw/+MI5gH6pgdAXfsRj68u7Qwu3gqCY1NYstqNZFFVrph7dWtXDBYM1aoVEyfkYD2haoaOr9D/gl1zdzAAzbW7we6lr9/zFApbuNsbr2dagdUrQc51QNN0HBOtIkpVBVunDwXM8qR271Ei+Pa4EgKy"
              },
              {
                query: "aid=1967&device_id=X&iid=333",
                ts: 1234567890, randField: 554000487,
                want: "8oEOCRTb0LQf+M+MsliYu4M9kBzAlzXvFgL/Ub198hyoBGxYfNXLAENmH+K/10JQ+Rbhm2zRxNtNv5wVd885xcb6C6F10zp/9jVeGHGz8plz8W3UXHHNrFKjJptjQElGDbyaVLSKt56+HfwO7ENYMfjVv/5PNi1upVciiHqyOPDDAtwi/fZkwBoU1kC7RolMOuedn4lCg/s0CjnNvxFT0QpF/K0yoW3Zpu30tkadIET7WbZ3+7KT3c1yAA6RKWI4mmw="
              },
              {
                query: "aid=1967&device_id=test_device_id&iid=456&version_name=6.5.1.32",
                ts: 1700000000, randField: 420072733,
                want: "8oHu8LnZm0OtJJIaSr1427D+yeH70h5aZTVjoSW7MfFi/hk1LhjTqsEEWYpwcHfK4/2SXuJxTtopRcPeHzVpeFpUD4B4yxEG7REejpCZ1OqeAaLsw/lMebwUjUHrUjnAZCKq0QyimnwdiTiYIsH3GfiK/xlPcFcARqwX7RkI1qnnWUgiJVDEacSm8yhBat6MvDVOa7+U2MgcLu7Q26pFzX8VX5F+ryP76ETs1nRGLmlhHkwyiKb6CETstvGQnJgocgZBNNvlHD2/P+4LWjFMvhNK"
              }
            ];
            const argusMatches = GOLDEN.map(row => {
              const out = sig.signPlayer({
                query: row.query, body: null, ts: row.ts,
                randField: row.randField, ladonRandom: Buffer.from('01020304', 'hex')
              });
              return out['x-argus'] === row.want;
            });
            const ladonOut = sig.Ladon.encrypt(1700000000, 1611921764, 1967, Buffer.from('01020304', 'hex'));
            const simonK = [1111111111111111111n, 2222222222222222222n, 3333333333333333333n, 4444444444444444444n];
            const simonOut = sig.Simon.encrypt(1234567890123456789n, 9876543210987654321n, simonK).map(String);
            return JSON.stringify({
              hasNativeBigInt: typeof BigInt === 'function',
              argusMatches,
              ladonMatch: ladonOut === 'AQIDBKM7Y7bWnOIUXmTybD6/MpGbuge4sBwUJsyHVivhtMsH',
              simonMatch: simonOut[0] === '6071150433487837324' && simonOut[1] === '2027321285990159935'
            });
          })();
        '''),
                )
                as Map<String, dynamic>;

        expect(result['hasNativeBigInt'], isTrue);
        expect(result['argusMatches'], [true, true, true, true]);
        expect(result['ladonMatch'], isTrue);
        expect(result['simonMatch'], isTrue);
      },
    );

    test('playback-v5: 32 组 f13 + 4 组 CarrierV5 + 36 字段 Medusa v5 签名', () {
      final runtime = _createBundledRuntime(
        randomBytes: (n) => Uint8List.fromList(List.filled(n, 0x80)),
      );
      addTearDown(runtime.dispose);

      final v5Source = File('$_upstreamDir/playback-v5.js').readAsStringSync();
      runtime.registerModuleSource(
        'playback-v5-test.js',
        '$v5Source\nmodule.exports.__test = { hashF13, CarrierV5 };',
      );
      final f13Fixtures = File(
        '$_upstreamDir/fixtures/signing-v5-f13.json',
      ).readAsStringSync();
      final carrierFixtures = File(
        '$_upstreamDir/fixtures/signing-v5-carrier.json',
      ).readAsStringSync();

      final result =
          jsonDecode(
                runtime.evalString('''
          (function() {
            const v5 = require('./playback-v5-test');
            const v5Exp = require('./playback-v5-expanded');
            const zlib = require('node:zlib');
            const f13Rows = $f13Fixtures;
            let f13Passed = 0;
            for (const row of f13Rows) {
              const actual = v5.__test.hashF13(Buffer.from(row.query, 'hex'), Buffer.from(row.body, 'hex'), row.ts);
              if (actual.subarray(0, 16).toString('hex') === row.digest && actual.length === 20 && (actual[16] & 0x24) === 0x24) {
                f13Passed++;
              }
            }
            const carrierRows = $carrierFixtures;
            let carrierPassed = 0;
            for (const row of carrierRows) {
              const actual = new v5.__test.CarrierV5(Buffer.from(row.key, 'hex'), row.ts)
                .encrypt(Buffer.from(row.source, 'hex'), Buffer.from(row.iv, 'hex'));
              if (actual.toString('hex') === row.encrypted) carrierPassed++;
            }
            const body = zlib.gzipSync(Buffer.from('{"mixed_video_id_map":{"1004":["123"]},"dr_scene":"player"}'));
            const signed = v5Exp.signPlaybackV5Expanded({
              base: 'https://example.test/model',
              values: {
                aid: '8662', app_name: 'novelread',
                device_id: '1234567890123456789', iid: '2234567890123456789', cdid: 'synthetic-device',
                version_name: '7.4.3.32', channel: 'vivo_8662_64', os_version: '12', device_type: 'PGT-AN10'
              },
              body,
              now: 1800000000000
            });
            return JSON.stringify({
              f13Passed,
              f13Total: f13Rows.length,
              carrierPassed,
              carrierTotal: carrierRows.length,
              hasMedusa: typeof signed.headers['x-medusa'] === 'string' && signed.headers['x-medusa'].length > 100,
              hasHelios: typeof signed.headers['x-helios'] === 'string' && signed.headers['x-helios'].length > 20,
              khronos: signed.headers['x-khronos']
            });
          })();
        '''),
              )
              as Map<String, dynamic>;

      expect(result['f13Passed'], 32);
      expect(result['carrierPassed'], 4);
      expect(result['hasMedusa'], isTrue);
      expect(result['hasHelios'], isTrue);
      expect(result['khronos'], '1800000000');
    });

    test('单文件 bundle 顶层 resolver API 与超时保护正常', () {
      final runtime = _createBundledRuntime();
      addTearDown(runtime.dispose);

      final reg = runtime.buildRegisterRequest();
      expect(reg['method'], 'POST');
      expect((reg['cdid'] as String).isNotEmpty, isTrue);
      expect((reg['bodyHex'] as String).isNotEmpty, isTrue);

      final routes = runtime.buildPlaybackRoutes({
        'device_id': '1234567890123456789',
        'iid': '2234567890123456789',
        'cdid': 'synthetic-cdid',
      }, '7679385057957514264');
      expect(routes.length, 7);
      expect(routes.first['id'], 'preload_current');
      expect(routes.last['id'], 'legacy_player551');

      // 验证超时中断保护
      final shortRuntime = ShortplayJsRuntime(
        evalTimeout: const Duration(milliseconds: 100),
      );
      addTearDown(shortRuntime.dispose);
      expect(
        () => shortRuntime.evalString('while (true) {}'),
        throwsA(isA<ShortplayJsException>()),
      );
    });
  });
}
