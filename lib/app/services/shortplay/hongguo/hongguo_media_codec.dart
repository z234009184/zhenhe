// SPDX-License-Identifier: GPL-3.0-only
//
// 移植自 hongguo-drama `src/native/app-source.js`（GPL-3.0-only）。
// 来源链路：woshishiq1/drpys commit 22261adfa31435e3b3ef5a730b8a2a75bcaf1715
// `spider/js/红果果[短].js`，经 N3urda/hongguoTV commit
// eea73e6a45569a2cbbb9440f7cd5290c459b0b70 整理。
// 修改说明：改写为 Dart 纯函数、随机源与时间可注入以便固定向量测试；
// 仅保留短剧目录/取流所需的签名、protobuf 与密钥派生算法。
//
// 数组、S 盒与 SDK 协议常量属于公开协议参数，不是用户凭据。

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:encrypt/encrypt.dart' as encrypt;

import 'hongguo_sign.dart';

/// 新版 App 取流使用的字节级算法集合。
///
/// 全部为纯函数（随机与时间通过参数注入），方便用 Node 参考实现生成的
/// 固定向量做逐字节回归。协议常量集中在本文件，源站升级时只需替换签名层。
abstract final class HongguoMediaCodec {
  static const videoApi =
      'https://api5-normal-sinfonlineb.fqnovel.com/novel/player/multi_video_model/v1/';
  static const videoUserAgent =
      'com.phoenix.read/71332 (Linux; U; Android 16; zh_CN; 25053RT47C; '
      'Build/BP2A.250605.031.A3; Cronet/TTNetVersion:04657795 2026-01-23 '
      'QuicVersion:c67e9834 2025-09-08)';
  static const versionName = '7.1.3.32';
  static const versionCode = '71332';
  static const aid = '8662';

  /// 请求 query 的字段顺序即签名输入顺序，禁止排序。
  static const device = <String, String>{
    'ac': 'wifi',
    'channel': 'update_64',
    'aid': '8662',
    'app_name': 'novelread',
    'version_code': '71332',
    'version_name': '7.1.3.32',
    'device_platform': 'android',
    'os': 'android',
    'ssmix': 'a',
    'device_type': '25053RT47C',
    'device_brand': 'Redmi',
    'language': 'zh',
    'os_api': '36',
    'os_version': '16',
    'manifest_version_code': '71332',
    'resolution': '1280*2772',
    'dpi': '520',
    'update_version_code': '71332',
    'host_abi': 'arm64-v8a',
    'dragon_device_type': 'phone',
    'pv_player': '71332',
    'compliance_status': '0',
    'need_personal_recommend': '1',
    'player_so_load': '1',
    'is_android_pad_screen': '0',
  };

  static const _branch2Sv = <int>[
    0xa7aefe20, 0x7149f1d6, 0x47e4ca07, 0xe9b58f67, 0x93b924de, 0xc614d0f5, //
    0x38afe0ef, 0xb2bbad73, 0xe24444c3, 0x9d3aec9b, 0xdf7b37e4, 0xd8b16d40,
    0xf8ac31b8, 0x76b9a90b, 0x31d833ee, 0x953fce64, 0x353595a4, 0x4609c13b,
    0x36925008, 0x8c6d0925, 0x5df5c177, 0x1cfbf52b, 0x8a4fa7f0, 0x114ca35e,
    0x8193f984, 0x7a7a8733, 0x316ab4d5, 0x3c20cfc9, 0xa6d84453, 0x3a18500c,
    0x798ec47a, 0x97a76b28, 0x66c4ff96, 0x51716443, 0xdd2fc3b, 0xb5696da7,
    0xbbeb3ac5, 0x5c53d204, 0xd32608ce, 0x7279b9ec, 0xf4188ecf, 0xf7d793db,
    0x332cc491, 0xab76ae15, 0x9bebe727, 0x18a01384, 0x5be9f8a7, 0x5f90a754,
    0x39b663c0, 0x36673c83, 0x7c92f514, 0x9d7d94d7, 0xe2e8d9aa, 0x5f7e9ea9,
    0x7abd4551, 0x569e05da, 0x40a25632, 0x3df5a9a5, 0xbab37d80, 0x454286dc,
    0x3f5d4e78, 0x3d7b75d, 0xb1fe4af7, 0xa5ab26a3,
  ];

  static const _branch2OrdersBase64 =
      'DwcEAAkIAwoGCwUNDgEMAg8FCAwACQIBAwcOBgsKDQQGBQAHDAAKBAgPAQsNCQIOBgsCBQQDCAEB'
      'BwoADQwJDg0HDg8LAggDDAUJAQAEBgoNCQIGDwsKBAgHAAwFAwEODAkPBwYPAw4CDQQFAQsKAAwF'
      'CgkOCAIEBAcDDwEGCwALDwQIAgoHAAkNBgEOAwUMCwYKBQgCDAMHDw4JDQABBAkGCA8FCAAECgsD'
      'DQECDA4JDQwGBAcKAwMPAAgBBQIOAQANDwkKCw4EAggHAwYMBQEICgwPCQUGCwADBAIOBw0ECA8A'
      'DA8ODQoBBgIHCQUDBAIFCA0LCgYGAA4PBwwJAwoIBA8ACwEGDQwHCQMOBQIKBwsFDwACDgEIAw0M'
      'BgkEDQcPCAUPBgQLCg4MCQACAw0MAgcEAQsODggGDwkFAAM=';

  static const _tt02 = <int>[
    0xebb64faf, 0x7aadcc2, 0xcf3187bf, 0xe01138ff, 0x6d0bfcff, 0x5a30a3be, //
    0xb41ad638, 0x34180eb8, 0xf233eb6f, 0xb1a584cc, 0xccc30dc7, 0x47d1db51,
    0xd55653de, 0x70a84fa1, 0x57473c12, 0xf76f0288, 0x2c077f0a, 0xda0dcad0,
    0xfbb86f6c, 0xfdc4cf00, 0x688a020d, 0xe676c6a6, 0x8cd6338b, 0x1a3c8d0e,
    0xcce8b06b, 0x6ad0ed0b, 0xa0522717, 0xdc71ac83, 0x2285db71, 0xd5b4dda6,
    0x736f8650, 0x6560306c, 0x617ce2a6, 0xe423417e, 0xa40e143, 0x544e4032,
    0x88dffb2a, 0x716c1ae0, 0x4c467a88, 0x5b23bb3, 0xe1d0b866, 0xbaa3dcb8,
    0xae3374d3, 0xc3381a50, 0x1702f75b, 0xfe6da368, 0xf0b4cf48, 0x4e0ffbb8,
    0x72aad10d, 0x26c53a3d, 0xf2bce0f6, 0xb4557581, 0x4a257fdd, 0x8c3182a2,
    0xab0b3b86, 0x3d5dfb14, 0x4f103634, 0xd37b52d7, 0x444eff16, 0xeb0a33d1,
    0x6ca86f6e, 0x284ba7, 0x8387cfa, 0x5fb37586,
  ];

