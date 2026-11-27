// SPDX-License-Identifier: GPL-3.0-only
// 播放专用 ArgusBean551 / Ladon，移植自 jackotom/hongguo-drama
// b364419c src/native/playback-signature.js。上游源自 N3urda/hongguoTV
// 7444bb01 的 Argus.kt，并注明 ch6vip/fqapp 的 GPL-3.0-only 来源。
// 以下为公开协议常量，不是账号凭据；其他接口继续使用原有签名。

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:encrypt/encrypt.dart' as enc;

import 'hongguo_sign.dart';

abstract final class HongguoPlaybackSignature {
  static const _licenseId = 1611921764;

  /// 输入必须是最终 URL 的原始查询串和实际发送的压缩正文。
  static Map<String, String> sign({
    required String query,
    List<int>? body,
    required int seconds,
    required int randomField,
    required List<int> ladonRandom,
  }) {
    if (ladonRandom.length != 4) {
      throw ArgumentError.value(ladonRandom.length, 'ladonRandom.length');
    }
    final aid = int.tryParse(_param(query, 'aid')) ?? 1967;
    final stub = body == null || body.isEmpty
        ? ''
        : crypto.md5.convert(body).toString();
    return {
      'x-ss-req-ticket': '${seconds * 1000}',
      'x-khronos': '$seconds',
      'x-ladon': _ladon(seconds, aid, ladonRandom),
      'x-argus': _argus(query, stub, seconds, aid, randomField),
      if (stub.isNotEmpty) 'x-ss-stub': stub,
    };
  }

  static String _argus(
    String query,
    String stub,
    int seconds,
    int aid,
    int randomField,
  ) {
    final bean = _Proto()
      ..number(1, 1077940818)
      ..number(2, 2)
      ..number(3, randomField)
      ..text(4, '${aid == 0 ? 1967 : aid}')
      ..text(5, _param(query, 'device_id'))
      ..text(6, '$_licenseId')
      ..text(7, _param(query, 'version_name'))
      ..text(8, 'v04.04.05-ov-android')
      ..number(9, 134744640)
      ..bytes(10, List.filled(8, 0))
      ..number(11, 0)
      ..number(12, seconds << 1)
      ..bytes(
        13,
        HongguoSign.sm3(
          stub.isEmpty ? List.filled(16, 0) : _hex(stub),
        ).sublist(0, 6),
      )
      ..bytes(
        14,
        HongguoSign.sm3(
          query.isEmpty ? List.filled(16, 0) : utf8.encode(query),
        ).sublist(0, 6),
      )
      ..bytes(
        15,
        (_Proto()
              ..number(1, 1)
              ..number(2, 1)
              ..number(3, 1)
              ..number(7, 0xc792eccc))
            .data,
      )
      // 551 协议字段 16 固定为空，不能填查询串中的 iid。
      ..text(16, '')
      ..text(20, 'none')
      ..number(21, 738)
      ..bytes(
        23,
        (_Proto()
              ..text(1, 'NX551J')
              ..number(2, 8196)
              ..number(4, 0x80e0d800))
            .data,
      )
      ..number(25, 2);
    final key = _hex(
      'fc78e0a9657a0c748ce51559903ccf03510e51d3cff232d71343e88a321c5304',
    );
    final rounds = [for (var i = 0; i < 4; i++) _read64(key, i * 8)];
    for (var i = 4; i < 72; i++) {
      var mixed = _rotate(rounds[i - 1], 61) ^ rounds[i - 3];
      mixed ^= _rotate(mixed, 63);
      rounds.add(
        ~rounds[i - 4] ^
            mixed ^
            ((0x3dc94c3a046d678b >>> ((i - 4) % 62)) & 1) ^
            3,
      );
    }
    final data = _pad(bean.data);
    for (var at = 0; at < data.length; at += 16) {
      var x = _read64(data, at);
      var y = _read64(data, at + 8);
      for (final key in rounds) {
        final previous = y;
        y = x ^ (_rotate(y, 1) & _rotate(y, 8)) ^ _rotate(y, 2) ^ key;
        x = previous;
      }
      _write64(data, at, x);
      _write64(data, at + 8, y);
    }
    final magic = _hex('f2f7fcfff2f7fcff');
    final framed = [...magic, ...data, ..._hex('eafb2cfe8568519154')];
    for (var i = 8; i < framed.length; i++) {
      framed[i] ^= magic[i % 8];
    }
    final padded = _pad([...framed.reversed, 0x61, 0x6f]);
    final cipher = enc.Encrypter(
      enc.AES(
        enc.Key(_hex('d31e3718288a1027baab59f146a09a9c')),
        mode: enc.AESMode.cbc,
        padding: null,
      ),
    );
    final encrypted = cipher.encryptBytes(
      padded,
      iv: enc.IV(_hex('ea180a0336ed352fcd24e4d50018ae54')),
    );
    return base64.encode([0xf2, 0x81, ...encrypted.bytes]);
  }

