// SPDX-License-Identifier: GPL-3.0-only
//
// 移植自 jackotom/hongguo-drama `src/native/playback-v5.js`（GPL-3.0-only），
// 上游来源为 N3urda/hongguoTV 的 Signer.kt、AesV3.kt、V5Constants.kt。
// 只包含公开协议常量与纯计算，不含账号、会话、设备凭据或远端签名服务。
// 使用参考项目的离线向量（signing-v5-f13 / signing-v5-carrier）校验。

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;

import 'hongguo_sign.dart';

/// 播放接口 v5 签名：仅对最终查询串、gzip 正文与同一时间戳签名。
abstract final class HongguoPlaybackV5 {
  static const _sboxHex =
      '53290fe9e51f316f90f74a7e034d367784ab49237cd0135cdc632c322fd3be0e2624a417ecd9151a7ff64f60730a87f9445ec6ada2f865d22b696c4188f24c0d'
      'f37b75510b939f6bc2fe6883e68bc8c722181ba0bdb08c9871b50c9a16b46eea8eed20ba4b8a14e0fcf1468dbbef05a93e5a9d7dcf06898635c1fd99f5de287a'
      '80c594daaab19b6279fbd75070cb52eb2555c456e39e7839853874e2f0013ac0b64742d8ca10e4b79c955de8b843ce4ed464a6a72ed508091c92e7b3eedd1e1d'
      'd12afac321618fa3d65f9167c982f43d66a53c6a1997585b346dbf9672ff37cdbc073b2dae11453304df00815476b2a13fccdb30b957a8acafe1274002485912'
      '38922563e36406d37a24100b7902a028044e218453c2a399199c9d13dc40c55ba67e502273850ebdc1a2e2188b8f2d9e3cb909b8c46a2a9f4a6dd93007eafa65'
      'b7b3a881aa908cc74f0ad76bbbb58617c37012ca05a469fd44e62eecf1e4272ce860c0ae5eadf99b20d8f0234174006f3f110d7657d01645d4eff8f71471cbfe'
      '1cb2f52648727bf3c9de55153e031b4d61757db63dbf7782eeafe9018a8891362fb14759ac32bab03b349aeb5a377c5156be4c8dfbe13a684bda39cf836697c8'
      '94545fe0f2491acea9fc6252f4ff1e0fe72bd2df6e67a7f635e5bcc6d1a5dd951d89960887a18eb40c785cdb1f80ed42299333ab98cdd67f316cd54346585dcc'
      'd759fb722789b08807cc0fda293f7e5e1819bb0353517020b31d3d00374952bea2c421e862040a9ec892a05b266b7a0d0cc316f483b81af39715657ffe32ad8d'
      'e0c13077646035236ee5363e5f900e9a7cf850a81cd9960b6df73317226f99eaa6fff15cec34acb98246639b918ab2851466a7cdfc4ad1b52c2ae95a58d3734e'
      '47ddd5b7560193f644ef9c408b7dee39b4d6aabf4de761e3252d4c7ba3843187745d55e6a5db05d42b45caed43c0c5d0b64bfa9d94a4a9d8f2f0e1a108dcfd28'
      '8fd2bc1fc7bd675412138169cb09249875ba3b68cfb11180afae104fc9789571c6dfce02413886796ae21e3c488cc21b9f423a066c2eabf98e2fdeeb5776e4f5'
      'd09a515ba58cbbab3e37b09fd4f6d9244df80512e84cd7956be301cf64f1429d58577cc241f3a2c655144f81aaf95a4e108da894b38970561ae9002619fbbac9'
      '1fa922ed202bfc62cb08e0de2a7f3631435f8b47c8a3c563b4db4071ce74c46da6fa696a9e282d1e825d663b93bfd56c48dce1884bb10fccea063929f746443f'
      'd830a4232e53da21a1f2d1bdfebc3a02c10a1b8ad31d04fd616590d272ac737e98eb33af60528716bee78ec0ee8699031177277d9cff32542c67caf5f4459168'
      '1335ae0e178f3409a7803db83892dde5b9b7f0c750e24aef077badd678a09b850b84ec1597e4963cb5e675df1c0d6fb618496ecd76c35c798325590c2fb27a5e';
  static const _hashTableText =
      '0xebb64faf,0x7aadcc2,0xcf3187bf,0xe01138ff,0x6d0bfcff,0x5a30a3be,0xb41ad638,0x34180eb8,0xf233eb6f,0xb1a584cc,0xccc30dc7,0x47d1db51,0xd55653de,0x70a84fa1,0x57473c12,0xf76f0288,0x2c077f0a,0xda0dcad0,0xfbb86f6c,0xfdc4cf00,0x688a020d,0xe676c6a6,0x8cd6338b,0x1a3c8d0e,0xcce8b06b,0x6ad0ed0b,0xa0522717,0xdc71ac83,0x2285db71,0xd5b4dda6,0x736f8650,0x6560306c,0x617ce2a6,0xe423417e,0xa40e143,0x544e4032,0x88dffb2a,0x716c1ae0,0x4c467a88,0x5b23bb3,0xe1d0b866,0xbaa3dcb8,0xae3374d3,0xc3381a50,0x1702f75b,0xfe6da368,0xf0b4cf48,0x4e0ffbb8,0x72aad10d,0x26c53a3d,0xf2bce0f6,0xb4557581,0x4a257fdd,0x8c3182a2,0xab0b3b86,0x3d5dfb14,0x4f103634,0xd37b52d7,0x444eff16,0xeb0a33d1,0x6ca86f6e,0x284ba7,0x8387cfa,0x5fb37586';
  static const _magicHex = '2d4b4fca49750d433fb5ae2c226dcc56';
  static const _signKeyHex =
      'b23c2a470a20d105dc3f8c4438f8272ed46d6c89ffdcdedd5108698d26e9489d';
  static const _maxBodyBytes = 2 * 1024 * 1024;