  static const _sboxBase64 =
      '+n0Ia5xZs0sEXznQOEqRmQBnpiCf9U2Ccybu3xhmgzOAAxn72f6uqqmwUsYL83klTni0NqxdGieei'
      'Nu9PGPsSRXBMB/cuFbUbM3KCUPINaPvHvSW0vwOcnuUhNHqRVpiAj/TEoE0K91+5ijypUYTATsh9mE'
      '3KSoN7Yyvv51cuyR2D3XkU4nhmI2xmmVwT1RMWKtub4sjxAcRDLrPoKSO2AU9FLLadMPX577Wf95IF'
      'j6FkKFVt3dCIsmGUC4X+WQxLJvxbRxEaOPpqJOXyzJX6+Vxaq3AzMfF/WAdoi1Hp+JRaV56zgpBtpW'
      'P97mH4DoGEIq1+FvV8LyS/3wvwugbQOwb2r26mJEMsiuDQTRn+wrYdrVGBVlhI3WQhyrjUBVMrLF56'
      '67llUcEaPCGPVGLD8qO5LlO8hKCvA7V9+8oJc9bXelqVQLhM76T5/WtnT45JKji+hdX0HoNCDDWuKO'
      'N/QeaxB5uImSX0h2wv0VmP2zd2yeApxHcpsVS+MC2yFwAc2B7oBkTqsk1SEvTpM2fmfMQREBUfin0B'
      'h+iq6EvPPavhWI2IX9e3yAas7Tm/3KEj2UmlFp36kN4x0rMLBRrxuh0U/zUHM4xcAMYjJY4MonxOl/'
      'X+alpt2M3WMI7w3HLnpIBigtNiJu7T21v4P6lSd5WFgntnMEt7oF92XzRLkJbTcGmXepE/UVOG6E/0'
      'YnhfS+q26utWcuxzpooyeD2cDlK1/8w9d28VzsRjbLuALbmGlp8+d7EzS6Au7lMpZ+ECMZvQmzwJ+e'
      'LOpxR+2chdUExp8ogQyq3v9l68rX4jCwjg0+PYKAEEzcU4wHFY2ZcdIHfWL1okD3SszT0GZMyKdZJr'
      'g1L2AeerB4tC0C4crp2EHGo5FYdSP7lwkeR2ocmnR+Ia8CYviUJlzOjhRZef9xuVOn3qcjow3fQgiv'
      'sAmKKkg4+sA8F8/GWeDiGNhg8JM8KtFPMYWWkx5TVFX5t73kiNRJqjlIGVXtGZFCV4gzt0xcDopuZ6'
      'xz8r9Rzafpf9ywev8jh8592gHFIqpStZPuJxmDDMrNN0uBE3V+oscdoIzTJbRJ/t+sVvqnReJOgDJ'
      'Kk10fjisJwqyZBmnmn2BSFj8BvVtCMEbkuPOKdzw7eA11GPs04Qw8zWtkaZWwiO/wwpojqN6K0jY5R'
      'nNZA7vn4hPSul+nKCkVnVwQvg1zVxcSCtqORmB9KrJaBbssbCQivGJVJfVTt+hYxOtq4ZvWl8f4QA'
      'QZ0zGPffCgl9s6yT4vlvIdpu4YhBwA25wtQWZsc6GJYGWHyvSdeuh3mmUI9DSq13Fsp8C1MU3tqc0'
      '4/df9LoTUXVXI5INOw/e8C7Hd+5CvbkMEFnnrUUmskEw==';

  static final Uint8List _sbox = base64.decode(_sboxBase64);
  static final Uint8List _branch2Orders = base64.decode(_branch2OrdersBase64);

  // ---------------------------------------------------------------- 基础工具

  static int _u32(int value) => value & 0xffffffff;

  static int _int32(int value) {
    final narrowed = value & 0xffffffff;
    return narrowed >= 0x80000000 ? narrowed - 0x100000000 : narrowed;
  }

  static int _rol32(int value, int count) {
    final n = count & 31;
    return _u32((_u32(value) << n) | (_u32(value) >>> (32 - n)));
  }

  static int _ror32(int value, int count) {
    final n = count & 31;
    return _u32((_u32(value) >>> n) | (_u32(value) << (32 - n)));
  }

  static int _ror64(int value, int count) {
    final n = count & 63;
    if (n == 0) return value;
    return (value >>> n) | (value << (64 - n));
  }

  static Uint8List _le32(int value) {
    final data = ByteData(4)..setUint32(0, _u32(value), Endian.little);
    return data.buffer.asUint8List();
  }

  static Uint8List _be32(int value) {
    final data = ByteData(4)..setUint32(0, _u32(value), Endian.big);
    return data.buffer.asUint8List();
  }

  static int _readUint32Le(Uint8List data, int offset) => ByteData.sublistView(
    data,
    offset,
    offset + 4,
  ).getUint32(0, Endian.little);

  static int _readUint32Be(Uint8List data, int offset) =>
      ByteData.sublistView(data, offset, offset + 4).getUint32(0, Endian.big);

  static int _readUint64Le(Uint8List data, int offset) => ByteData.sublistView(
    data,
    offset,
    offset + 8,
  ).getUint64(0, Endian.little);

  static void _writeUint32Le(Uint8List data, int offset, int value) {
    ByteData.sublistView(
      data,
      offset,
      offset + 4,
    ).setUint32(0, _u32(value), Endian.little);
  }

  static void _writeUint32Be(Uint8List data, int offset, int value) {
    ByteData.sublistView(
      data,
      offset,
      offset + 4,
    ).setUint32(0, _u32(value), Endian.big);
  }

  static void _writeUint64Le(Uint8List data, int offset, int value) {
    ByteData.sublistView(
      data,
      offset,
      offset + 8,
    ).setUint64(0, value, Endian.little);
  }

  static Uint8List _concat(List<List<int>> parts) {
    final output = BytesBuilder(copy: false);
    for (final part in parts) {
      output.add(part);
    }
    return output.takeBytes();
  }

  static Uint8List _xorBytes(List<int> left, List<int> right) {
    final output = Uint8List(left.length);
    for (var index = 0; index < left.length; index++) {
      output[index] = left[index] ^ right[index % right.length];
    }
    return output;
  }

