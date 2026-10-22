import 'dart:convert';

import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_sign.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const query = 'aid=8662&app_name=novelread&_rticket=1790000000123';
  const body = '{"video_id":"7679385177390337048","content_type":1}';
  const seconds = 1790000000;
  final nonce = List<int>.generate(11, (i) => i * 7 + 3);

  test('经典 Gorgon 固定向量稳定', () {
    expect(
      HongguoSign.gorgon(rawQuery: query, body: body, seconds: seconds),
      '8404401c0000d06769d1b9fe56367022103fad22c92938b04aef',
    );
  });

  test('评论 Gorgon 使用 nonce 头部且固定向量稳定', () {
    expect(
      HongguoSign.commentGorgon(
        rawQuery: query,
        seconds: seconds,
        nonce: nonce,
      ),
      '840480ea0000b6ae2786cc47bf954efdbdafa1a2ada259e96cb4',
    );
    final other = List<int>.generate(11, (i) => i);
    expect(
      HongguoSign.commentGorgon(
        rawQuery: query,
        seconds: seconds,
        nonce: other,
      ),
      isNot(
        HongguoSign.commentGorgon(
          rawQuery: query,
          seconds: seconds,
          nonce: nonce,
        ),
      ),
    );
  });

  test('App 版 Argus 与评论版不同且结果稳定', () {
    final bodyBytes = utf8.encode(body);
    final player = HongguoSign.argus(
      rawQuery: query,
      seconds: seconds,
      nonce: nonce,
      installId: '3154969223539113',
      body: bodyBytes,
    );
    expect(
      player,
      isNot(HongguoSign.argus(rawQuery: query, seconds: seconds, nonce: nonce)),
    );
    expect(
      player,
      HongguoSign.argus(
        rawQuery: query,
        seconds: seconds,
        nonce: nonce,
        installId: '3154969223539113',
        body: bodyBytes,
      ),
    );
    expect(
      HongguoSign.ladon(
        aid: '8662',
        seconds: seconds,
        prefix: nonce.sublist(2, 6),
        playerAid: '8662',
      ),
      isNot(
        HongguoSign.ladon(
          aid: '8662',
          seconds: seconds,
          prefix: nonce.sublist(2, 6),
        ),
      ),
    );
  });

  test('Argus 与 Ladon 固定向量稳定', () {
    expect(
      HongguoSign.argus(rawQuery: query, seconds: seconds, nonce: nonce),
      'PMxhgUKIXtho/6stSub0VASKJDoVY13IeJ5USEZ0fLHWQSEVDsZOfDzjneLgfk7Utlm'
      '9s08U0M85y70FJR85Fj20JxXku+ucA98n7gVPm0gY2ZGaDJZ571dwDoOENxN+3msoepIYa'
      'ocv3yncPNFrfYYVTfbGqxmBWaR9K6UQpmEW/XNuZhBlIx8jGF2lyWfxpyRksqEl8Nx7H29N'
      'hXTC9412ZtNehMPQH4u36qWqnV5UdQ==',
    );
    expect(
      HongguoSign.ladon(
        aid: '8662',
        seconds: seconds,
        prefix: nonce.sublist(2, 6),
      ),
      'ERgfJot2fMcWryMoV2er6le2rKxoKno6b5JeyjuueR0YM1rD',
    );
  });

  test('App 版 Argus/Ladon 使用 installId 与 aid 载荷', () {
    expect(
      HongguoSign.argus(
        rawQuery: query,
        seconds: seconds,
        nonce: nonce,
        installId: '3154969223539113',
        body: utf8.encode(body),
      ),
      'PMy0UaybpXeXl0dxyI0txgwr2i8m9hF0by3R4o6y+Fqfkkzb7GqFgwGQrIzpihr58M1'
      '38CHnCyaOUI0motQTv7CBpbi429V69AVeUKQlud7knKPZ0IciwZ+npY/7iFgrCVHgRZLPIO'
      'k0fIkZfPLKvBraRAjKnei7qELBbx3xIVXb13fN0oLHoqLXHUplPEncjfz7W5jFWxDPW2z29'
      'XRp3JMvVMtEuQX3onL5JEMUXkO5tg==',
    );
    expect(
      HongguoSign.ladon(
        aid: '8662',
        seconds: seconds,
        prefix: nonce.sublist(2, 6),
        playerAid: '8662',
      ),
      'ERgfJlH+U1oQzjL64Kg+kKxzGf8=',
    );
  });

  test('SM3 标准向量', () {
    expect(
      HongguoSign.sm3([
        0x61,
        0x62,
        0x63,
      ]).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join(),
      '66c7f0f462eeedd9d1f2d46bdc10e4e24167c4875cf2f7a2297da02b8f4ba8e0',
    );
  });

  test('随机 nonce 为 11 字节且不会越界', () {
    for (var i = 0; i < 20; i++) {
      final value = HongguoSign.nonce();
      expect(value.length, 11);
      expect(value.every((byte) => byte >= 0 && byte <= 255), isTrue);
    }
  });
}