  static final Uint8List _sbox = _hexBytes(_sboxHex);
  static final List<int> _hashTable = [
    for (final value in _hashTableText.split(',')) int.parse(value.trim()),
  ];
  static final Uint8List _magic = _hexBytes(_magicHex);
  static final Uint8List _signKey = _hexBytes(_signKeyHex);
  static final String _processNonce = base64Url.encode(
    Uint8List.fromList(
      List<int>.generate(18, (_) => Random.secure().nextInt(256)),
    ),
  );
  static final int _processStarted = DateTime.now().millisecondsSinceEpoch;
  static final _valueRule = RegExp(r'^[1-9][0-9]{0,29}$');

  /// 为 [base] 生成带签名的 URL 与头。[nowMs] 同时决定 `ts` 与 `_rticket` 起点。
  static ({String url, Map<String, String> headers}) sign({
    required String base,
    required Map<String, String> values,
    required Uint8List body,
    required int nowMs,
  }) {
    final parsed = Uri.tryParse(base);
    if (parsed == null ||
        parsed.scheme != 'https' ||
        parsed.userInfo.isNotEmpty ||
        parsed.hasQuery ||
        parsed.hasFragment ||
        (parsed.hasPort && parsed.port != 443)) {
      throw ArgumentError('v5 签名地址必须是不含账号、查询串的 HTTPS 地址');
    }
    if (nowMs < 0 || nowMs ~/ 1000 > 0x7fffffff) {
      throw RangeError('v5 签名时间戳超出范围');
    }
    final who = _validatedValues(values);
    if (body.length < 18 ||
        body.length > _maxBodyBytes ||
        body[0] != 0x1f ||
        body[1] != 0x8b ||
        body[2] != 8) {
      throw ArgumentError('v5 签名正文必须是有界 gzip 数据');
    }
    try {
      gzip.decode(body);
    } on Exception {
      throw ArgumentError('v5 签名正文必须是有效 gzip 数据');
    }
    final ts = nowMs ~/ 1000;
    final bodyHash = _md5(body);
    if (who.containsKey('ts')) who['ts'] = '$ts';
    for (var offset = 0; offset < 1024; offset++) {
      final ticket = '${nowMs + offset}';
      final fields = Map<String, String>.of(who)..['_rticket'] = ticket;
      final query = fields.entries
          .map((entry) => '${_encode(entry.key)}=${_encode(entry.value)}')
          .join('&');
      final queryHash = HongguoSign.sm3(utf8.encode(query));
      if (_branch(queryHash, bodyHash, ts) != 12) continue;
      final f13 = _hashF13(queryHash, bodyHash, ts);
      return (
        url: '$base?$query',
        headers: {
          'x-khronos': '$ts',
          'x-helios': _helios(ts),
          'x-medusa': _medusa(queryHash, f13, ts, who),
          'x-ss-stub': _hex(bodyHash).toUpperCase(),
          'x-ss-req-ticket': ticket,
        },
      );
    }
    throw StateError('无法在 1024 个时间票据内选中 v5 签名分支');
  }