  static Uint8List _md5(List<int> value) =>
      Uint8List.fromList(crypto.md5.convert(value).bytes);

  static String _hex(List<int> value) =>
      value.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();

  static String md5HexUpper(List<int> value) => _hex(_md5(value)).toUpperCase();

  static Uint8List _sm3(List<int> value) => HongguoSign.sm3(value);

  static int _popCount(int value) {
    var count = 0;
    var current = value;
    while (current > 0) {
      count += current & 1;
      current >>= 1;
    }
    return count;
  }

  /// Python `urllib.parse.quote` 兼容的 query 编码。
  ///
  /// 签名对 query 字节敏感：JS 参考实现保留 `*`，并把 `!'()` 转成大写
  /// 百分号转义，这里必须一致。
  static String pythonUrlEncode(Map<String, String> values) {
    String encode(String value) =>
        Uri.encodeComponent(value).replaceAllMapped(RegExp(r"[!'()]"), (match) {
          return '%${match[0]!.codeUnitAt(0).toRadixString(16).toUpperCase()}';
        });
    return values.entries
        .map((entry) => '${encode(entry.key)}=${encode(entry.value)}')
        .join('&');
  }

  // ------------------------------------------------------------ 哈希与分支

  static int getIv(int iv, List<int> data) {
    var value = _u32(iv);
    for (var index = 0; index < data.length; index++) {
      if ((index & 1) == 0) {
        value = _u32((value >>> 4) ^ value ^ (value << 6) ^ data[index]);
      } else {
        value = _u32(~((value >>> 7) ^ value ^ (data[index] | (value << 12))));
      }
    }
    return _u32(value);
  }

  static int sumMd5(List<int> data) {
    var check = 0x20220420;
    for (var index = 0; index < 12; index++) {
      final temp = (index & 1) == 0
          ? (check >>> 3) ^ check
          : (check >>> 5) ^ check;
      check = (index & 1) == 0
          ? data[index] ^ (check << 7)
          : data[index] | (check << 11);
      if ((index & 1) != 0) check = ~check;
      check = _u32(check ^ temp);
    }
    return _u32((check | 4) ^ 0x1000000);
  }

  static Uint8List _md5V3Step(
    int kind,
    int a,
    int b,
    int c,
    int d,
    int m,
    int shift,
    int constant,
  ) {
    final int f;
    switch (kind) {
      case 0:
        f = (b & c) | (~b & d);
      case 1:
        f = (b & d) | (c & ~d);
      case 2:
        f = b ^ c ^ d;
      default:
        f = c ^ (b | ~d);
    }
    return _le32(_u32(b + _rol32(_u32(a + f + m + constant), shift)));
  }

  static Uint8List md5SumV3(
    Uint8List message,
    int countV2,
    Uint8List orders,
    int countV1,
  ) {
    final sv = _branch2Sv.map((value) => _ror32(value, countV1)).toList();
    final start = [
      _ror32(0x79e0f2fb, countV2),
      _ror32(0xc8b52570, countV2),
      _ror32(0xebc2f8cd, countV2),
      _ror32(0x7c104d93, countV2),
    ];
    final endCount = (countV2 + 6) & 255;
    final end = [
      _ror32(0x19be4866, endCount),
      _ror32(0xe85986b4, endCount),
      _ror32(0xe19b326e, endCount),
      _ror32(0x71d1d7d4, endCount),
    ];
    final m = <int>[
      for (var index = 0; index < 16; index++)
        _readUint32Le(message, index * 4),
    ];
    var a = start[0], b = start[1], c = start[2], d = start[3];

    void run(int kind, List<int> shifts, int offset) {
      for (var index = 0; index < 16; index++) {
        final phase = index & 3;
        final word = m[orders[offset + index]];
        final next = switch (phase) {
          0 => _readUint32Le(
            _md5V3Step(
              kind,
              a,
              b,
              c,
              d,
              word,
              shifts[index],
              sv[offset + index],
            ),
            0,
          ),
          1 => _readUint32Le(
            _md5V3Step(
              kind,
              d,
              a,
              b,
              c,
              word,
              shifts[index],
              sv[offset + index],
            ),
            0,
          ),
          2 => _readUint32Le(
            _md5V3Step(
              kind,
              c,
              d,
              a,
              b,
              word,
              shifts[index],
              sv[offset + index],
            ),
            0,
          ),
          _ => _readUint32Le(
            _md5V3Step(
              kind,
              b,
              c,
              d,
              a,
              word,
              shifts[index],
              sv[offset + index],
            ),
            0,
          ),
        };
        switch (phase) {
          case 0:
            a = next;
          case 1:
            d = next;
          case 2:
            c = next;
          default:
            b = next;
        }
      }
    }

    run(0, const [
      7,
      12,
      17,
      22,
      7,
      12,
      17,
      22,
      7,
      12,
      17,
      22,
      7,
      12,
      17,
      22,
    ], 0);
    run(1, const [5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20], 16);
    run(2, const [
      4,
      11,
      16,
      23,
      4,
      11,
      16,
      23,
      4,
      11,
      16,
      23,
      4,
      11,
      16,
      23,
    ], 32);
    run(3, const [
      6,
      10,
      15,
      21,
      6,
      10,
      15,
      21,
      6,
      10,
      15,
      21,
      6,
      10,
      15,
      21,
    ], 48);

    final ret = Uint8List(16);
    _writeUint32Le(ret, 0, (start[0] + a) ^ end[0]);
    _writeUint32Le(ret, 4, (start[1] + b) ^ end[1]);
    _writeUint32Le(ret, 8, (start[2] + c) ^ end[2]);
    _writeUint32Le(ret, 12, (start[3] + d) ^ end[3]);
    return _concat([ret, _le32(sumMd5(ret))]);
  }

  static Uint8List branch2F13(
    int iv,
    Uint8List querySm3,
    Uint8List bodyMd5,
    Uint8List tsBytes,
    int khronos,
  ) {
    final v = (iv & 13) * 86;
    final ivV0 = ((v >>> 15) & 255) + ((v >>> 8) & 255);
    const n1List = [0x8980f29b, 0xeb549c7f, 0xb08726db, 0xd40cb5e6, 0xe8f559e4];
    final n1 = n1List[ivV0];
    final countV1 = (n1 + khronos + 1) & 255;
    final countV2 = _u32(n1 + khronos);
    final shift = (countV2 + 5) & 7;
    const seed = [0x84, 0x96, 0x77, 0x9d, 0xd4, 0x15, 0x0b, 0xf8];
    final pad = Uint8List.fromList([
      for (final value in seed) ((value | (value << 8)) >> shift) & 255,
    ]);
    final input = _concat([
      querySm3,
      bodyMd5,
      tsBytes,
      pad,
      const [0xa0, 0x01, 0x00, 0x00],
    ]);
    return md5SumV3(
      input,
      countV2,
      Uint8List.sublistView(_branch2Orders, ivV0 << 6, (ivV0 + 1) << 6),
      countV1,
    );
  }

