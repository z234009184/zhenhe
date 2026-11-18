import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_playback_v5.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_sign.dart';

import 'hongguo_playback_v5_golden.dart';

Uint8List _hex(String value) => Uint8List.fromList([
  for (var i = 0; i < value.length; i += 2)
    int.parse(value.substring(i, i + 2), radix: 16),
]);

Uint8List _gzip(String text) =>
    Uint8List.fromList(gzip.encode(utf8.encode(text)));

const _values = {
  'aid': '8662',
  'app_name': 'novelread',
  'version_code': '74332',
  'version_name': '7.4.3.32',
  'channel': 'vivo_8662_64',
  'device_platform': 'android',
  'device_type': 'PGT-AN10',
  'os_version': '12',
  'update_version_code': '74332',
  'iid': '1234567890123456',
  'cdid': '6f1f0f1e-2c4a-4d8e-9a6b-1234567890ab',
  'device_id': '6543210987654321',
};

void main() {
  test('f13 上游离线向量在 32 个时间戳分类上逐项一致', () {
    final rows = jsonDecode(hongguoPlaybackV5F13Json) as List;
    expect(rows, hasLength(32));
    for (var index = 0; index < rows.length; index++) {
      final row = rows[index] as Map<String, dynamic>;
      final actual = HongguoPlaybackV5.hashF13ForTest(
        _hex(row['query'] as String),
        _hex(row['body'] as String),
        row['ts'] as int,
      );
      expect(actual, hasLength(20), reason: 'f13 长度 #$index');
      expect(
        actual.sublist(0, 16),
        _hex(row['digest'] as String),
        reason: 'f13 时间戳分类 #$index',
      );
    }
  });

  test('载体密码在四种时间戳置换下与上游向量逐字节一致', () {
    final rows = jsonDecode(hongguoPlaybackV5CarrierJson) as List;
    expect(rows, hasLength(4));
    for (var index = 0; index < rows.length; index++) {
      final row = rows[index] as Map<String, dynamic>;
      final source = _hex(row['source'] as String);
      final source0 = Uint8List.fromList(source);
      final actual = HongguoPlaybackV5.carrierEncryptForTest(
        _hex(row['key'] as String),
        row['ts'] as int,
        source,
        _hex(row['iv'] as String),
      );
      expect(actual, _hex(row['encrypted'] as String), reason: '载体 #$index');
      expect(source, source0, reason: '输入不得被修改 #$index');
    }
  });

  test('共享 SM3 与标准向量一致', () {
    expect(
      HongguoSign.sm3(utf8.encode('abc')),
      _hex('66c7f0f462eeedd9d1f2d46bdc10e4e24167c4875cf2f7a2297da02b8f4ba8e0'),
    );
  });

  test('签名 URL 保持查询字段顺序并选中 branch 12，头部自洽', () {
    final body = _gzip('{"biz_param":{"video_platform":1024}}');
    final signed = HongguoPlaybackV5.sign(
      base:
          'https://api5-normal-sinfonlineb.fqnovel.com/novel/player/multi_video_model/player/v1',
      values: _values,
      body: body,
      nowMs: 1800000000123,
    );
    final uri = Uri.parse(signed.url);
    expect(uri.path, '/novel/player/multi_video_model/player/v1');
    final keys = uri.queryParametersAll.keys.toList();
    expect(keys, [..._values.keys, '_rticket']);
    final ticket = uri.queryParameters['_rticket']!;
    expect(int.parse(ticket) >= 1800000000123, isTrue);
    expect(int.parse(ticket) < 1800000000123 + 1024, isTrue);
    expect(signed.headers['x-ss-req-ticket'], ticket);
    expect(signed.headers['x-khronos'], '1800000000');
    expect(signed.headers['x-ss-stub'], _md5Upper(body));
    expect(signed.headers.keys.toSet(), {
      'x-khronos',
      'x-helios',
      'x-medusa',
      'x-ss-stub',
      'x-ss-req-ticket',
    });
    expect(base64.decode(signed.headers['x-medusa']!), isNotEmpty);
    expect(base64.decode(signed.headers['x-helios']!), isNotEmpty);
  });

  test('签名字段不合法或地址不安全时拒绝', () {
    final body = _gzip('{}');
    expect(
      () => HongguoPlaybackV5.sign(
        base: 'http://api5-normal-sinfonlineb.fqnovel.com/x',
        values: _values,
        body: body,
        nowMs: 1800000000000,
      ),
      throwsArgumentError,
    );
    expect(
      () => HongguoPlaybackV5.sign(
        base: 'https://api5-normal-sinfonlineb.fqnovel.com/x',
        values: {..._values, 'device_id': '0'},
        body: body,
        nowMs: 1800000000000,
      ),
      throwsArgumentError,
    );
    expect(
      () => HongguoPlaybackV5.sign(
        base: 'https://api5-normal-sinfonlineb.fqnovel.com/x',
        values: _values,
        body: Uint8List.fromList(utf8.encode('plain text body......')),
        nowMs: 1800000000000,
      ),
      throwsArgumentError,
    );
  });
}

String _md5Upper(Uint8List bytes) => crypto.md5
    .convert(bytes)
    .bytes
    .map((b) => b.toRadixString(16).padLeft(2, '0'))
    .join()
    .toUpperCase();