  /// 离线向量入口：测试用，生产路径只调用 [sign]。
  static Uint8List hashF13ForTest(Uint8List query, Uint8List body, int ts) =>
      _hashF13(query, body, ts);

  /// 离线向量入口：测试用，生产路径只调用 [sign]。
  static Uint8List carrierEncryptForTest(
    Uint8List key,
    int ts,
    Uint8List source,
    Uint8List iv,
  ) => _CarrierV5(key, ts).encrypt(source, iv);

  static Map<String, String> _validatedValues(Map<String, String> values) {
    final result = Map<String, String>.of(values);
    for (final key in const ['device_id', 'iid']) {
      if (!_valueRule.hasMatch(result[key] ?? '')) {
        throw ArgumentError('v5 签名字段 $key 必须是正整数字符串');
      }
    }
    for (final key in const [
      'cdid',
      'version_name',
      'channel',
      'os_version',
      'device_type',
    ]) {
      final value = result[key]?.trim() ?? '';
      if (value.isEmpty || value.length > 128) {
        throw ArgumentError('v5 签名字段 $key 必须为非空且长度有界');
      }
    }
    if (result.containsKey('aid') && result['aid'] != '8662') {
      throw ArgumentError('v5 签名 aid 必须为 8662');
    }
    return result;
  }

  static String _medusa(
    Uint8List query,
    Uint8List f13,
    int ts,
    Map<String, String> who,
  ) {
    final flags = Uint8List(8);
    final device = _proto([
      _field(1, 1, sint: true),
      _field(2, 2, sint: true),
      _field(3, '8662'),
      _field(4, who['device_id']),
      _field(5, _processNonce),
      _field(6, '!noperm!'),
      _field(12, 'Asia/Shanghai,8'),
      _field(13, 'zh_CN'),
      _field(22, who['os_version']),
      _field(25, _processStarted, sint: true),
      _field(30, who['device_type']),
      _field(31, 'HONOR'),
      _field(32, who['device_type']),
      _field(34, 'HONOR'),
    ]);
    final env = _proto([
      _field(6, 'v04.10.03.04-bugfix'),
      _field(8, who['channel']),
      _field(12, device),
      _field(14, who['version_name']),
    ]);
    final message = _proto([
      _field(1, _magic),
      _field(2, 5, sint: true),
      _field(3, _random32(), sint: true),
      _field(4, '8662'),
      _field(5, who['device_id']),
      _field(6, '646637794'),
      _field(7, who['version_name']),
      _field(8, 'v04.10.03-ml-android'),
      _field(9, 0x040a0300, sint: true),
      _field(10, flags),
      _field(12, ts, sint: true),
      _field(13, f13),
      _field(14, Uint8List.sublistView(query, 0, 6)),
      _field(
        15,
        _proto([
          _field(1, 1, sint: true),
          _field(2, 1, sint: true),
          _field(3, 1, sint: true),
          _field(5, 1, sint: true),
        ]),
      ),
      _field(17, ts, sint: true),
      _field(20, 'none'),
      _field(21, 377, sint: true),
      _field(23, env),
      _field(
        24,
        '{"cmr":16777216,"cmr2":16777216,"un_h":11,"vpn":0,"kd":0,"dyn":"","do":1,"tk":true}',
      ),
    ]);
    final nonce = _random32();
    final high = (nonce >>> 16) & 255;
    final hash = HongguoSign.sm3([..._signKey, ..._le32(nonce), ..._signKey]);
    final seed = _le32(
      ~(((high << 11) | (nonce >>> 24)) ^ (high >>> 5) ^ high),
    );
    final transformed = Uint8List.fromList(
      [...flags, ..._xmxor(message, hash)].reversed.toList(),
    );
    for (var i = 0; i < transformed.length; i++) {
      transformed[i] ^= seed[(~i) & 3];
    }
    final check = 0x18000001 | ((query[0] & 63) << 14) | ((f13[0] & 63) << 8);
    final packed = Uint8List.fromList([
      0xca,
      ..._le32(_random32()),
      ..._le32(check),
      ...transformed,
      (nonce >>> 16) & 255,
      (nonce >>> 24) & 255,
    ]);
    final encrypted = _CarrierV5(
      _md5(Uint8List.sublistView(_signKey, 0, 16)),
      ts,
    ).encrypt(packed, _md5(Uint8List.sublistView(_signKey, 16)));
    final prefix = Uint8List.fromList([..._le32(5), ..._magic]);
    final time = _le32(ts);
    for (var i = 0; i < prefix.length; i++) {
      prefix[i] ^= time[i & 3];
    }
    return base64.encode([
      ...prefix,
      nonce & 255,
      (nonce >>> 8) & 255,
      0,
      1,
      ...encrypted,
    ]);
  }