  /// 判定签名的 branch：1 不可用，需抖动 `_rticket` 重新生成。
  static int branchOf(String url, List<int> body, int khronos) {
    final bodyMd5 = body.isEmpty ? Uint8List(16) : _md5(body);
    final query = url.substring(url.indexOf('?') + 1);
    final querySm3 = _sm3(utf8.encode(query));
    final iv = getIv(
      getIv(getIv(0x20230928, querySm3), bodyMd5),
      _le32(khronos),
    );
    final low = iv & 15;
    return low - ((low * 171) >> 9) * 3;
  }

  static Uint8List hashF13(
    Uint8List querySm3,
    Uint8List bodyMd5,
    Uint8List tsBytes,
    int khronos,
  ) {
    final iv = getIv(getIv(getIv(0x20230928, querySm3), bodyMd5), tsBytes);
    final low = iv & 15;
    final ivV0 = (low * 171) >> 9;
    final branch = low - ivV0 * 3;
    if (branch == 2) {
      return branch2F13(iv, querySm3, bodyMd5, tsBytes, khronos);
    }
    if (branch != 0) {
      final joined = _concat([querySm3, bodyMd5]);
      return _concat([
        Uint8List.sublistView(querySm3, 0, 16),
        bodyMd5,
        _le32(sumMd5(joined)),
      ]);
    }
    const ivV1List = [
      0xc4a78580,
      0xb3c0fd39,
      0xc58c5686,
      0xc9aa3ba7,
      0xf5a7adf2,
      0x963c2ed1,
    ];
    final ivV1 = ivV1List[ivV0];
    final countV1 = (ivV1 + khronos + 1) & 255;
    final countV2 = _u32(ivV1 + khronos);
    final tt = _tt02.map((value) => _ror32(value, countV1)).toList();
    final n0 = (countV2 + 2) & 7;
    const seed = [0xfa, 0x45, 0x61, 0xd7];
    final pad = Uint8List.fromList([
      for (final value in seed) ((value | (value << 8)) >> n0) & 255,
    ]);
    final data = _concat([
      querySm3,
      bodyMd5,
      tsBytes,
      pad,
      const [0, 0, 0, 0, 0, 0, 0x01, 0xa0],
    ]);
    final di = <int>[
      for (var index = 0; index < data.length; index += 4)
        _readUint32Be(data, index),
    ];
    var di0 = di[0];
    for (var index = 0; index < 112; index++) {
      final di1 = di[index + 1];
      final di14 = di[index + 14];
      final r1 = _rol32(di1, 14) ^ _rol32(di1, 25) ^ (di1 >>> 3);
      final r2 = _rol32(di14, 13) ^ _rol32(di14, 15) ^ (di14 >>> 10);
      di.add(_u32(di0 + di[index + 9] + r1 + r2));
      di0 = di1;
    }
    final init = [
      _ror32(0x7aba4fc8, countV2 & 31),
      _ror32(0x67166507, countV2 & 31),
      _ror32(0x6403fa00, countV2 & 31),
      _ror32(0x340f512f, countV2 & 31),
      _ror32(984304912, countV2 & 31),
      _ror32(3005047866, countV2 & 31),
      _ror32(2874125293, countV2 & 31),
      _ror32(2152413264, countV2 & 31),
    ];
    const chosen = <List<int>>[
      [101, 5, 7, 6, 3, 2, 1, 0, 5, 4, 3],
      [96, 0, 6, 7, 5, 3, 2, 1, 5, 4, 4],
      [96, 7, 6, 2, 1, 4, 0, 5, 4, 3, 5],
      [99, 3, 6, 2, 4, 5, 1, 0, 0, 7, 6],
      [96, 0, 5, 6, 7, 3, 1, 2, 5, 4, 4],
      [100, 2, 0, 3, 5, 4, 6, 7, 2, 1, 5],
    ];
    final c = chosen[ivV0];
    final d = List<int>.from(init);
    for (var index = 0; index < c[0]; index++) {
      final base = ivV1 + index;
      final n0v = di[base & 127];
      final n1 = ((d[c[3]] ^ d[c[4]]) & d[c[1]]) ^ d[c[3]];
      final n2 = _rol32(d[c[1]], 26) ^ _rol32(d[c[1]], 21) ^ _rol32(d[c[1]], 7);
      final n4 = _u32(n0v + n1 + n2 + tt[base & 63] + d[c[5]]);
      final n5 =
          _rol32(d[c[2]], 30) ^ _rol32(d[c[2]], 19) ^ _rol32(d[c[2]], 10);
      final n6 = (d[c[2]] & d[c[6]]) | ((d[c[2]] | d[c[6]]) & d[c[7]]);
      final n7 = _u32(n5 + n6);
      final old = d[c[9]];
      d.insert(0, d.removeLast());
      d[c[10]] = _u32(n7 + n4);
      d[c[8]] = _u32(old + n4);
    }
    final ret = Uint8List(32);
    for (var index = 0; index < 8; index++) {
      _writeUint32Be(ret, index * 4, d[index] + init[index]);
    }
    final folded = _xorBytes(
      Uint8List.sublistView(ret, 0, 16),
      Uint8List.sublistView(ret, 16),
    );
    ret.setRange(0, 16, folded);
    return _concat([
      Uint8List.sublistView(ret, 0, 16),
      _le32(sumMd5(Uint8List.sublistView(ret, 0, 16))),
    ]);
  }

  // ------------------------------------------------------------------ Gorgon

  static Uint8List _rc4(List<int> data, List<int> key) {
    final s = List<int>.generate(256, (index) => index);
    var j = 0;
    for (var index = 0; index < 256; index++) {
      j = (j + s[index] + key[index % key.length]) & 255;
      // 参考实现只覆盖 s[i]，不做交换；服务端按同样变体校验。
      s[index] = s[j];
    }
    var i = 0;
    j = 0;
    final output = Uint8List(data.length);
    for (var offset = 0; offset < data.length; offset++) {
      i = (i + 1) & 255;
      final x = s[i];
      j = (j + x) & 255;
      final y = s[j];
      s[i] = y;
      output[offset] = data[offset] ^ s[(y + y) & 255];
    }
    return output;
  }

  static int _reverseBits(int value) {
    var result = 0;
    for (var index = 0; index < 8; index++) {
      result = (result << 1) | ((value >> index) & 1);
    }
    return result & 0xff;
  }

