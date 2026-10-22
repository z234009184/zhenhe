import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/generated/json/movie_detail_entity.g.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('mergeMovieDetailWithLatest', () {
    test('preserves history and remaps episode index by episode name', () {
      final currentEntity = MovieDetailEntity()
        ..vodId = 1
        ..vodName = '测试影片'
        ..vodPlayUrl = '第1集\$url-1#第2集\$url-2'
        ..sourceName = '测试源'
        ..sourceUrl = 'https://example.com/api.php'
        ..flag = 1
        ..jxUrl = 'https://example.com/jx'
        ..danmakuApiUrl = 'https://example.com/dm?url='
        ..vodReurl = 'https://example.com/reurl'
        ..historyTime = 123456789
        ..historyPlayIndex = 1
        ..historyPosition = 120
        ..historyDuration = 1800
        ..downloadEpisodeIndex = 1
        ..downloadStatus = 3
        ..downloadProgress = 1
        ..isShortDrama = true
        ..shortDramaSourceCode = 'source-a';

      final latestEntity = MovieDetailEntity()
        ..vodId = 1
        ..vodName = '测试影片'
        ..vodPlayUrl = '抢先看\$url-0#第1集\$url-1#第2集\$url-2#第3集\$url-3';

      final result = mergeMovieDetailWithLatest(
        currentEntity: currentEntity,
        latestEntity: latestEntity,
        currentPlayIndex: 1,
      );

      expect(result.activeEpisodeIndex, 2);
      expect(result.movieEntity.historyPlayIndex, 2);
      expect(result.movieEntity.historyPosition, 120);
      expect(result.movieEntity.historyDuration, 1800);
      expect(result.movieEntity.downloadEpisodeIndex, 2);
      expect(result.movieEntity.sourceName, '测试源');
      expect(result.movieEntity.sourceUrl, 'https://example.com/api.php');
      expect(result.movieEntity.flag, 1);
      expect(result.movieEntity.jxUrl, 'https://example.com/jx');
      expect(result.movieEntity.danmakuApiUrl, 'https://example.com/dm?url=');
      expect(result.movieEntity.vodReurl, 'https://example.com/reurl');
      expect(result.movieEntity.isShortDrama, isTrue);
      expect(result.movieEntity.shortDramaSourceCode, 'source-a');
    });

    test('reads danmaku api url from snake case and writes camel case', () {
      final entity = MovieDetailEntity.fromJson({
        'vod_id': 3,
        'danmaku_api_url': 'https://example.com/dm?url=',
      });

      expect(entity.danmakuApiUrl, 'https://example.com/dm?url=');
      expect(entity.toJson()['danmakuApiUrl'], 'https://example.com/dm?url=');
    });

    test('preserves short drama flag through json and copyWith', () {
      final entity = MovieDetailEntity()
        ..vodId = 3
        ..vodName = '测试短剧'
        ..vodPlayUrl = '第1集\$url-1'
        ..isShortDrama = true
        ..shortDramaSourceCode = 'short-source';

      final fromJson = MovieDetailEntity.fromJson(entity.toJson());

      expect(fromJson.isShortDrama, isTrue);
      expect(fromJson.shortDramaSourceCode, 'short-source');
      expect(fromJson.copyWith(vodName: '新短剧').isShortDrama, isTrue);
      expect(
        fromJson.copyWith(vodName: '新短剧').shortDramaSourceCode,
        'short-source',
      );
      expect(entity.toJson()['isShortDrama'], isTrue);
      expect(
        MovieDetailEntity.fromJson({'is_short_drama': true}).isShortDrama,
        isTrue,
      );
      expect(
        MovieDetailEntity.fromJson({
          'short_drama_source_code': 'legacy-source',
        }).shortDramaSourceCode,
        'legacy-source',
      );
    });

    test('falls back to the previous index when no episode can be matched', () {
      final currentEntity = MovieDetailEntity()
        ..vodId = 2
        ..vodPlayUrl = '上集\$old-1#下集\$old-2'
        ..historyPlayIndex = 1;

      final latestEntity = MovieDetailEntity()
        ..vodId = 2
        ..vodPlayUrl = '正片\$new-1#花絮\$new-2#彩蛋\$new-3';

      final result = mergeMovieDetailWithLatest(
        currentEntity: currentEntity,
        latestEntity: latestEntity,
        currentPlayIndex: 1,
      );

      expect(result.activeEpisodeIndex, 1);
      expect(result.movieEntity.historyPlayIndex, 1);
    });
  });
}
