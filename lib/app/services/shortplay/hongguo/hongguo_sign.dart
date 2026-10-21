import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:encrypt/encrypt.dart' as encrypt;

/// 红果（番茄系）App 接口的互操作签名。
///
/// 这里只实现公开协议所需的字节级变换：`X-Gorgon`、评论版 `X-Gorgon`、
/// `X-Argus`、`X-Ladon` 与 SM3。全部为纯函数，便于用固定向量做回归测试；
/// 协议常量集中在 [profile] 中，源站升级时只需替换这一处。
abstract final class HongguoSign {
  /// 与已验证请求一致的 App 画像；数值变化会影响签名校验。
  static const profile = (
    aid: 8662,
    appName: 'novelread',
    versionCode: 73532,
    versionName: '7.3.5.32',
    argusAppId: '3019',
    argusAid: '1611921764',
    argusVersion: '6.8.1.32',
    argusSdk: 'v04.07.01-ml-android',
    ladonSalt: '-1611921764-3019',
  );

  static const _gorgonKey = [
    0x44, 0xb9, 0xb9, 0xd9, 0xa4, 0xae, 0xf9, 0xfc, 0xa4, 0x93, //
    0xaa, 0x75, 0x7c, 0xa3, 0xc2, 0xc4, 0xa4, 0x96, 0x93, 0x8f,
  ];

  static const _argusKey =
      'ac1adaae95a7af94a5114ab3b3a97dd80050aa0a39314c40528caec95256c28c';

  /// 11 字节随机数：前 2 字节决定 Gorgon 头，第 3-6 字节作为 Ladon 前缀。
  static Uint8List nonce([Random? random]) {
    final source = random ?? Random.secure();
    return Uint8List.fromList(
      List<int>.generate(11, (_) => source.nextInt(256)),
    );
  }

  /// 目录、详情、播放使用的经典 `X-Gorgon`。
  static String gorgon({
    required String rawQuery,
    required String body,
    required int seconds,
  }) {
    final payload = Uint8List(20);
    payload.setRange(0, 4, _md5(rawQuery).sublist(0, 4));
    payload.setRange(4, 8, _md5(body).sublist(0, 4));
    payload.setRange(12, 16, const [0, 6, 11, 28]);
    payload[16] = (seconds >> 24) & 0xff;
    payload[17] = (seconds >> 16) & 0xff;
    payload[18] = (seconds >> 8) & 0xff;
    payload[19] = seconds & 0xff;
    for (var i = 0; i < 20; i++) {
      payload[i] ^= _gorgonKey[i];
    }
    for (var i = 0; i < 20; i++) {
      final mixed = _rotateLeft8(payload[i], 4) ^ payload[(i + 1) % 20];
      payload[i] = _reverse8(mixed) ^ 0xff ^ 20;
    }
    return _hex([0x84, 0x04, 0x40, 0x1c, 0, 0, ...payload]);
  }

  /// 评论接口使用的 `X-Gorgon`，头部字节由随机数派生。
  static String commentGorgon({
    required String rawQuery,
    required int seconds,
    required List<int> nonce,
  }) {
    final head2 = (nonce[0] % 7 + 1) << 5;
    final head3 = 0xe0 | (nonce[1] & 15);
    final seed = List<int>.filled(20, 0);
    seed.setRange(0, 4, _md5(rawQuery).sublist(0, 4));
    seed.setRange(12, 16, const [0, 1, 7, 4]);
    seed[16] = (seconds >> 24) & 0xff;
    seed[17] = (seconds >> 16) & 0xff;
    seed[18] = (seconds >> 8) & 0xff;
    seed[19] = seconds & 0xff;
    final key = [0x4a, 0, 0x16, head3, 0x47, 0x6c, 0, head2];
    final box = List<int>.generate(256, (i) => i);
    var j = 0;
    for (var i = 0; i < 256; i++) {
      j = (j + box[i] + key[i & 7]) & 0xff;
      final swap = box[i];
      box[i] = box[j];
      box[j] = swap;
    }
    j = 0;
    for (var offset = 0; offset < 20; offset++) {
      final i = (offset + 1) & 0xff;
      j = (j + box[i]) & 0xff;
      final swap = box[i];
      box[i] = box[j];
      box[j] = swap;
      seed[offset] ^= box[(box[i] + box[j]) & 0xff];
    }
    for (var i = 0; i < 20; i++) {
      seed[i] = _reverse8(_rotateLeft8(seed[i], 4) ^ seed[(i + 1) % 20]) ^ 0xeb;
    }
    return _hex([0x84, 4, head2, head3, 0, 0, ...seed]);
  }