  static String xGorgon(
    String query,
    List<int> body,
    int timestamp,
    int random,
  ) {
    final seed = _concat([
      Uint8List.sublistView(_md5(utf8.encode(query)), 0, 4),
      body.isEmpty ? Uint8List(4) : Uint8List.sublistView(_md5(body), 0, 4),
      Uint8List(4),
      _le32(67503104),
      _be32(timestamp),
    ]);
    final key = [
      0x4a,
      0x40,
      0x16,
      (random >> 8) & 255,
      0x47,
      0x6c,
      0x01,
      random & 255,
    ];
    final output = _rc4(seed, key);
    for (var index = 0; index < output.length; index++) {
      final value = ((output[index] >> 4) | (output[index] << 4)) & 255;
      final next = index + 1 < output.length ? output[index + 1] : output[0];
      output[index] = (~(_reverseBits((next ^ value) & 255) ^ 20)) & 255;
    }
    return _hex([
      0x84,
      0x04,
      random & 255,
      (random >> 8) & 255,
      0x40,
      0x01,
      ...output,
    ]);
  }

  // ------------------------------------------------------------------ 分块加密

  static Uint8List xmxor(List<int> data, List<int> key) {
    final encoded = Uint8List(data.length);
    for (var index = 0; index < data.length; index++) {
      final at = (index * 4) & 28;
      final d0 = key[at];
      final d1 = key[at + 1];
      var d2 = ((((data[index] << 4) | (data[index] >>> 4)) & 255) + d0);
      d2 = (~d2) ^ d1;
      d2 = (((d2 & 255) << 3) | ((d2 & 255) >>> 5)) & 255;
      d2 = (d2 + d1) & 255;
      d2 = (d2 ^ d0) & 255;
      encoded[data.length - index - 1] = (~d2) & 255;
    }
    var last = encoded[encoded.length - 1] ^ encoded[encoded.length - 2];
    final first = encoded[0];
    encoded[0] = (~last + first) & 255;
    encoded[1] =
        ((encoded[0] ^ encoded[encoded.length - 1] ^ 254) + encoded[1]) & 255;
    encoded[2] =
        (encoded[2] +
            ((last - first) ^
                (((encoded[1] << 3) | (encoded[1] >>> 5)) & 255) ^
                2)) &
        255;
    for (var index = 0; index < encoded.length - 4; index++) {
      final temp =
          ((((encoded[index + 2] << 3) | (encoded[index + 2] >>> 5)) & 255) ^
          encoded[index + 1] ^
          (index + 3));
      encoded[index + 3] = (~temp + encoded[index + 3]) & 255;
    }
    encoded[encoded.length - 1] ^= encoded[encoded.length - 2];
    var sum = 0;
    for (var index = 0; index < encoded.length - 1; index++) {
      sum += encoded[index + 1];
    }
    encoded[0] = ((encoded[0] ^ encoded[1]) + sum) & 255;
    return encoded;
  }

  static List<Object> keyHash(List<int> signKey, int random) {
    final input = _concat([signKey, _le32(random), signKey]);
    final hash = _sm3(input);
    final d1 = (random >> 16) & 255;
    var d2 = ((d1 << 11) | (random >>> 24)) ^ (d1 >> 5) ^ d1;
    d2 = (~d2) & 0xffffffff;
    return [hash, _le32(d2)];
  }

  // ------------------------------------------------------------------ Helios

  static String helios(int khronos, int random) {
    final digest = _md5(_concat([_le32(random), utf8.encode('8662')]));
    final ascii = Uint8List.fromList(utf8.encode(_hex(digest)));
    final words = <int>[
      for (var index = 0; index < 4; index++) _readUint64Le(ascii, index * 8),
    ];
    final table = <int>[words[0]];
    var b0 = words[0];
    var b8 = words[1];
    words.removeRange(0, 2);
    for (var index = 0; index < 34; index++) {
      var x8 = _ror64(b8, 8) + b0;
      x8 ^= index;
      words.add(x8);
      x8 ^= _ror64(b0, 61);
      table.add(x8);
      b0 = x8;
      b8 = words.removeAt(0);
    }
    final text = utf8.encode('$khronos-1588093228-8662');
    final length =
        ((text.length + 1) ~/ 16 + ((text.length + 1) % 16 == 0 ? 0 : 1)) * 16;
    final pad = Uint8List(length)
      ..fillRange(0, length, 16 - (text.length % 16));
    pad.setRange(0, text.length, text);
    final output = BytesBuilder(copy: false);
    for (var at = 0; at < pad.length; at += 16) {
      var a = _readUint64Le(pad, at);
      var b = _readUint64Le(pad, at + 8);
      for (var index = 0; index < 34; index++) {
        b = table[index] ^ (a + _ror64(b, 8));
        a = b ^ _ror64(a, 61);
      }
      final block = Uint8List(16);
      _writeUint64Le(block, 0, a);
      _writeUint64Le(block, 8, b);
      output.add(block);
    }
    return base64.encode(_concat([_le32(random), output.takeBytes()]));
  }

  // ------------------------------------------------------------------ Medusa

  static Uint8List _varint(int value) {
    var current = value;
    final output = <int>[];
    while (current > 127) {
      output.add((current & 127) | 128);
      current >>= 7;
    }
    output.add(current);
    return Uint8List.fromList(output);
  }

  static int _zigzag(int value) => value < 0 ? -value * 2 - 1 : value * 2;

  static Uint8List _protoField(
    int tag,
    Object? value, [
    String type = 'string',
  ]) {
    if (value == null || value == '') return Uint8List(0);
    if (type == 'bytes' || type == 'string' || type == 'message') {
      final Uint8List body;
      if (type == 'bytes') {
        body = Uint8List.fromList(value as List<int>);
      } else if (type == 'message') {
        body = Uint8List.fromList(value as List<int>);
      } else {
        body = Uint8List.fromList(utf8.encode(value as String));
      }
      return _concat([_varint((tag << 3) | 2), _varint(body.length), body]);
    }
    if (type == 'float') {
      final data = ByteData(4)
        ..setFloat32(0, (value as num).toDouble(), Endian.little);
      return _concat([_varint((tag << 3) | 5), data.buffer.asUint8List()]);
    }
    final number = type == 'sint' ? _zigzag(value as int) : value as int;
    return _concat([_varint(tag << 3), _varint(number)]);
  }

  static Uint8List _proto(List<Object> fields) {
    final parts = <List<int>>[];
    for (var index = 0; index < fields.length; index += 3) {
      parts.add(
        _protoField(
          fields[index] as int,
          fields[index + 1],
          fields[index + 2] as String,
        ),
      );
    }
    return _concat(parts);
  }

