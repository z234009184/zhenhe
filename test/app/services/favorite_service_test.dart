import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/data/favorite_record.dart';
import 'package:zhenhe/app/modules/favorite/controllers/favorite_controller.dart';
import 'package:zhenhe/app/data/video_source_entity.dart';
import 'package:zhenhe/app/services/favorite_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FavoriteService.buildFavoriteKey', () {
    test('uses douban id when present', () {
      final entity = MovieDetailEntity()
        ..vodName = '让子弹飞'
        ..vodYear = '2010'
        ..vodDoubanId = 3742360;

      expect(FavoriteService.buildFavoriteKey(entity), 'douban_3742360');
    });

    test('falls back to cleaned name and year when douban id is absent', () {
      final entity = MovieDetailEntity()
        ..vodName = '三体 第1季【4K】'
        ..vodYear = '2023';

      expect(FavoriteService.buildFavoriteKey(entity), 'name_三体_2023');
    });

    test('ignores zero douban id when building favorite identity', () {
      final entity = MovieDetailEntity()
        ..vodName = '解析影片'
        ..vodYear = '2026'
        ..vodDoubanId = 0;

      expect(FavoriteService.buildFavoriteDoubanId(entity), isNull);
      expect(FavoriteService.buildFavoriteKey(entity), 'name_解析影片_2026');
    });
  });

  group('FavoriteService.filterSearchableSources', () {
    test(
      'keeps enabled vip and parse sources, filters disabled and invalid sources',
      () {
        final sources = <VideoSourceEntity>[
          VideoSourceEntity()
            ..name = '正常源'
            ..url = 'https://normal.example/api.php'
            ..flag = 0,
          VideoSourceEntity()
            ..name = '已禁用源'
            ..url = 'https://disabled.example/api.php'
            ..flag = 0,
          VideoSourceEntity()
            ..name = '敏感源'
            ..url = 'https://sensitive.example/api.php'
            ..flag = 18,
          VideoSourceEntity()
            ..name = 'CDK源'
            ..url = 'https://cdk.example/api.php'
            ..flag = 101,
          VideoSourceEntity()
            ..name = 'Web源'
            ..url = 'https://web.example'
            ..flag = 200,
          VideoSourceEntity()
            ..name = '无效源'
            ..url = 'https://invalid.example/api.php'
            ..flag = -1,
        ];

        final result = FavoriteService.filterSearchableSources(
          allSources: sources,
          sourceEnabledMap: const {
            'https://normal.example/api.php': true,
            'https://disabled.example/api.php': false,
            'https://sensitive.example/api.php': true,
            'https://cdk.example/api.php': true,
            'https://web.example': true,
            'https://invalid.example/api.php': true,
          },
          sensitiveOn: false,
          isVipUser: false,
        );

        expect(result.map((source) => source.name), [
          '正常源',
          '敏感源',
          'CDK源',
          'Web源',
        ]);
      },
    );
  });

  group('FavoriteService.buildFavoriteStorageVodId', () {
    test('keeps original vod id when present', () {
      final entity = MovieDetailEntity()
        ..vodName = '三体'
        ..vodId = 123;

      expect(FavoriteService.buildFavoriteStorageVodId(entity), 123);
    });

    test(
      'generates stable storage id when vip or parse source has no vod id',
      () {
        final entity = MovieDetailEntity()
          ..vodName = '解析影片'
          ..vodYear = '2026'
          ..sourceName = 'VIP源'
          ..sourceUrl = 'https://vip.example/player'
          ..vodPlayUrl = '第1集\$https://example.com/play.html';

        final first = FavoriteService.buildFavoriteStorageVodId(entity);
        final second = FavoriteService.buildFavoriteStorageVodId(entity);

        expect(first, second);
        expect(first, greaterThanOrEqualTo(1000000000));
        expect(first, lessThan(2000000000));
      },
    );
  });

  group('FavoriteService.normalizeFavoriteRecord', () {
    test('maps database fields back to movie detail entity fields', () {
      final record = FavoriteService.normalizeFavoriteRecord({
        'vod_name': '星际穿越',
        'douban_id': 1889243,
        'preferred_source_name': '量子',
      });

      expect(record['vod_douban_id'], 1889243);
      expect(record['sourceName'], '量子');
    });

    test(
      'maps snake case source fields back to movie detail entity fields',
      () {
        final record = FavoriteService.normalizeFavoriteRecord({
          'vod_name': '星际穿越',
          'source_name': '解析源',
          'source_url': 'https://parse.example',
          'jx_url': 'https://jx.example/?url=',
          'danmaku_api_url': 'https://dm.example/?url=',
        });

        expect(record['sourceName'], '解析源');
        expect(record['sourceUrl'], 'https://parse.example');
        expect(record['jxUrl'], 'https://jx.example/?url=');
        expect(record['danmakuApiUrl'], 'https://dm.example/?url=');
      },
    );

    test('restores danmaku api url from nested source payload', () {
      final record = FavoriteService.normalizeFavoriteRecord({
        'sources': [
          {
            'sourceName': '量子',
            'sourceUrl': 'https://example.com/api.php',
            'danmaku_api_url': 'https://example.com/dm?url=',
          },
        ],
      });

      expect(record['danmakuApiUrl'], 'https://example.com/dm?url=');
    });

    test('restores playback fields from the preferred nested source', () {
      final record = FavoriteService.normalizeFavoriteRecord({
        'vod_id': 2,
        'sourceName': '首选源',
        'sourceUrl': 'https://preferred.example/api.php',
        'sources': [
          {
            'sourceName': '其他源',
            'sourceUrl': 'https://other.example/api.php',
            'vodId': 1,
            'vodPlayUrl': '第1集\$https://other.example/1.m3u8',
          },
          {
            'sourceName': '首选源',
            'sourceUrl': 'https://preferred.example/api.php',
            'vodId': 2,
            'vodPlayFrom': 'qq',
            'vodPlayNote': r'$$$',
            'vodPlayUrl':
                '第1集\$https://preferred.example/1.html#第2集\$https://preferred.example/2.html',
          },
        ],
      });
      final entity = MovieDetailEntity.fromJson(record);

      expect(entity.vodPlayFrom, 'qq');
      expect(entity.vodPlayNote, r'$$$');
      expect(entity.getEpisodeList(), hasLength(2));
      expect(
        entity.getEpisodeList().last.url,
        'https://preferred.example/2.html',
      );
    });
  });

  group('FavoriteRecord', () {
    test('classifies supported media types without treating comedy as tv', () {
      expect(
        FavoriteRecord.classify(MovieDetailEntity()..typeName = '电视剧'),
        MediaContentType.tv,
      );
      expect(
        FavoriteRecord.classify(MovieDetailEntity()..vodClass = '喜剧,爱情'),
        MediaContentType.other,
      );
      expect(
        FavoriteRecord.classify(MovieDetailEntity()..isShortDrama = true),
        MediaContentType.shortDrama,
      );
    });

    test('prefers stable favorited time over updated time', () {
      final record = FavoriteRecord.fromMap({
        'vod_name': '测试影片',
        'favorited_at': '2026-01-01T00:00:00Z',
        'updated_at': '2026-08-01T00:00:00Z',
        'content_type': 'movie',
      });

      expect(record.favoritedAt.toUtc(), DateTime.utc(2026));
      expect(record.contentType, MediaContentType.movie);
    });
  });

  group('FavoriteController derived records', () {
    FavoriteRecord record({
      required String name,
      required String year,
      required DateTime time,
      required MediaContentType type,
      int sourceId = 1,
      String episodes = '第1集\$url-1',
    }) {
      return FavoriteRecord(
        entity: MovieDetailEntity()
          ..vodId = sourceId
          ..vodName = name
          ..vodYear = year
          ..vodPlayUrl = episodes,
        favoritedAt: time,
        contentType: type,
      );
    }

    test('deduplicates sources and preserves earliest favorite time', () {
      final older = record(
        name: '三体',
        year: '2023',
        time: DateTime.utc(2026, 1),
        type: MediaContentType.tv,
      );
      final richer = record(
        name: '三体',
        year: '2023',
        time: DateTime.utc(2026, 2),
        type: MediaContentType.tv,
        sourceId: 2,
        episodes: '第1集\$url-1#第2集\$url-2',
      );

      final result = FavoriteController.deduplicateRecords([older, richer]);

      expect(result, hasLength(1));
      expect(result.single.favoritedAt, DateTime.utc(2026, 1));
      expect(result.single.entity.getEpisodeList(), hasLength(2));
    });

    test('combines query, type, state and time sorting', () {
      final records = [
        record(
          name: '动画新作',
          year: '2026',
          time: DateTime.utc(2026, 3),
          type: MediaContentType.anime,
        ),
        record(
          name: '动画旧作',
          year: '2025',
          time: DateTime.utc(2026, 1),
          type: MediaContentType.anime,
        ),
        record(
          name: '电影',
          year: '2026',
          time: DateTime.utc(2026, 2),
          type: MediaContentType.movie,
        ),
      ];

      final result = FavoriteController.filterRecords(
        records: records,
        query: '动画',
        contentType: MediaContentType.anime,
        viewFilter: FavoriteViewFilter.unwatched,
        sortOrder: FavoriteSortOrder.oldest,
        hasStarted: (_) => false,
        canContinue: (_) => false,
      );

      expect(result.map((item) => item.entity.vodName), ['动画旧作', '动画新作']);
    });
  });
}