  /// `X-Argus`。
  ///
  /// 不传 [installId] 时为评论版（弹幕）；传入 [installId] 与 [body] 时为
  /// 目录/详情/播放使用的 App 版，字段 6 为安装号、字段 13 为请求体 SM3。
  static String argus({
    required String rawQuery,
    required int seconds,
    required List<int> nonce,
    String? installId,
    List<int>? body,
  }) {
    final player = installId != null;
    final key = _unhex(_argusKey);
    final message = <int>[];
    void addVarint(int value) {
      var current = value;
      while (current >= 0x80) {
        message.add((current & 0x7f) | 0x80);
        current >>>= 7;
      }
      message.add(current);
    }

    void field(int number, int value) {
      addVarint(number * 8);
      addVarint(value);
    }

    void bytesField(int number, List<int> value) {
      addVarint(number * 8 + 2);
      addVarint(value.length);
      message.addAll(value);
    }

    field(1, (player ? 0x20200551 : 0x20200929) * 2);
    field(2, 2);
    field(
      3,
      ByteData.sublistView(
        nonce is Uint8List ? nonce : Uint8List.fromList(nonce),
        6,
        10,
      ).getUint32(0, Endian.little),
    );
    bytesField(4, utf8.encode(player ? '8662' : profile.argusAppId));
    bytesField(6, utf8.encode(player ? installId : profile.argusAid));
    bytesField(
      7,
      utf8.encode(player ? profile.versionName : profile.argusVersion),
    );
    bytesField(8, utf8.encode(profile.argusSdk));
    field(9, 135135744);
    bytesField(10, List.filled(8, 0));
    field(12, seconds * 2);
    bytesField(
      13,
      sm3(player ? (body ?? const <int>[]) : List.filled(16, 0)).sublist(0, 6),
    );
    bytesField(14, sm3(utf8.encode(rawQuery)).sublist(0, 6));
    final nested = <int>[8, 2 + (nonce[10] % 49) * 2];
    for (final number in const [2, 3, 4]) {
      var value = 1388734;
      nested.add(number * 8);
      while (value >= 0x80) {
        nested.add((value & 0x7f) | 0x80);
        value >>>= 7;
      }
      nested.add(value);
    }
    bytesField(15, nested);
    bytesField(20, utf8.encode('none'));
    field(21, 738);

    var data = _pad16(message);
    final seed = <int>[...key, 0x3c, 0xcc, 0x56, 0x7b, ...key];
    final derived = sm3(seed);
    final rounds = List<int>.filled(72, 0);
    for (var i = 0; i < 4; i++) {
      rounds[i] = _readUint64Le(derived, i * 8);
    }
    for (var i = 4; i < 72; i++) {
      var mixed = _rotateLeft64(rounds[i - 1], -3) ^ rounds[i - 3];
      mixed ^= _rotateLeft64(mixed, -1);
      rounds[i] =
          (~rounds[i - 4] ^
              mixed ^
              ((0x3dc94c3a046d678b >>> ((i - 4) % 62)) & 1) ^
              3) &
          0xffffffffffffffff;
    }
    for (var offset = 0; offset < data.length; offset += 16) {
      var left = _readUint64Le(data, offset);
      var right = _readUint64Le(data, offset + 8);
      for (final round in rounds) {
        final nextLeft = right;
        final nextRight =
            (left ^
                (_rotateLeft64(right, 1) & _rotateLeft64(right, 8)) ^
                _rotateLeft64(right, 2) ^
                round) &
            0xffffffffffffffff;
        left = nextLeft;
        right = nextRight;
      }
      _writeUint64Le(data, offset, left);
      _writeUint64Le(data, offset + 8, right);
    }
    const mask = [0xd0, 0x4f, 0xfd, 0xff, 0xd0, 0x4f, 0xfd, 0xff];
    for (var i = 0; i < data.length; i++) {
      data[i] ^= mask[i % 8];
    }
    data = Uint8List.fromList([...mask, ...data]);
    final reversed = data.reversed.toList();
    final container = _pad16(<int>[
      0xa6, 0xe7, 0x83, 0xee, 0x70, 0x01, 0x10, 0x09, 0x18, //
      ...reversed,
      0x56,
      0x7b,
    ]);
    final aesKey = _md5Bytes(key.sublist(0, 16));
    final iv = _md5Bytes(key.sublist(16));
    final encrypted = _aesCbcEncrypt(
      Uint8List.fromList(aesKey),
      Uint8List.fromList(iv),
      Uint8List.fromList(container),
    );
    return base64.encode([0x3c, 0xcc, ...encrypted]);
  }