  static Uint8List deviceProto(
    String deviceId,
    String processNonce,
    int processStarted,
  ) => _proto([
    1, 1, 'sint', //
    2, 2, 'sint',
    3, '8662', 'string',
    4, deviceId, 'string',
    5, processNonce, 'string',
    6, '!noperm!', 'string',
    7, -888888, 'sint',
    8, -888888, 'sint',
    9, 3, 'sint',
    10, -888888, 'sint',
    11, '!notset!', 'string',
    12, 'Asia/Shanghai,8', 'string',
    13, 'zh_CN', 'string',
    14, 4, 'sint',
    16, 0.0, 'float',
    17, 0.0, 'float',
    18, 0.0, 'float',
    19, 0.0, 'float',
    20, 0.0, 'float',
    21, 0.0, 'float',
    22, '16', 'string',
    23, 41, 'sint',
    24, 36, 'sint',
    25, processStarted, 'sint',
    26, processStarted, 'sint',
    27, processStarted, 'sint',
    28, processStarted, 'sint',
    29, -1, 'sint',
    30, '25053RT47C', 'string',
    31, 'Redmi', 'string',
    32, '25053RT47C', 'string',
    33, '25053RT47C', 'string',
    34, 'Xiaomi', 'string',
    35, 'Redmi', 'string',
    36, 'Redmi', 'string',
    38, 31, 'sint',
  ]);

  /// 新版签名头 `X-Medusa`。
  ///
  /// [nextDouble] 依次消耗 5 个随机数：消息随机、环境启动号、进程号、
  /// 主随机数与加密随机数；调用方必须按该顺序提供。
  static String buildMedusa({
    required String url,
    required List<int> body,
    required int khronos,
    required String deviceId,
    required String versionName,
    required int nowMs,
    required String processNonce,
    required int processStarted,
    required double Function() nextDouble,
  }) {
    final bodyMd5 = body.isEmpty ? Uint8List(16) : _md5(body);
    final query = url.substring(url.indexOf('?') + 1);
    final querySm3 = _sm3(utf8.encode(query));
    final ts = _le32(khronos);
    final queryBodyTs = hashF13(querySm3, bodyMd5, ts, khronos);
    final nested = _proto([
      1,
      111,
      'sint',
      2,
      10,
      'sint',
      3,
      694367,
      'sint',
      5,
      586952199,
      'sint',
    ]);
    final messageRand = (nextDouble() * 0x100000000).floor();
    final envLaunch = (nextDouble() * 21).floor() + 100;
    final envPid = (nextDouble() * 2000).floor() + 10001;
    final env = _proto([
      1, envLaunch, 'sint', //
      2, 146331399, 'sint',
      3, 146331396, 'sint',
      5, 7, 'sint',
      6, 'v04.06.04.03-bugfix', 'string',
      7, envPid, 'sint',
      12, deviceProto(deviceId, processNonce, processStarted), 'message',
      13,
      _proto([1, nowMs ~/ 1000, 'sint', 2, -2, 'sint', 4, 200, 'sint']),
      'message',
      14, versionName, 'string',
    ]);
    final queryHash = _sm3(
      _concat([utf8.encode(query), bodyMd5, utf8.encode('none')]),
    );
    final message = _proto([
      1,
      const [
        0xf7,
        0xe8,
        0x5f,
        0xfa,
        0xd7,
        0xd7,
        0xdc,
        0x3b,
        0xd6,
        0x2a,
        0xc8,
        0x70,
        0x57,
        0xcf,
        0x61,
        0x18,
      ],
      'bytes',
      2,
      3,
      'sint',
      3,
      messageRand,
      'sint',
      4,
      '8662',
      'string',
      5,
      deviceId,
      'string',
      6,
      '1588093228',
      'string',
      7,
      versionName,
      'string',
      8,
      'v04.06.04-ml-android',
      'string',
      9,
      67503104,
      'sint',
      10,
      const [0x40, 0x01, 0, 0, 0, 0, 0, 0],
      'bytes',
      12,
      khronos,
      'sint',
      13,
      queryBodyTs,
      'bytes',
      14,
      Uint8List.sublistView(querySm3, 0, 6),
      'bytes',
      15,
      nested,
      'message',
      16,
      processNonce,
      'string',
      17,
      khronos,
      'sint',
      19,
      queryHash,
      'bytes',
      20,
      'none',
      'string',
      21,
      312,
      'sint',
      23,
      env,
      'message',
      24,
      '{"cmr":16777216,"cmr2":16777216,"un_h":1879194040,"vpn":0,"kd":0,'
          '"fkd":3672518972,"pd":-1872573247,"dyn":"","do":0,"tk":true}',
      'string',
    ]);
    final random = (nextDouble() * 0x100000000).floor();
    final hashPair = keyHash(const [
      0x8e, 0xbd, 0xfa, 0x38, 0x06, 0xec, 0xc5, 0xce, //
      0xe7, 0x94, 0x23, 0xe6, 0x02, 0x9e, 0xd8, 0x25,
      0x40, 0xbc, 0x22, 0x18, 0xbb, 0x7e, 0xae, 0xf7,
      0x1c, 0xb6, 0x91, 0xf7, 0xaa, 0x8a, 0xa2, 0xf5,
    ], random);
    final hash = hashPair[0] as Uint8List;
    final seed = hashPair[1] as Uint8List;
    var transformed = xmxor(message, hash);
    transformed = Uint8List.fromList(
      _concat([
        const [0x40, 0x01, 0, 0, 0, 0, 0, 0],
        transformed,
      ]).reversed.toList(),
    );
    for (var index = 0; index < transformed.length; index++) {
      transformed[index] ^= seed[(~index) & 3];
    }
    final check =
        ((querySm3[0] & 63) << 14) | 0x18000001 | ((queryBodyTs[0] & 63) << 8);
    final xmRand = (nextDouble() * 0x100000000).floor();
    final packed = _concat([
      const [0x35],
      _le32(xmRand),
      _le32(check),
      transformed,
      [((random >> 16) & 255), ((random >> 24) & 255)],
    ]);
    final encrypted =
        HongguoMediaAesV3(const [
          0xf1, 0x59, 0x33, 0x76, 0x76, 0x6e, 0xa9, 0x8d, //
          0x34, 0xf3, 0x1b, 0x05, 0x7a, 0x9d, 0x5b, 0xe4,
        ], khronos).encrypt(packed, const [
          0x1f, 0xe1, 0x09, 0xa4, 0x12, 0x52, 0x83, 0xf4, //
          0x18, 0xde, 0x9e, 0x05, 0x1a, 0x96, 0x9e, 0x12,
        ]);
    const version = [
      0x03, 0x00, 0x00, 0x00, 0xf7, 0xe8, 0x5f, 0xfa, 0xd7, 0xd7, //
      0xdc, 0x3b, 0xd6, 0x2a, 0xc8, 0x70, 0x57, 0xcf, 0x61, 0x18,
    ];
    final prefix = Uint8List(20);
    for (var index = 0; index < 20; index += 4) {
      final value = ByteData.sublistView(
        Uint8List.fromList(version),
        index,
        index + 4,
      ).getUint32(0, Endian.little);
      ByteData.sublistView(
        prefix,
        index,
        index + 4,
      ).setUint32(0, _u32(value ^ khronos), Endian.little);
    }
    return base64.encode(
      _concat([
        prefix,
        [random & 255, (random >> 8) & 255, 0, 1],
        encrypted,
      ]),
    );
  }

