import 'package:zhenhe/app/modules/live/data/live_channel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_parser_nullsafe/m3u_parser_nullsafe.dart';

void main() {
  group('LiveChannel.logoUrl', () {
    test('读取第一个有效的 HTTP 或 HTTPS tvg-logo', () {
      final channel = LiveChannel.fromM3uItems([
        _item(logo: 'invalid-logo'),
        _item(logo: ' https://example.com/cctv.png '),
      ]);

      expect(channel.logoUrl, 'https://example.com/cctv.png');
    });

    test('缺失或非法地址返回 null', () {
      expect(LiveChannel.fromM3uItems([_item()]).logoUrl, isNull);
      expect(
        LiveChannel.fromM3uItems([_item(logo: 'file:///tmp/logo.png')]).logoUrl,
        isNull,
      );
      expect(
        LiveChannel.fromM3uItems([_item(logo: 'https:///logo.png')]).logoUrl,
        isNull,
      );
    });
  });
}

M3uItem _item({String? logo}) {
  return M3uItem(
    duration: -1,
    title: 'CCTV-1',
    groupTitle: '央视频道',
    attributes: {
      'tvg-id': 'cctv1',
      'tvg-name': 'CCTV-1',
      if (logo != null) 'tvg-logo': logo,
    },
    link: 'https://example.com/live.m3u8',
  );
}