  static String _helios(int ts) {
    final nonce = _le32(_random32());
    final ascii = utf8.encode(_hex(_md5([...nonce, ...utf8.encode('8662')])));
    final words = [for (var i = 0; i < 4; i++) _u64le(ascii, i * 8)];
    final table = <BigInt>[words[0]];
    var b0 = words.removeAt(0);
    var b8 = words.removeAt(0);
    for (var i = 0; i < 34; i++) {
      var value = _u64(_ror64(b8, 8) + b0) ^ BigInt.from(i);
      words.add(value);
      value = _u64(value ^ _ror64(b0, 61));
      table.add(value);
      b0 = value;
      b8 = words.removeAt(0);
    }
    final text = utf8.encode('$ts-646637794-8662');
    final padding = 16 - text.length % 16;
    final data = Uint8List.fromList([
      ...text,
      ...List.filled(padding, padding),
    ]);
    final output = Uint8List(data.length);
    for (var at = 0; at < data.length; at += 16) {
      var a = _u64le(data, at);
      var b = _u64le(data, at + 8);
      for (var i = 0; i < 34; i++) {
        b = _u64(table[i] ^ (a + _ror64(b, 8)));
        a = _u64(b ^ _ror64(a, 61));
      }
      _writeU64le(output, at, a);
      _writeU64le(output, at + 8, b);
    }
    return base64.encode([...nonce, ...output]);
  }

  static int _branch(Uint8List query, Uint8List body, int ts) =>
      _getIv(_getIv(_getIv(0x20230928, query), body), _le32(ts)) & 15;

  static int _getIv(int initial, List<int> bytes) {
    var value = _u32(initial);
    for (var i = 0; i < bytes.length; i++) {
      value = i.isEven
          ? _u32((value >>> 4) ^ value ^ (value << 6) ^ bytes[i])
          : _u32(~((value >>> 7) ^ value ^ (bytes[i] | (value << 12))));
    }
    return value;
  }

  static int _sumMd5(Uint8List bytes) {
    var check = 0x20220420;
    for (var i = 0; i < 12; i++) {
      final temp = (check >>> (i.isEven ? 3 : 5)) ^ check;
      final mixed = i.isEven
          ? bytes[i] ^ (check << 7)
          : ~(bytes[i] | (check << 11));
      check = _u32(mixed ^ temp);
    }
    return _u32((check | 4) ^ 0x1000000);
  }

