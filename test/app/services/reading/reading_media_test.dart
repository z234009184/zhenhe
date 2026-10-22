import 'dart:io';

import 'package:zhenhe/app/data/reading/reading_book.dart';
import 'package:zhenhe/app/data/reading/reading_comic.dart';
import 'package:zhenhe/app/data/reading/reading_media_source.dart';
import 'package:zhenhe/app/services/reading/reading_engine.dart';
import 'package:zhenhe/app/services/reading/reading_store.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reading_source_test.dart' show sourceFixture;

Map<String, dynamic> comicRow() {
  final definition = sourceFixture()
    ..['bookSourceType'] = 2
    ..['ruleContent'] = {'content': 'img.page@src'};
  return {
    'id': 'comic-source',
    'source_type': 'comic',
    'source_url': 'https://books.example',
    'definition': definition,
    'version': 2,
    'min_engine_version': 1,
    'enabled': true,
  };
}

void main() {
  test('媒体类型与最低引擎版本显式校验，文字来源仍不受影响', () {
    final comic = ReadingMediaSource.fromRow(comicRow());
    expect(comic.kind, ReadingMediaKind.comic);
    expect(comic.textCompatibleRules.id, 'comic-source');
    expect(
      () => ReadingMediaSource.fromRow(comicRow()..['source_type'] = 'audio'),
      throwsFormatException,
    );
    expect(
      () => ReadingMediaSource.fromRow(comicRow()..['min_engine_version'] = 99),
      throwsFormatException,
    );
    expect(
      ReadingMediaSource.fromRow(
        comicRow()..['min_engine_version'] = 2,
      ).minEngineVersion,
      2,
    );
  });

  test('漫画图片规则保留顺序并解析相对地址与分页', () async {
    final source = ReadingMediaSource.fromRow(comicRow());
    final engine = ReadingEngine(
      transport: (request, _) async {
        if (request.url.path == '/chapter') {
          return '<img class="page" src="/1.jpg"><img class="page" src="/2.jpg">';
        }
        throw StateError('不应请求其他地址');
      },
    );
    addTearDown(engine.close);
    final urls = await engine.mediaUrls(
      source.textCompatibleRules,
      const ReadingChapter(name: '第一话', url: 'https://books.example/chapter'),
      token: CancelToken(),
    );
    expect(urls, [
      'https://books.example/1.jpg',
      'https://books.example/2.jpg',
    ]);
  });

  test('漫画懒加载图片的 data-original 属性可按顺序提取', () async {
    final row = comicRow();
    final definition = Map<String, dynamic>.from(row['definition'] as Map);
    definition['ruleContent'] = {'content': '.content img@data-original'};
    row['definition'] = definition;
    final source = ReadingMediaSource.fromRow(row);
    final engine = ReadingEngine(
      transport: (request, _) async =>
          '<div class="content"><img data-original="/1.jpg">'
          '<img data-original="/2.jpg"></div>',
    );
    addTearDown(engine.close);
    final urls = await engine.mediaUrls(
      source.textCompatibleRules,
      const ReadingChapter(name: '第一话', url: 'https://books.example/chapter'),
      token: CancelToken(),
    );
    expect(urls, [
      'https://books.example/1.jpg',
      'https://books.example/2.jpg',
    ]);
  });

  test('漫画缓存、进度和清理在账号间隔离', () async {
    final root = await Directory.systemTemp.createTemp('zhenhe-comic-test-');
    addTearDown(() => root.delete(recursive: true));
    final first = await ReadingStore.open(root, 'account-a');
    final second = await ReadingStore.open(root, 'account-b');
    final urls = ['https://books.example/1.jpg'];
    await first.cacheComicPages('source', 2, 'chapter', urls);
    await first.cacheComicImage('source', 2, urls.single, [0xff, 0xd8, 0xff]);
    await first.write('comics', {
      'entries': [
        ComicEntry(
          book: const ReadingBook(
            sourceId: 'source',
            url: 'https://books.example/book',
            name: '漫画',
          ),
          position: const ComicPosition(chapterUrl: 'chapter', imageIndex: 1),
        ).toJson(),
      ],
    });
    expect(await first.comicPages('source', 2, 'chapter'), urls);
    expect(await second.comicPages('source', 2, 'chapter'), isNull);
    expect(await second.comicImage('source', 2, urls.single), isNull);
    expect(await first.comicCacheBytes(), greaterThan(0));
    await first.clearComicCache();
    expect(await first.comicCacheBytes(), 0);
    expect((await first.read('comics'))['entries'], hasLength(1));
  });
}