  // -------------------------------------------------------------- 密钥与解密

  /// `spade_a` → 32 位 hex CENC 密钥。
  static String deriveContentKey(String value) {
    final normalized = value.trim().replaceAll('-', '+').replaceAll('_', '/');
    final Uint8List raw;
    try {
      raw = base64.decode(base64.normalize(normalized));
    } on FormatException {
      throw const FormatException('spade_a 不是有效 base64');
    }
    if (raw.length < 3) throw const FormatException('spade_a 长度不足');
    var length = raw.length - (raw[0] ^ raw[1] ^ raw[2]) + 47;
    if (length > raw.length - 1) length = raw.length - 1;
    if (length < 33) throw const FormatException('spade_a 密钥长度无效');
    final work = Uint8List.fromList(raw.sublist(1, 1 + length));
    var a = 85;
    var b = 246;
    for (var index = 0; index < length; index++) {
      final old = work[index];
      final previous = (index & 1) != 0 ? a : b;
      if ((index & 1) != 0) {
        a = old;
      } else {
        b = old;
      }
      work[index] = (-21 - _popCount(index) + (previous ^ old)) & 255;
    }
    final key = String.fromCharCodes(work.sublist(1, 33));
    if (!RegExp(r'^[0-9a-fA-F]{32}$').hasMatch(key)) {
      throw const FormatException('App 视频密钥格式无效');
    }
    return key.toLowerCase();
  }

  /// `spade` 加密的片源地址 → 明文 URL。
  static String decryptSpadeUrl(String value, List<int> seed) {
    final encoded = value.trim();
    if (encoded.isEmpty) return '';
    final Uint8List raw;
    try {
      raw = base64.decode(base64.normalize(encoded));
    } on FormatException {
      throw const FormatException('spade URL 不是有效 base64');
    }
    if (raw.length < 5) throw const FormatException('spade URL 密文过短');
    if (raw[0] != 0xa8 || raw[2] != 0x01 || raw[3] != 0x00) {
      throw const FormatException('spade URL 头部格式错误');
    }
    final cipherLength = ((raw.length - 4) ~/ 16) * 16;
    if (cipherLength == 0) throw const FormatException('spade URL 缺少完整分组');
    const constants = [
      0x4d, 0xd4, 0xc2, 0xe6, 0xb8, 0x31, 0x62, 0x09, //
      0x0e, 0x52, 0xb3, 0xc7, 0xa6, 0x73, 0x3b, 0xa4,
      0x1c, 0xb2, 0x46, 0x2b, 0x82, 0x9a, 0xb5, 0x8a,
      0x19, 0x6b, 0x39, 0xdb, 0x57, 0x17, 0x75, 0x24,
      0xf4, 0x9b, 0xaf, 0x7f, 0x08, 0xe8, 0xd6, 0x8d,
      0x26, 0xa7, 0x2e, 0x37, 0xc1, 0xa9, 0x5a, 0x2f,
      0x1f, 0x05, 0xa5, 0x18, 0x92, 0xae, 0xf2, 0x94,
      0x97, 0x32, 0xb6, 0x2a, 0x38, 0xaa, 0xdd, 0x58,
    ];
    final h1 = crypto.sha512.convert(seed).bytes;
    final h2 = crypto.sha512.convert([...h1, ...constants]).bytes;
    final plaintext = _aesCbcDecrypt(
      Uint8List.fromList(h2.sublist(0, 16)),
      Uint8List.fromList(h2.sublist(16, 32)),
      Uint8List.sublistView(raw, 4, 4 + cipherLength),
    );
    var end = plaintext.length;
    if (end > 0) {
      final padding = plaintext[end - 1];
      if (padding >= 1 && padding <= 16 && padding <= end) end -= padding;
    }
    while (end > 0 && plaintext[end - 1] == 0) {
      end--;
    }
    return utf8.decode(Uint8List.sublistView(plaintext, 0, end));
  }

  static Uint8List _aesCbcDecrypt(Uint8List key, Uint8List iv, Uint8List data) {
    final encrypter = encrypt.Encrypter(
      encrypt.AES(encrypt.Key(key), mode: encrypt.AESMode.cbc, padding: null),
    );
    return Uint8List.fromList(
      encrypter.decryptBytes(encrypt.Encrypted(data), iv: encrypt.IV(iv)),
    );
  }
}

/// `AesV3`：Medusa 载荷使用的自定义 AES-128-CBC 变体。
class HongguoMediaAesV3 {
  HongguoMediaAesV3(List<int> key, int khronos) {
    wordSize = khronos & 3;
    box = Uint8List.sublistView(
      HongguoMediaCodec._sbox,
      wordSize * 256,
      (wordSize + 1) * 256,
    );
    con2 = const [
      [1, 0, 2, 3],
      [2, 0, 3, 1],
      [0, 1, 3, 2],
      [1, 0, 2, 3],
    ][wordSize];
    order = const [
      [0, 9, 14, 11, 4, 13, 2, 7, 8, 1, 6, 15, 12, 5, 10, 3],
      [0, 9, 14, 15, 4, 13, 2, 7, 8, 1, 6, 3, 12, 5, 10, 11],
      [0, 9, 14, 7, 4, 13, 2, 11, 8, 1, 6, 3, 12, 5, 10, 15],
      [0, 9, 14, 11, 4, 13, 2, 7, 8, 1, 6, 15, 12, 5, 10, 3],
    ][wordSize];
    init = const [0xca025ddc, 0x823dc546, 0xc9420583, 0xc298225f][wordSize];
    final initial = ByteData(16)..setUint32(0, init, Endian.little);
    for (var index = 1; index < 4; index++) {
      initial.setUint32(index * 4, init, Endian.little);
    }
    final mixed = HongguoMediaCodec._xorBytes(
      initial.buffer.asUint8List(),
      key,
    );
    final expanded = Uint8List(48);
    expanded.setRange(0, 16, mixed);
    var rounds = 8;
    for (var index = 4; index < 12; index++) {
      final at = 4 * (index - 1);
      var a = expanded[at];
      var b = expanded[at + 1];
      var c = expanded[at + 2];
      var d = expanded[at + 3];
      if ((index & 3) == 0) {
        final shifted = HongguoMediaCodec._u32(
          HongguoMediaCodec._int32(init) >> (rounds & 24),
        );
        final t = (shifted ^ box[b]) & 255;
        b = box[c];
        c = box[d];
        d = box[a];
        a = t;
      }
      rounds += 2;
      expanded[at + 4] = a ^ expanded[at - 12];
      expanded[at + 5] = b ^ expanded[at - 11];
      expanded[at + 6] = c ^ expanded[at - 10];
      expanded[at + 7] = d ^ expanded[at - 9];
    }
    keys = [
      for (var index = 0; index < 12; index++)
        Uint8List.fromList(expanded.sublist(index * 4, index * 4 + 4)),
    ];
  }