  static Uint8List _hashF13(Uint8List query, Uint8List body, int ts) {
    if (_branch(query, body, ts) != 12) {
      throw StateError('Unsupported v5 hash branch');
    }
    const seed = 0x9d4a97c2;
    final count = _u32(seed + ts);
    final table = [for (final value in _hashTable) _ror32(value, count + 1)];
    final shift = (count + 2) & 7;
    final pad = Uint8List.fromList([
      for (final value in const [0xfa, 0x45, 0x61, 0xd7])
        ((value | (value << 8)) >>> shift) & 255,
    ]);
    final data = Uint8List.fromList([
      ...query,
      ...body,
      ..._le32(ts),
      ...pad,
      0,
      0,
      0,
      0,
      0,
      0,
      1,
      0xa0,
    ]);
    final schedule = <int>[
      for (var i = 0; i < data.length; i += 4)
        ByteData.sublistView(data, i, i + 4).getUint32(0, Endian.big),
    ];
    for (var i = 0; i < 112; i++) {
      final x = schedule[i + 1];
      final y = schedule[i + 14];
      schedule.add(
        _u32(
          schedule[i] +
              schedule[i + 9] +
              (_rol32(x, 14) ^ _rol32(x, 25) ^ (x >>> 3)) +
              (_rol32(y, 13) ^ _rol32(y, 15) ^ (y >>> 10)),
        ),
      );
    }
    final initial = [
      0x7aba4fc8,
      0x67166507,
      0x6403fa00,
      0x340f512f,
      984304912,
      3005047866,
      2874125293,
      2152413264,
    ].map((value) => _ror32(value, count)).toList();
    final state = List<int>.of(initial);
    for (var i = 0; i < 96; i++) {
      final base = seed + i;
      final n1 = ((state[4] ^ state[0]) & state[1]) ^ state[4];
      final n2 =
          _rol32(state[1], 26) ^ _rol32(state[1], 21) ^ _rol32(state[1], 7);
      final n4 = _u32(
        schedule[base & 127] + n1 + n2 + table[base & 63] + state[6],
      );
      final n5 =
          _rol32(state[3], 30) ^ _rol32(state[3], 19) ^ _rol32(state[3], 10);
      final n6 = (state[3] & state[5]) | ((state[3] | state[5]) & state[2]);
      final old = state[7];
      state.insert(0, state.removeLast());
      state[7] = _u32(n5 + n6 + n4);
      state[0] = _u32(old + n4);
    }
    final output = Uint8List(32);
    for (var i = 0; i < 8; i++) {
      ByteData.sublistView(
        output,
        i * 4,
        i * 4 + 4,
      ).setUint32(0, _u32(state[i] + initial[i]), Endian.big);
    }
    final folded = Uint8List(16);
    for (var i = 0; i < 16; i++) {
      folded[i] = output[i] ^ output[i + 16];
    }
    return Uint8List.fromList([...folded, ..._le32(_sumMd5(folded) | 0x20)]);
  }

  static Uint8List _xmxor(Uint8List data, Uint8List key) {
    final length = data.length;
    final encoded = Uint8List(length);
    for (var i = 0; i < length; i++) {
      final at = (i * 4) & 28;
      final d0 = key[at];
      final d1 = key[at + 1];
      var value = (~((((data[i] << 4) | (data[i] >> 4)) & 255) + d0)) ^ d1;
      value = ((((value & 255) << 3) | ((value & 255) >> 5))) & 255;
      encoded[length - i - 1] = (~(((value + d1) & 255) ^ d0)) & 255;
    }
    final last = encoded[length - 1] ^ encoded[length - 2];
    final first = encoded[0];
    encoded[0] = (~last + first) & 255;
    encoded[1] = ((encoded[0] ^ encoded[length - 1] ^ 254) + encoded[1]) & 255;
    encoded[2] =
        (encoded[2] +
            ((last - first) ^
                (((encoded[1] << 3) | (encoded[1] >> 5)) & 255) ^
                2)) &
        255;
    for (var i = 0; i < length - 4; i++) {
      final temp =
          (((encoded[i + 2] << 3) | (encoded[i + 2] >> 5)) & 255) ^
          encoded[i + 1] ^
          (i + 3);
      encoded[i + 3] = (~temp + encoded[i + 3]) & 255;
    }
    encoded[length - 1] ^= encoded[length - 2];
    var sum = 0;
    for (var i = 1; i < length; i++) {
      sum += encoded[i];
    }
    encoded[0] = ((encoded[0] ^ encoded[1]) + sum) & 255;
    return encoded;
  }

  static Uint8List _proto(List<Uint8List> fields) {
    final output = BytesBuilder(copy: false);
    for (final field in fields) {
      output.add(field);
    }
    return output.toBytes();
  }

