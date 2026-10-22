import 'package:zhenhe/app/utils/downloader/hls_download_result.dart';
import 'package:flutter_hls_parser/flutter_hls_parser.dart';
import 'package:flutter_test/flutter_test.dart';

Future<HlsMediaPlaylist> playlist(List<double> durations) async =>
    await HlsPlaylistParser.create().parseString(
          Uri.parse('https://example.com/index.m3u8'),
          '#EXTM3U\n#EXT-X-TARGETDURATION:30\n${durations.asMap().entries.map((e) => '#EXTINF:${e.value},\n${e.key}.ts').join('\n')}\n#EXT-X-ENDLIST',
        )
        as HlsMediaPlaylist;

void main() {
  test('少量缺失保持原始文件编号和时长，并标记时间戳断点', () async {
    final source = await playlist(List.generate(20, (i) => i == 2 ? 12 : 10));
    final result = HlsDownloadResult(source, [
      for (var i = 0; i < 20; i++)
        if (i != 1) i,
    ]);
    expect(result.canComplete, isTrue);
    expect(result.missingCount, 1);
    expect(
      result.localPlaylist,
      contains(
        '#EXTINF:10.0,\n0.ts\n#EXT-X-DISCONTINUITY\n#EXTINF:12.0,\n2.ts',
      ),
    );
    expect(result.localPlaylist, isNot(contains('\n1.ts\n')));
    expect(result.localPlaylist, contains('#EXT-X-TARGETDURATION:12'));
    expect(result.localPlaylist, contains('19.ts\n#EXT-X-ENDLIST'));
  });

  test('空列表、全部失败、缺失数量或时长超限均不可完成', () async {
    expect(HlsDownloadResult(await playlist([]), []).canComplete, isFalse);
    final source = await playlist(List.filled(20, 10));
    expect(HlsDownloadResult(source, []).canComplete, isFalse);
    expect(
      HlsDownloadResult(source, List.generate(18, (i) => i)).canComplete,
      isFalse,
    );
    final long = await playlist([30, ...List.filled(19, 1.0)]);
    expect(
      HlsDownloadResult(long, List.generate(19, (i) => i + 1)).canComplete,
      isFalse,
    );
    final many = await playlist(List.filled(200, 10));
    expect(
      HlsDownloadResult(many, List.generate(194, (i) => i)).canComplete,
      isFalse,
    );
  });

  test('完整下载及首尾缺失边界', () async {
    final source = await playlist(List.filled(20, 10));
    expect(
      HlsDownloadResult(source, List.generate(20, (i) => i)).missingCount,
      0,
    );
    expect(
      HlsDownloadResult(source, List.generate(19, (i) => i + 1)).canComplete,
      isTrue,
    );
    expect(
      HlsDownloadResult(source, List.generate(19, (i) => i)).canComplete,
      isTrue,
    );
  });
}