  /// `X-Ladon`。
  ///
  /// 评论版载荷为 `时间戳-1611921764-3019`；App 版（[playerAid] 非空）为
  /// `时间戳-aid`。
  static String ladon({
    required String aid,
    required int seconds,
    required List<int> prefix,
    String? playerAid,
  }) {
    final digest = Uint8List.fromList(
      utf8.encode(_hex(_md5Bytes(<int>[...prefix, ...utf8.encode(aid)]))),
    );
    var left = _readUint64Le(digest, 0);
    var right = _readUint64Le(digest, 8);
    final queue = <int>[_readUint64Le(digest, 16), _readUint64Le(digest, 24)];
    final keys = List<int>.filled(34, 0);
    for (var i = 0; i < keys.length; i++) {
      keys[i] = left;
      final mixed =
          ((_rotateLeft64(right, -8) + left) & 0xffffffffffffffff) ^ i;
      queue.add(mixed);
      left = mixed ^ _rotateLeft64(left, 3);
      right = queue.removeAt(0);
    }
    final data = _pad16(
      utf8.encode(
        playerAid == null
            ? '$seconds${profile.ladonSalt}'
            : '$seconds-$playerAid',
      ),
    );
    for (var offset = 0; offset < data.length; offset += 16) {
      var position = _readUint64Le(data, offset);
      var state = _readUint64Le(data, offset + 8);
      for (final key in keys) {
        state =
            key ^ ((position + _rotateLeft64(state, -8)) & 0xffffffffffffffff);
        position = state ^ _rotateLeft64(position, 3);
      }
      _writeUint64Le(data, offset, position);
      _writeUint64Le(data, offset + 8, state);
    }
    return base64.encode([...prefix, ...data]);
  }

