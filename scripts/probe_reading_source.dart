import 'dart:convert';
import 'dart:io';
import 'package:zhenhe/app/data/reading/reading_library.dart';
import 'package:zhenhe/app/data/reading/reading_source.dart';
import 'package:zhenhe/app/services/reading/reading_engine.dart';
import 'package:zhenhe/app/services/reading/reading_store.dart';
import 'package:dio/dio.dart';

/// 验证真实书源和缓存闭环，不访问真实用户目录或修改后台发布状态。
Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln('用法：probe_reading_source.dart <原始书源或数据库行 JSON> <关键词>');
    exitCode = 64;
    return;
  }
  final engine = ReadingEngine();
  Directory? temporary;
  var stage = '定义';
  try {
    final raw = jsonDecode(await File(args[0]).readAsString());
    final data = Map<String, dynamic>.from(
      raw is List ? raw.first as Map : raw as Map,
    );
    final source = data.containsKey('definition')
        ? ReadingSource.fromRow(data)
        : ReadingSource.fromDefinition(data);
    final t = CancelToken();
    stage = '搜索';
    final books = await engine.search(source, args[1], token: t);
    if (books.isEmpty) throw StateError('搜索未返回结果');
    stage = '详情';
    final detail = await engine.detail(source, books.first, token: t);
    stage = '目录';
    final chapters = await engine.chapters(source, detail, token: t);
    final selected = chapters[chapters.length > 1 ? 1 : 0];
    stage = '正文';
    final text = await engine.content(source, selected, token: t);
    stage = '离线缓存';
    temporary = await Directory.systemTemp.createTemp(
      'zhenhe-live-reading-probe-',
    );
    final store = await ReadingStore.open(temporary, 'validation-only');
    final position = ReadingPosition(
      chapterUrl: selected.url,
      paragraph: 1,
      offset: 2,
    );
    await store.cacheChapter(source.id, source.version, selected.url, text);
    await store.write('library', {
      'entries': [
        ReadingEntry(
          book: detail,
          chapters: chapters,
          onShelf: true,
          position: position,
          bookmarks: [ReadingBookmark(position, selected.name)],
          cachedVersions: {selected.url: source.version},
        ).toJson(),
      ],
    });
    engine.close();
    // 重建存储对象，仅从磁盘读取，后续不再发送第三方请求。
    final reopened = await ReadingStore.open(temporary, 'validation-only');
    final library = await reopened.read('library');
    final restored = ReadingEntry.fromJson(
      Map<String, dynamic>.from((library['entries'] as List).single as Map),
    );
    final offline = await reopened.chapter(
      source.id,
      source.version,
      restored.position!.chapterUrl,
    );
    if (offline != text ||
        restored.bookmarks.length != 1 ||
        !restored.onShelf ||
        restored.position!.offset != 2) {
      throw StateError('本地恢复验证失败');
    }
    stdout.writeln(
      '通过：搜索 ${books.length} 条；目录 ${chapters.length} 章；正文 ${text.length} 字符；书架、书签、位置和离线缓存恢复成功。',
    );
  } catch (error) {
    // 不回显第三方响应、原始书源或认证字段。
    stderr.writeln('验证失败（$stage）：${error.runtimeType}');
    exitCode = 1;
  } finally {
    engine.close();
    if (temporary != null) await temporary.delete(recursive: true);
  }
}