  /// protobuf 字段；空字节串与空字符串省略，sint 按 zigzag 编码（与上游一致）。
  static Uint8List _field(int tag, Object? value, {bool sint = false}) {
    if (value == null) return Uint8List(0);
    if (sint) {
      final number = value as int;
      final zigzag = number < 0 ? -number * 2 - 1 : number * 2;
      return Uint8List.fromList([..._varint(tag * 8), ..._varint(zigzag)]);
    }
    final bytes = value is Uint8List
        ? value
        : Uint8List.fromList(utf8.encode(value.toString()));
    if (bytes.isEmpty) return Uint8List(0);
    return Uint8List.fromList([
      ..._varint(tag * 8 + 2),
      ..._varint(bytes.length),
      ...bytes,
    ]);
  }

  static Uint8List _varint(int value) {
    final out = <int>[];
    var n = value;
    while (n > 127) {
      out.add((n & 127) | 128);
      n >>= 7;
    }
    out.add(n);
    return Uint8List.fromList(out);
  }

  static int _random32() => Random.secure().nextInt(0x100000000);

  /// 与 JS `encodeURIComponent` 一致：`!'()` 转义，`*` 保持原样。
  static String _encode(String value) =>
      Uri.encodeComponent(value).replaceAll('%2A', '*');

  static Uint8List _md5(List<int> value) =>
      Uint8List.fromList(crypto.md5.convert(value).bytes);

  static Uint8List _le32(int value) {
    final bytes = Uint8List(4);
    ByteData.sublistView(bytes).setUint32(0, _u32(value), Endian.little);
    return bytes;
  }

  static int _u32(int value) => value & 0xffffffff;

  static int _rol32(int value, int count) {
    final n = count & 31;
    final x = _u32(value);
    return _u32((x << n) | (x >>> ((32 - n) & 31)));
  }

  static int _ror32(int value, int count) => _rol32(value, -count);

  static BigInt _u64(BigInt value) => value.toUnsigned(64);

  static BigInt _ror64(BigInt value, int count) =>
      _u64((value >> count) | (value << (64 - count)));

  static BigInt _u64le(List<int> bytes, int at) {
    var value = BigInt.zero;
    for (var i = 7; i >= 0; i--) {
      value = (value << 8) | BigInt.from(bytes[at + i]);
    }
    return value;
  }

  static void _writeU64le(Uint8List bytes, int at, BigInt value) {
    var rest = value;
    for (var i = 0; i < 8; i++) {
      bytes[at + i] = (rest & BigInt.from(255)).toInt();
      rest >>= 8;
    }
  }

  static Uint8List _hexBytes(String value) => Uint8List.fromList([
    for (var i = 0; i < value.length; i += 2)
      int.parse(value.substring(i, i + 2), radix: 16),
  ]);

  static String _hex(List<int> bytes) =>
      bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
}

/// 上游自定义两轮载体密码；不是标准 AES。
class _CarrierV5 {
  _CarrierV5(Uint8List key, int ts) {
    final word = ts & 3;
    _box = Uint8List.sublistView(
      HongguoPlaybackV5._sbox,
      word * 256,
      (word + 1) * 256,
    );
    _con = const [
      [2, 0, 3, 1],
      [1, 3, 2, 0],
      [3, 2, 1, 0],
      [2, 3, 1, 0],
    ][word];
    _order = const [
      [0, 9, 14, 15, 4, 13, 2, 7, 8, 1, 6, 3, 12, 5, 10, 11],
      [0, 9, 14, 11, 4, 13, 2, 3, 8, 1, 6, 15, 12, 5, 10, 7],
      [0, 9, 14, 3, 4, 13, 2, 15, 8, 1, 6, 11, 12, 5, 10, 7],
      [0, 9, 14, 15, 4, 13, 2, 3, 8, 1, 6, 11, 12, 5, 10, 7],
    ][word];
    final initial = const [
      0xbbb5de72,
      0xd4638d5b,
      0x92a5f73b,
      0x89f8a1c9,
    ][word];
    final expanded = Uint8List(48);
    for (var i = 0; i < 16; i++) {
      final initialByte = (initial >>> ((i & 3) * 8)) & 255;
      expanded[i] = initialByte ^ key[i];
    }
    var rounds = 8;
    for (var i = 4; i < 12; i++) {
      final at = 4 * (i - 1);
      var a = expanded[at];
      var b = expanded[at + 1];
      var c = expanded[at + 2];
      var d = expanded[at + 3];
      if (i & 3 == 0) {
        final temp = ((initial >> (rounds & 24)) ^ _box[b]) & 255;
        b = _box[c];
        c = _box[d];
        d = _box[a];
        a = temp;
      }
      rounds += 2;
      expanded[at + 4] = a ^ expanded[at - 12];
      expanded[at + 5] = b ^ expanded[at - 11];
      expanded[at + 6] = c ^ expanded[at - 10];
      expanded[at + 7] = d ^ expanded[at - 9];
    }
    _keys = [for (var i = 0; i < 12; i++) expanded.sublist(i * 4, i * 4 + 4)];
  }