  static String _ladon(int seconds, int aid, List<int> random) {
    final digest = Uint8List.fromList(
      utf8.encode(
        crypto.md5.convert([...random, ...utf8.encode('$aid')]).toString(),
      ),
    );
    var a = _read64(digest, 0);
    var b = _read64(digest, 8);
    final queue = [_read64(digest, 16), _read64(digest, 24)];
    final keys = <int>[];
    for (var i = 0; i < 34; i++) {
      keys.add(a);
      final mixed = (_rotate(b, 56) + a) ^ i;
      queue.add(mixed);
      a = mixed ^ _rotate(a, 3);
      b = queue.removeAt(0);
    }
    final data = _pad(utf8.encode('$seconds-$_licenseId-$aid'));
    for (var at = 0; at < data.length; at += 16) {
      var a = _read64(data, at);
      var b = _read64(data, at + 8);
      for (final key in keys) {
        b = key ^ (a + _rotate(b, 56));
        a = b ^ _rotate(a, 3);
      }
      _write64(data, at, a);
      _write64(data, at + 8, b);
    }
    return base64.encode([...random, ...data]);
  }

  static String _param(String query, String name) {
    for (final part in query.split('&')) {
      final at = part.indexOf('=');
      String decode(String text) {
        try {
          return Uri.decodeQueryComponent(text);
        } on FormatException {
          return text;
        }
      }

      if (decode(at < 0 ? part : part.substring(0, at)) == name) {
        return decode(at < 0 ? '' : part.substring(at + 1));
      }
    }
    return '';
  }

  // Dart VM 的 int 为 64 位补码；逻辑右移保持与上游 uint64 回绕一致。
  static int _rotate(int n, int bits) => (n << bits) | (n >>> (64 - bits));
  static int _read64(Uint8List bytes, int at) =>
      ByteData.sublistView(bytes).getUint64(at, Endian.little);
  static void _write64(Uint8List bytes, int at, int value) =>
      ByteData.sublistView(bytes).setUint64(at, value, Endian.little);
  static Uint8List _pad(List<int> data) => Uint8List.fromList([
    ...data,
    ...List.filled(16 - data.length % 16, 16 - data.length % 16),
  ]);
  static Uint8List _hex(String text) => Uint8List.fromList([
    for (var i = 0; i < text.length; i += 2)
      int.parse(text.substring(i, i + 2), radix: 16),
  ]);
}

class _Proto {
  final data = <int>[];
  void _varint(int value) {
    var n = value & 0xffffffff;
    while (n >= 128) {
      data.add((n & 127) | 128);
      n >>>= 7;
    }
    data.add(n);
  }

  void number(int tag, int value) {
    _varint(tag << 3);
    _varint(value);
  }

  void bytes(int tag, List<int> value) {
    _varint((tag << 3) | 2);
    _varint(value.length);
    data.addAll(value);
  }

  void text(int tag, String value) => bytes(tag, utf8.encode(value));
}
