import 'package:zhenhe/app/common/video_player/danmaku_request_url.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('buildDanmakuRequestUrl', () {
    const videoUrl = 'https://example.com/play.m3u8?token=abc&name=第1集';
    final encoded = Uri.encodeQueryComponent(videoUrl);

    test('appends to url parameter prefix', () {
      expect(
        buildDanmakuRequestUrl(
          danmakuApiUrl: 'https://api.example.com/api/?key=1&dm&url=',
          videoUrl: videoUrl,
        ),
        'https://api.example.com/api/?key=1&dm&url=$encoded',
      );
    });

    test('adds url parameter after existing query', () {
      expect(
        buildDanmakuRequestUrl(
          danmakuApiUrl: 'https://api.example.com/api/?key=1&dm',
          videoUrl: videoUrl,
        ),
        'https://api.example.com/api/?key=1&dm&url=$encoded',
      );
    });

    test('replaces url placeholder', () {
      expect(
        buildDanmakuRequestUrl(
          danmakuApiUrl: 'https://api.example.com/api/{url}/dm',
          videoUrl: videoUrl,
        ),
        'https://api.example.com/api/$encoded/dm',
      );
    });

    test('returns null for empty api config', () {
      expect(
        buildDanmakuRequestUrl(danmakuApiUrl: '', videoUrl: videoUrl),
        isNull,
      );
    });
  });
}
