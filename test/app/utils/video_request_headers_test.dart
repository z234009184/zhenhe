import 'dart:io';

import 'package:zhenhe/app/utils/video_request_headers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('VideoRequestHeaders', () {
    test('投屏代理始终提供移动端请求头并保留源站 Referer', () {
      final headers = VideoRequestHeaders.forCasting(
        'https://media.example.com/live/index.m3u8?token=1',
      );

      expect(headers['User-Agent'], contains('iPhone'));
      expect(headers['Referer'], 'https://media.example.com/');
    });

    test('为网络视频地址添加移动端播放请求头', () {
      final headers = VideoRequestHeaders.forUrl(
        'https://v10.baofeng10.com/video/foo/index.m3u8',
      );

      if (!Platform.isMacOS) {
        expect(headers, isEmpty);
        return;
      }

      expect(headers['User-Agent'], contains('iPhone'));
      expect(headers['Accept'], contains('mpegurl'));
      expect(headers['Accept-Language'], isNotEmpty);
      expect(headers['Referer'], 'https://v10.baofeng10.com/');
    });

    test('本地地址不添加 Referer', () {
      final headers = VideoRequestHeaders.forUrl(
        'http://localhost:8081/index.m3u8',
      );

      if (!Platform.isMacOS) {
        expect(headers, isEmpty);
        return;
      }

      expect(headers['User-Agent'], contains('iPhone'));
      expect(headers.containsKey('Referer'), isFalse);
    });

    test('非网络地址不添加请求头', () {
      expect(VideoRequestHeaders.forUrl('/tmp/index.m3u8'), isEmpty);
      expect(VideoRequestHeaders.forUrl('file:///tmp/index.m3u8'), isEmpty);
    });
  });
}
