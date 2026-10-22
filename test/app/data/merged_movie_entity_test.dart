import 'package:zhenhe/app/data/merged_movie_entity.dart';
import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MergedMovieEntity display helpers', () {
    test('选择主源时每个来源的剧集只解析一次且下一次选择会读取新数据', () {
      final sources = List.generate(40, (index) {
        return _CountingSource()
          ..sourceName = '$index'
          ..vodPlayUrl = List.generate(
            index + 1,
            (episode) => '$episode\$url',
          ).join('#');
      });
      final merged = MergedMovieEntity()..sources = List.of(sources);
      merged.selectPrimarySource();
      expect(merged.primarySource, sources.last);
      expect(merged.maxEpisodes, 40);
      expect(sources.map((source) => source.reads), everyElement(1));
      sources.first.vodPlayUrl = '一\$url';
      sources.first.flag = 200;
      merged.selectPrimarySource();
      expect(merged.primarySource, sources.first);
      expect(sources.map((source) => source.reads), everyElement(2));
    });
    test('builds compact meta tags from year area class and language', () {
      final merged = MergedMovieEntity()
        ..vodYear = '2026'
        ..vodArea = '大陆'
        ..vodClass = '剧情, 悬疑'
        ..vodLang = '国语';

      expect(merged.getMetaTags(), <String>['2026', '大陆', '剧情', '悬疑']);
    });

    test('builds source summary with count episodes and source preview', () {
      final merged = MergedMovieEntity()
        ..sources = <MovieDetailEntity>[
          _buildSource('源一', 2),
          _buildSource('源二', 3),
          _buildSource('源三', 1),
        ];

      merged.selectPrimarySource();

      expect(merged.totalSources, 3);
      expect(merged.maxEpisodes, 3);
      expect(merged.getSourceSummary(), '3 个源 · 最多 3 集 · 源二·源一...');
    });

    test('detects priority source', () {
      final merged = MergedMovieEntity()
        ..sources = <MovieDetailEntity>[
          _buildSource('普通源', 1),
          _buildSource('VIP源', 1)..flag = 101,
        ];

      expect(merged.hasPrioritySource, isTrue);
    });

    test('builds match reasons from title source count and episodes', () {
      final merged = MergedMovieEntity()
        ..sources = <MovieDetailEntity>[
          _buildSource('源一', 2),
          _buildSource('源二', 4),
        ];

      merged.selectPrimarySource();

      expect(merged.getMatchReasons(keyword: '测试影片'), <String>[
        '片名完全匹配',
        '2个源',
        '集数更完整',
      ]);
    });

    test('builds match reasons from year and priority source', () {
      final merged = MergedMovieEntity()
        ..vodName = '漫长的季节'
        ..vodYear = '2023'
        ..sources = <MovieDetailEntity>[
          _buildSource('普通源', 1),
          _buildSource('高优源', 1)..flag = 120,
        ];

      expect(merged.getMatchReasons(keyword: '漫长的季节 2023'), <String>[
        '片名匹配',
        '年份匹配',
        '2个源',
        '高优先源',
      ]);
    });
  });
}

class _CountingSource extends MovieDetailEntity {
  int reads = 0;
  @override
  List<MovieEpisodeEntity> getEpisodeList() {
    reads++;
    return super.getEpisodeList();
  }
}

MovieDetailEntity _buildSource(String sourceName, int episodeCount) {
  final episodes = List<String>.generate(
    episodeCount,
    (index) => '第${index + 1}集\$https://example.com/$sourceName/$index.m3u8',
  );

  return MovieDetailEntity()
    ..vodName = '测试影片'
    ..sourceName = sourceName
    ..sourceUrl = 'https://example.com/$sourceName'
    ..vodPlayUrl = episodes.join('#');
}