  late final Uint8List _box;
  late final List<int> _con;
  late final List<int> _order;
  late final List<Uint8List> _keys;

  Uint8List _block(Uint8List value) {
    var rows = [
      for (var i = 0; i < 4; i++)
        [for (var j = 0; j < 4; j++) value[i * 4 + j]],
    ];
    void add(int offset) {
      for (var i = 0; i < 4; i++) {
        for (var j = 0; j < 4; j++) {
          rows[i][j] ^= _keys[offset + i][_con[j]];
        }
      }
    }

    add(0);
    for (var round = 1; round <= 2; round++) {
      final before = [
        for (final row in rows) [for (final value in row) _box[value]],
      ];
      final flat = [for (final index in _con) ...before[index]];
      rows = [
        for (var i = 0; i < 4; i++)
          [for (var k = 0; k < 4; k++) flat[_order[i * 4 + k]]],
      ];
      if (round == 1) {
        rows = [
          for (final row in rows) [for (final at in _con) row[at]],
        ];
        int xt(int x) => ((x << 1) ^ ((x & 128) != 0 ? 0x1b : 0)) & 255;
        for (var i = 0; i < 4; i++) {
          final t = rows[0][i] ^ rows[1][i] ^ rows[2][i] ^ rows[3][i];
          final u = rows[0][i];
          rows[0][i] ^= t ^ xt(rows[0][i] ^ rows[1][i]);
          rows[1][i] ^= t ^ xt(rows[1][i] ^ rows[2][i]);
          rows[2][i] ^= t ^ xt(rows[2][i] ^ rows[3][i]);
          rows[3][i] ^= t ^ xt(rows[3][i] ^ u);
        }
      }
      add(round * 4);
    }
    for (var i = 0; i < 4; i++) {
      for (var j = 0; j < 4; j++) {
        rows[i][j] ^= _keys[4 + i][j];
      }
    }
    return Uint8List.fromList([for (final row in rows) ...row]);
  }

  Uint8List encrypt(Uint8List source, Uint8List iv) {
    if (source.length < 248) {
      throw ArgumentError('v5 载体至少需要 248 字节');
    }
    const wire = [6, 5, 3, 4, 2, 7, 1, 0];
    const compact = [1, 7, 3, 6, 2, 0, 4, 5];
    final plaintext = Uint8List(32);
    for (var i = 0; i < 31; i++) {
      for (var j = 0; j < 8; j++) {
        plaintext[i] |= ((source[i * 8 + j] >> wire[j]) & 1) << compact[j];
      }
    }
    plaintext[31] = 1;
    final first = _block(_xor(Uint8List.sublistView(plaintext, 0, 16), iv));
    final key = Uint8List.fromList([
      ...first,
      ..._block(_xor(Uint8List.sublistView(plaintext, 16), first)),
    ]);
    final output = Uint8List.fromList(source);
    for (var i = 0; i < 31; i++) {
      for (var j = 0; j < 8; j++) {
        final at = i * 8 + j;
        output[at] =
            (output[at] & ~(1 << wire[j])) |
            (((key[i] >> compact[j]) & 1) << wire[j]);
      }
    }
    return Uint8List.fromList([key[31], ...output]);
  }

  static Uint8List _xor(Uint8List a, Uint8List b) =>
      Uint8List.fromList([for (var i = 0; i < a.length; i++) a[i] ^ b[i]]);
}