  late final int wordSize;
  late final Uint8List box;
  late final List<int> con2;
  late final List<int> order;
  late final int init;
  late final List<Uint8List> keys;

  void _add(List<List<int>> rows, List<Uint8List> key) {
    for (var row = 0; row < 4; row++) {
      for (var column = 0; column < 4; column++) {
        rows[row][column] ^= key[row][column];
      }
    }
  }

  void _addCon(List<List<int>> rows, List<Uint8List> key) {
    for (var row = 0; row < 4; row++) {
      for (var column = 0; column < 4; column++) {
        rows[row][column] ^= key[row][con2[column]];
      }
    }
  }

  void _sub(List<List<int>> rows) {
    for (var row = 0; row < 4; row++) {
      for (var column = 0; column < 4; column++) {
        rows[row][column] = box[rows[row][column]];
      }
    }
    final old = rows.map((row) => List<int>.from(row)).toList();
    for (var row = 0; row < 4; row++) {
      rows[row] = old[con2[row]];
    }
  }

  void _shift(List<List<int>> rows) {
    final flat = <int>[for (final row in rows) ...row];
    for (var index = 0; index < 16; index++) {
      rows[index ~/ 4][index % 4] = flat[order[index]];
    }
  }

  void _shiftCon(List<List<int>> rows) {
    final old = rows.map((row) => List<int>.from(row)).toList();
    for (var row = 0; row < 4; row++) {
      rows[row] = [for (final index in con2) old[row][index]];
    }
  }

  void _aesMix(List<List<int>> rows) {
    int xt(int value) => ((value << 1) ^ ((value & 128) != 0 ? 0x1b : 0)) & 255;
    for (var index = 0; index < 4; index++) {
      final t =
          rows[0][index] ^ rows[1][index] ^ rows[2][index] ^ rows[3][index];
      final u = rows[0][index];
      rows[0][index] ^= t ^ xt(rows[0][index] ^ rows[1][index]);
      rows[1][index] ^= t ^ xt(rows[1][index] ^ rows[2][index]);
      rows[2][index] ^= t ^ xt(rows[2][index] ^ rows[3][index]);
      rows[3][index] ^= t ^ xt(rows[3][index] ^ u);
    }
  }

  Uint8List _block(Uint8List value) {
    final rows = [
      for (var row = 0; row < 4; row++)
        List<int>.from(value.sublist(row * 4, row * 4 + 4)),
    ];
    _addCon(rows, keys.sublist(0, 4));
    for (var round = 1; round < 3; round++) {
      _sub(rows);
      _shift(rows);
      if (round == 1) {
        _shiftCon(rows);
        _aesMix(rows);
      }
      _addCon(rows, keys.sublist(round * 4, round * 4 + 4));
    }
    _add(rows, keys.sublist(4, 8));
    return Uint8List.fromList([for (final row in rows) ...row]);
  }

  Uint8List encrypt(List<int> data, List<int> iv) {
    final source = Uint8List.fromList(data);
    final plaintext = Uint8List(32);
    for (var index = 0; index < 31; index++) {
      final at = index * 8;
      final n0 = (source[at] >> 4) & 2;
      final n1 = n0 | (source[at + 1] & 64);
      final n2 = n1 | ((source[at + 2] >> 2) & 1);
      final n3 = n2 | ((source[at + 3] << 3) & 128);
      final n4 = n3 | ((source[at + 4] >> 1) & 4);
      final n5 = n4 | ((source[at + 5] << 3) & 16);
      final n6 = n5 | ((source[at + 6] << 5) & 32);
      plaintext[index] = n6 | ((source[at + 7] >> 4) & 8);
    }
    plaintext[31] = 1;
    final blocks = <Uint8List>[];
    var previous = Uint8List.fromList(iv);
    for (var offset = 0; offset < plaintext.length; offset += 16) {
      final value = _block(
        HongguoMediaCodec._xorBytes(
          plaintext.sublist(offset, offset + 16),
          previous,
        ),
      );
      blocks.add(value);
      previous = value;
    }
    final key = Uint8List.fromList([for (final block in blocks) ...block]);
    final output = Uint8List.fromList(source);
    for (var index = 0; index < 31; index++) {
      final at = index * 8;
      final k = key[index];
      output[at] = (output[at] & 0xdf) | ((k << 4) & 32);
      output[at + 1] = (output[at + 1] & 0xbf) | (k & 64);
      output[at + 2] = (output[at + 2] & 0xfb) | ((k << 2) & 4);
      output[at + 3] = (output[at + 3] & 0xef) | ((k >> 3) & 16);
      output[at + 4] = (output[at + 4] & 0xf7) | ((k + k) & 8);
      output[at + 5] = (output[at + 5] & 0xfd) | ((k >> 3) & 2);
      output[at + 6] = (output[at + 6] & 0xfe) | ((k >> 5) & 1);
      output[at + 7] = (output[at + 7] & 0x7f) | ((k << 4) & 128);
    }
    return Uint8List.fromList([key[31], ...output]);
  }
}

/// 取流随机源：可注入，生产环境使用 `Random.secure()`。
class HongguoMediaRandom {
  HongguoMediaRandom({Random? random, Uint8List Function(int)? bytes})
    : _random = random ?? Random.secure(),
      _bytes = bytes ?? _secureBytes;

  final Random _random;
  final Uint8List Function(int) _bytes;

  double nextDouble() => _random.nextDouble();

  Uint8List bytes(int length) => _bytes(length);

  static Uint8List _secureBytes(int length) {
    final random = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(length, (_) => random.nextInt(256)),
    );
  }
}
