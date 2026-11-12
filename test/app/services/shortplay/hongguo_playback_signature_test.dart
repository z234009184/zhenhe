import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_playback_signature.dart';

import 'hongguo_playback_signature_golden.dart';

void main() {
  final fixture = jsonDecode(hongguoPlaybackSignatureGolden) as Map;
  for (final row in fixture['rows'] as List) {
    test('551 独立密文向量 ${row['randField']}，uint32 溢出兼容', () {
      Map<String, String> sign(int randomField, {List<int>? body}) =>
          HongguoPlaybackSignature.sign(
            query: row['query'],
            seconds: row['ts'],
            randomField: randomField,
            ladonRandom: [1, 2, 3, 4],
            body: body,
          );
      expect(sign(row['randField'])['x-argus'], row['want']);
      expect(sign(row['randField'] + 4294967296)['x-argus'], row['want']);
      expect(sign(row['randField'], body: []), sign(row['randField']));
    });
  }

  test('Ladon 独立向量，空正文不发送摘要', () {
    final signed = HongguoPlaybackSignature.sign(
      query: 'aid=1967&device_id=test_device_id&iid=456&version_name=6.5.1.32',
      seconds: 1700000000,
      randomField: 420072733,
      ladonRandom: [1, 2, 3, 4],
    );
    expect(
      signed['x-ladon'],
      'AQIDBKM7Y7bWnOIUXmTybD6/MpGbuge4sBwUJsyHVivhtMsH',
    );
    expect(signed['x-ss-req-ticket'], '1700000000000');
    expect(signed, isNot(contains('x-ss-stub')));
  });

  test('签名绑定压缩后的原始字节、最终查询编码和时间', () {
    final row = fixture['post'] as Map;
    final body = base64.decode(row['body']);
    Map<String, String> sign({List<int>? data, String? query, int? seconds}) =>
        HongguoPlaybackSignature.sign(
          query: query ?? row['query'],
          body: data ?? body,
          seconds: seconds ?? row['ts'],
          randomField: row['randField'],
          ladonRandom: [1, 2, 3, 4],
        );
    expect(sign(), row['want']);
    expect(
      sign(data: gzip.decode(body))['x-argus'],
      isNot(row['want']['x-argus']),
    );
    expect(
      sign(query: '${row['query']}&extra=*')['x-argus'],
      isNot(sign(query: '${row['query']}&extra=%2A')['x-argus']),
    );
    final later = sign(seconds: row['ts'] + 1);
    expect(later['x-argus'], isNot(row['want']['x-argus']));
    expect(later['x-ladon'], isNot(row['want']['x-ladon']));
  });
}
