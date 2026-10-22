import 'package:zhenhe/app/modules/live/utils/live_source_type.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LiveSourceType', () {
    test('识别直连点播文件', () {
      expect(
        LiveSourceType.isDirectVodUrl(
          'https://example.com/video/movie.mp4?token=abc',
        ),
        isTrue,
      );
      expect(
        LiveSourceType.isDirectVodUrl('https://example.com/live/index.m3u8'),
        isFalse,
      );
    });

    test('识别 HLS 点播结束标记', () {
      const vodPlaylist = '''
#EXTM3U
#EXT-X-TARGETDURATION:10
#EXTINF:10,
0.ts
#EXT-X-ENDLIST
''';

      expect(LiveSourceType.hlsPlaylistIsVod(vodPlaylist), isTrue);
      expect(
        LiveSourceType.hlsPlaylistIsVod('#EXTM3U\n#EXT-X-MEDIA-SEQUENCE:1'),
        isFalse,
      );
    });

    test('从主播放列表解析第一个子播放列表', () {
      const playlist = '''
#EXTM3U
#EXT-X-STREAM-INF:BANDWIDTH=800000
low/index.m3u8
''';

      final uri = LiveSourceType.firstVariantPlaylistUri(
        playlist,
        Uri.parse('https://example.com/live/master.m3u8'),
      );

      expect(uri.toString(), 'https://example.com/live/low/index.m3u8');
    });
  });
}
