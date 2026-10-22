import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_media_codec.dart';
import 'package:flutter_test/flutter_test.dart';

import 'hongguo_media_codec_golden.dart';

/// 回放 Node 侧记录的 `Math.random()` 序列。
class _ReplayRandom implements Random {
  _ReplayRandom(this.values);

  final List<double> values;
  int _index = 0;

  @override
  double nextDouble() => values[_index++];

  @override
  int nextInt(int max) => (nextDouble() * max).floor();

  @override
  bool nextBool() => nextDouble() >= 0.5;
}

List<int> _hex(String value) => [
  for (var index = 0; index < value.length; index += 2)
    int.parse(value.substring(index, index + 2), radix: 16),
];

void main() {
  final golden = jsonDecode(hongguoMediaGoldenJson) as Map<String, dynamic>;
  final body = golden['body'] as String;
  final query = golden['query'] as String;
  final khronos = golden['khronos'] as int;

  test('Python 风格 query 编码与 JS 参考一致', () {
    expect(
      HongguoMediaCodec.pythonUrlEncode({
        'a': "x y!*'()~",
        'b': '中文',
        'c': '100%',
      }),
      golden['pythonEncode'],
    );
  });

  test('X-Gorgon 固定向量逐字节一致', () {
    expect(
      HongguoMediaCodec.xGorgon(query, utf8.encode(body), khronos, 0xabcd),
      golden['xGorgon'],
    );
  });

  test('branchOf 与参考实现一致', () {
    expect(
      HongguoMediaCodec.branchOf(query, utf8.encode(body), khronos),
      golden['branch'],
    );
  });

  test('X-Helios 固定随机数逐字节一致', () {
    final helios = golden['helios'] as Map<String, dynamic>;
    final random = _ReplayRandom([
      for (final value in helios['draws']['doubles']) (value as num).toDouble(),
    ]);
    expect(
      HongguoMediaCodec.helios(
        khronos,
        (random.nextDouble() * 0x100000000).floor(),
      ),
      helios['value'],
    );
  });

  test('hashF13 覆盖 branch 0/1/2 的固定向量', () {
    final hash = golden['hashF13'] as Map<String, dynamic>;
    final querySm3 = Uint8List.fromList(_hex(hash['querySm3'] as String));
    final bodyMd5 = Uint8List.fromList(_hex(hash['bodyMd5'] as String));
    final tsBytes = Uint8List.fromList(_hex(hash['ts'] as String));
    expect(
      HongguoMediaCodec.hashF13(querySm3, bodyMd5, tsBytes, khronos),
      _hex(hash['value'] as String),
    );
    for (final item in (golden['hashCases'] as List).cast<Map>()) {
      final caseTs = item['khronos'] as int;
      final caseBytes = ByteData(4)..setUint32(0, caseTs, Endian.little);
      expect(
        HongguoMediaCodec.hashF13(
          querySm3,
          bodyMd5,
          caseBytes.buffer.asUint8List(),
          caseTs,
        ),
        _hex(item['value'] as String),
        reason: 'khronos=$caseTs branch=${item['branch']}',
      );
    }
  });

  test('自定义 AES 变体固定向量一致', () {
    final aes = golden['aes'] as Map<String, dynamic>;
    final random = _ReplayRandom(const []);
    expect(random.values, isEmpty);
    final encrypted = HongguoMediaAesV3(
      _hex(aes['key'] as String),
      khronos,
    ).encrypt(_hex(aes['data'] as String), _hex(aes['iv'] as String));
    expect(encrypted, _hex(aes['value'] as String));
  });

  test('xmxor 固定向量一致', () {
    final xmxor = golden['xmxor'] as Map<String, dynamic>;
    expect(
      HongguoMediaCodec.xmxor(
        _hex(xmxor['data'] as String),
        _hex(xmxor['key'] as String),
      ),
      _hex(xmxor['value'] as String),
    );
  });

  test('X-Medusa 固定随机序列逐字节一致', () {
    final medusa = golden['medusa'] as Map<String, dynamic>;
    final draws = (medusa['draws']['doubles'] as List)
        .map((value) => (value as num).toDouble())
        .toList();
    final random = _ReplayRandom(draws);
    final value = HongguoMediaCodec.buildMedusa(
      url: golden['signed']['url'] as String,
      body: utf8.encode(body),
      khronos: khronos,
      deviceId: medusa['deviceId'] as String,
      versionName: HongguoMediaCodec.versionName,
      nowMs: golden['fixedNow'] as int,
      processNonce: golden['processNonce'] as String,
      processStarted: golden['processStarted'] as int,
      nextDouble: random.nextDouble,
    );
    expect(random._index, draws.length);
    expect(value, medusa['value']);
  });

  test('spade_a 密钥派生固定向量一致', () {
    final derive = golden['derive'] as Map<String, dynamic>;
    expect(
      HongguoMediaCodec.deriveContentKey(derive['spade'] as String),
      derive['key'],
    );
  });

  test('spade URL 解密固定向量一致', () {
    final decrypt = golden['decrypt'] as Map<String, dynamic>;
    expect(
      HongguoMediaCodec.decryptSpadeUrl(
        decrypt['cipher'] as String,
        _hex(decrypt['seed'] as String),
      ),
      decrypt['plaintext'],
    );
  });
}
