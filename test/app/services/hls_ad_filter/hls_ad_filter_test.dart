import 'dart:io';

import 'package:zhenhe/app/services/hls_ad_filter/hls_ad_filter.dart';
import 'package:flutter_test/flutter_test.dart';

const sampleUri = 'https://media.example.test/movie/1200k/hls/media.m3u8';

String smallPlaylist({bool secondAd = false}) =>
    '''#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:10
#EXT-X-MEDIA-SEQUENCE:0
#EXTINF:10,
film7000000.ts
# ppvod-ad-injected v1
#EXT-X-DISCONTINUITY
#EXTINF:4,
https://media.example.test/ad/751808405d7000000.ts
#EXTINF:1.76,
https://media.example.test/ad/751808405d7000001.ts
#EXT-X-DISCONTINUITY
#EXTINF:10,
film7000001.ts
${secondAd ? '''# ppvod-ad-injected v1
#EXT-X-DISCONTINUITY
#EXTINF:3,
https://media.example.test/ad2/ad9000000.ts
#EXT-X-DISCONTINUITY
''' : ''}#EXTINF:10,
film7000002.ts
#EXT-X-ENDLIST
''';

void main() {
  final filter = HlsAdFilter();
  HlsAdFilterResult? apply(String text) =>
      filter.filter(text, Uri.parse(sampleUri));

  test('真实样本只移除明确注入的7片，保留全部346片正片', () {
    final original = File(
      'test/fixtures/hls_ad_filter/media.m3u8',
    ).readAsStringSync();
    final result = apply(original);
    expect(result, isNotNull);
    expect(result!.removedSegmentCount, 7);
    expect('#EXTINF:'.allMatches(result.playlist).length, 346);
    expect(result.playlist, isNot(contains('751808405d7')));
    expect(result.playlist, contains('/movie/1200k/hls/c4b979ba11d000074.ts'));
    expect(result.playlist, contains('/movie/1200k/hls/c4b979ba11d000075.ts'));
    expect(result.timeline.ranges.single.start.inMicroseconds, 301342703);
    expect(result.timeline.ranges.single.end.inMicroseconds, 327102703);
    expect(result.timeline.originalDuration.inMicroseconds, 1411810166);
    expect(result.timeline.playbackDuration.inMicroseconds, 1386050166);
    final originalUris = original
        .split('\n')
        .where(
          (s) =>
              s.endsWith('.ts') &&
              !s.startsWith('/') &&
              !s.startsWith('https://'),
        )
        .toList();
    final keptUris = result.playlist
        .split('\n')
        .where((s) => s.endsWith('.ts'))
        .map((s) => Uri.parse(s).pathSegments.last)
        .toList();
    expect(keptUris, originalUris);
    expect('#EXT-X-DISCONTINUITY'.allMatches(result.playlist).length, 1);
  });

  test('其他位置及前缀含数字的切片仍可识别，不固定广告时长数量', () {
    final result = apply(smallPlaylist())!;
    expect(result.removedSegmentCount, 2);
    expect(result.timeline.playbackDuration, const Duration(seconds: 30));
    expect(
      result.timeline.originalDuration,
      const Duration(milliseconds: 35760),
    );
  });

  test('多个完整广告按顺序移除', () {
    final result = apply(smallPlaylist(secondAd: true))!;
    expect(result.removedSegmentCount, 3);
    expect(result.timeline.ranges, hasLength(2));
    expect(result.timeline.playbackDuration, const Duration(seconds: 30));
  });

  for (final entry in <String, String Function(String)>{
    '普通断点没有注入标记': (s) => s.replaceAll('# ppvod-ad-injected v1\n', ''),
    '类似标记不能命中': (s) => s.replaceAll('injected v1', 'injected v2'),
    '广告关闭断点缺失': (s) =>
        s.replaceFirst('#EXT-X-DISCONTINUITY\n#EXTINF:10,', '#EXTINF:10,'),
    '原片编号不连续': (s) => s.replaceAll('film7000001.ts', 'film7000008.ts'),
    '广告编号不连续': (s) =>
        s.replaceAll('751808405d7000001.ts', '751808405d7000003.ts'),
    '广告与原片同目录': (s) => s.replaceAll('https://media.example.test/ad/', ''),
    '加密': (s) => s.replaceFirst(
      '#EXTINF:',
      '#EXT-X-KEY:METHOD=AES-128,URI="key"\n#EXTINF:',
    ),
    '初始化片段': (s) =>
        s.replaceFirst('#EXTINF:', '#EXT-X-MAP:URI="init.mp4"\n#EXTINF:'),
    '字节范围': (s) =>
        s.replaceFirst('#EXTINF:', '#EXT-X-BYTERANGE:100@0\n#EXTINF:'),
    '时间锚点': (s) => s.replaceFirst(
      '#EXTINF:',
      '#EXT-X-PROGRAM-DATE-TIME:2026-10-09T00:00:00Z\n#EXTINF:',
    ),
    '未知扩展': (s) => s.replaceFirst('#EXTINF:', '#EXT-X-UNKNOWN:1\n#EXTINF:'),
    '直播': (s) => s.replaceAll('#EXT-X-ENDLIST', ''),
    '时长超过目标的四舍五入上限': (s) => s.replaceFirst('#EXTINF:10,', '#EXTINF:10.8,'),
    '无法表示的极短时长': (s) => s.replaceFirst('#EXTINF:4,', '#EXTINF:0.000000001,'),
    '无效时长': (s) => s.replaceFirst('#EXTINF:4,', '#EXTINF:NaN,'),
    '非TS': (s) => s.replaceAll('.ts', '.m4s'),
    '混入孤立URI': (s) =>
        s.replaceFirst('#EXT-X-ENDLIST', 'extra.ts\n#EXT-X-ENDLIST'),
    '后续广告不完整时整份回退': (s) => smallPlaylist(
      secondAd: true,
    ).replaceAll('film7000002.ts', 'film7000008.ts'),
  }.entries) {
    test(
      '${entry.key}保留原列表',
      () => expect(apply(entry.value(smallPlaylist())), isNull),
    );
  }
}
