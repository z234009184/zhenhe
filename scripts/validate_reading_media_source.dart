import 'dart:convert';
import 'dart:io';

import 'package:zhenhe/app/data/reading/reading_media_source.dart';
import 'package:zhenhe/app/services/reading/reading_engine.dart';
import 'package:zhenhe/app/services/reading/reading_rule_exception.dart';
import 'package:zhenhe/app/services/reading/reading_store.dart';
import 'package:dio/dio.dart';

/// 两个关键词、两部作品、每部连续三话；只输出数量与状态，不保存内容。
Future<void> main(List<String> args) async {
  if (args.length != 3) {
    stderr.writeln(
      '用法：validate_reading_media_source.dart <媒体源 JSON> <关键词一> <关键词二>',
    );
    exitCode = 64;
    return;
  }
  final engine = ReadingEngine();
  final http = Dio(BaseOptions(connectTimeout: const Duration(seconds: 12)));
  var stage = '定义';
  try {
    final raw = Map<String, dynamic>.from(
      jsonDecode(await File(args[0]).readAsString()) as Map,
    );
    final source = ReadingMediaSource.fromRow(
      raw.containsKey('definition')
          ? raw
          : {
              'id': 'local-validation',
              'source_type': (raw['bookSourceType'] == 2) ? 'comic' : 'audio',
              'source_url': raw['bookSourceUrl'],
              'definition': raw,
              'version': 1,
              'min_engine_version': 1,
            },
    );
    if (source.kind != ReadingMediaKind.comic) {
      throw StateError('有声源尚需真实播放器验证');
    }
    final reports = <Map<String, Object>>[];
    final selected = <String>{};
    String? sampleImage;
    for (final keyword in args.skip(1)) {
      stage = '搜索';
      final results = await engine.search(
        source.textCompatibleRules,
        keyword,
        token: CancelToken(),
      );
      final book = results
          .where((item) => !selected.contains(item.url))
          .firstOrNull;
      if (book == null) throw StateError('没有找到另一部漫画');
      selected.add(book.url);
      stage = '详情';
      final detail = await engine.detail(
        source.textCompatibleRules,
        book,
        token: CancelToken(),
      );
      if (detail.name.isEmpty || detail.name != book.name) {
        throw StateError('详情名称与搜索结果不符');
      }
      stage = '目录';
      final chapters = await engine.chapters(
        source.textCompatibleRules,
        detail,
        token: CancelToken(),
      );
      if (chapters.length < 3 ||
          chapters.map((chapter) => chapter.url).toSet().length !=
              chapters.length) {
        throw StateError('目录不足三话或存在重复');
      }
      final counts = <int>[];
      for (final chapter in chapters.take(3)) {
        stage = '图片列表';
        final urls = await engine.mediaUrls(
          source.textCompatibleRules,
          chapter,
          token: CancelToken(),
          book: detail,
        );
        if (urls.isEmpty || urls.toSet().length != urls.length) {
          throw StateError('图片缺失或重复');
        }
        sampleImage ??= urls.first;
        stage = '图片响应';
        final response = await http.get<List<int>>(
          urls.first,
          options: Options(
            responseType: ResponseType.bytes,
            headers: {...source.headers, 'Range': 'bytes=0-1023'},
          ),
        );
        if (response.statusCode != 206 && response.statusCode != 200 ||
            !(response.headers.value('content-type') ?? '').startsWith(
              'image/',
            )) {
          throw StateError('图片直链不可用');
        }
        counts.add(urls.length);
      }
      reports.add({
        'keyword': keyword,
        'results': results.length,
        'book': detail.name,
        'chapters': chapters.length,
        'first_three_image_counts': counts,
      });
    }
    stage = '离线缓存';
    final imageResponse = await http.get<List<int>>(
      sampleImage!,
      options: Options(
        responseType: ResponseType.bytes,
        headers: source.headers,
      ),
    );
    final imageBytes = imageResponse.data ?? [];
    if (imageBytes.isEmpty ||
        imageBytes.length > 15 * 1024 * 1024 ||
        !(imageResponse.headers.value('content-type') ?? '').startsWith(
          'image/',
        )) {
      throw StateError('图片缓存校验失败');
    }
    final root = await Directory.systemTemp.createTemp('zhenhe-media-verify-');
    try {
      final owner = await ReadingStore.open(root, 'validation-owner');
      final other = await ReadingStore.open(root, 'validation-other');
      await owner.cacheComicImage(
        source.id,
        source.version,
        sampleImage,
        imageBytes,
      );
      if (await owner.comicImage(source.id, source.version, sampleImage) ==
              null ||
          await other.comicImage(source.id, source.version, sampleImage) !=
              null) {
        throw StateError('离线缓存账号隔离失败');
      }
    } finally {
      await root.delete(recursive: true);
    }
    stdout.writeln(const JsonEncoder.withIndent('  ').convert(reports));
  } catch (error) {
    final reason = error is ReadingRuleException
        ? error.message
        : error.runtimeType.toString();
    stderr.writeln('验证失败（$stage）：$reason');
    exitCode = 1;
  } finally {
    engine.close();
    http.close(force: true);
  }
}