  /// 国密 SM3，用于 `X-Argus` 的字段与轮函数。
  static Uint8List sm3(List<int> input) {
    final data = <int>[...input, 0x80];
    while (data.length % 64 != 56) {
      data.add(0);
    }
    final bitLength = input.length * 8;
    for (var shift = 7; shift >= 0; shift--) {
      data.add((bitLength >>> (shift * 8)) & 0xff);
    }
    final state = [
      0x7380166f, 0x4914b2b9, 0x172442d7, 0xda8a0600, //
      0xa96f30bc, 0x163138aa, 0xe38dee4d, 0xb0fb0e4e,
    ];
    for (var offset = 0; offset < data.length; offset += 64) {
      final words = List<int>.filled(68, 0);
      for (var i = 0; i < 16; i++) {
        words[i] =
            ((data[offset + i * 4] << 24) |
                (data[offset + i * 4 + 1] << 16) |
                (data[offset + i * 4 + 2] << 8) |
                data[offset + i * 4 + 3]) &
            0xffffffff;
      }
      for (var i = 16; i < 68; i++) {
        final value =
            (words[i - 16] ^ words[i - 9] ^ _rotateLeft32(words[i - 3], 15)) &
            0xffffffff;
        words[i] =
            (value ^
                _rotateLeft32(value, 15) ^
                _rotateLeft32(value, 23) ^
                _rotateLeft32(words[i - 13], 7) ^
                words[i - 6]) &
            0xffffffff;
      }
      var a = state[0], b = state[1], c = state[2], d = state[3];
      var e = state[4], f = state[5], g = state[6], h = state[7];
      for (var i = 0; i < 64; i++) {
        var t = 0x79cc4519;
        var ff = (a ^ b ^ c) & 0xffffffff;
        var gg = (e ^ f ^ g) & 0xffffffff;
        if (i >= 16) {
          t = 0x7a879d8a;
          ff = (a & b) | (a & c) | (b & c);
          gg = (e & f) | ((~e & 0xffffffff) & g);
        }
        final ss1 = _rotateLeft32(
          (_rotateLeft32(a, 12) + e + _rotateLeft32(t, i)) & 0xffffffff,
          7,
        );
        final tt1 =
            (ff +
                d +
                (ss1 ^ _rotateLeft32(a, 12)) +
                (words[i] ^ words[i + 4])) &
            0xffffffff;
        final tt2 = (gg + h + ss1 + words[i]) & 0xffffffff;
        final nextA = tt1;
        final nextB = a;
        final nextC = _rotateLeft32(b, 9);
        final nextD = c;
        final nextE =
            (tt2 ^ _rotateLeft32(tt2, 9) ^ _rotateLeft32(tt2, 17)) & 0xffffffff;
        final nextF = e;
        final nextG = _rotateLeft32(f, 19);
        final nextH = g;
        a = nextA;
        b = nextB;
        c = nextC;
        d = nextD;
        e = nextE;
        f = nextF;
        g = nextG;
        h = nextH;
      }
      for (final pair in [
        (0, a), (1, b), (2, c), (3, d), //
        (4, e), (5, f), (6, g), (7, h),
      ]) {
        state[pair.$1] = (state[pair.$1] ^ pair.$2) & 0xffffffff;
      }
    }
    final output = ByteData(32);
    for (var i = 0; i < 8; i++) {
      output.setUint32(i * 4, state[i]);
    }
    return output.buffer.asUint8List();
  }

  static Uint8List _pad16(List<int> data) {
    final padding = 16 - data.length % 16;
    return Uint8List.fromList([...data, ...List.filled(padding, padding)]);
  }

  static List<int> _md5(String value) => _md5Bytes(utf8.encode(value));

  static Uint8List _md5Bytes(List<int> value) =>
      Uint8List.fromList(crypto.md5.convert(value).bytes);

  static int _rotateLeft32(int value, int shift) {
    final count = shift & 31;
    return ((value << count) | (value >>> (32 - count))) & 0xffffffff;
  }

  static int _rotateLeft64(int value, int shift) {
    final count = shift & 63;
    return ((value << count) | (value >>> (64 - count))) & 0xffffffffffffffff;
  }

  static int _rotateLeft8(int value, int shift) =>
      ((value << shift) | (value >> (8 - shift))) & 0xff;

  static int _reverse8(int value) {
    var result = 0;
    for (var i = 0; i < 8; i++) {
      result = (result << 1) | ((value >> i) & 1);
    }
    return result & 0xff;
  }

  static int _readUint64Le(Uint8List data, int offset) => ByteData.sublistView(
    data,
    offset,
    offset + 8,
  ).getUint64(0, Endian.little);

  static void _writeUint64Le(Uint8List data, int offset, int value) {
    ByteData.sublistView(
      data,
      offset,
      offset + 8,
    ).setUint64(0, value, Endian.little);
  }

  /// 原始 AES-128-CBC（不做额外填充），调用方已按 16 字节补齐。
  static Uint8List _aesCbcEncrypt(Uint8List key, Uint8List iv, Uint8List data) {
    final encrypter = encrypt.Encrypter(
      encrypt.AES(encrypt.Key(key), mode: encrypt.AESMode.cbc, padding: null),
    );
    return encrypter.encryptBytes(data, iv: encrypt.IV(iv)).bytes;
  }

  static List<int> _unhex(String value) => [
    for (var i = 0; i + 1 < value.length; i += 2)
      int.parse(value.substring(i, i + 2), radix: 16),
  ];

  static String _hex(List<int> value) =>
      value.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
}
