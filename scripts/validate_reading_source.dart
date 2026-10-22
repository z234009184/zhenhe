import 'dart:convert';
import 'dart:io';

import 'package:zhenhe/app/data/reading/reading_source.dart';
import 'package:zhenhe/app/services/reading/reading_engine.dart';
import 'package:zhenhe/app/services/reading/reading_rule_exception.dart';
import 'package:dio/dio.dart';

/// 真实站点验收：两词、两本不同书、每本连续三章；不输出正文或原始定义。
Future<void> main(List<String> args) async {
  if (args.length != 3) {
    stderr.writeln('用法：validate_reading_source.dart <书源 JSON> <关键词一> <关键词二>');
    exitCode = 64;
    return;
  }
  final engine = ReadingEngine();
  var stage = '定义';
  try {
    final raw = jsonDecode(await File(args[0]).readAsString());
    final data = Map<String, dynamic>.from(
      raw is List ? raw.first as Map : raw as Map,
    );
    final source = data.containsKey('definition')
        ? ReadingSource.fromRow(data)
        : ReadingSource.fromDefinition(data);
    final reports = <Map<String, Object>>[];
    final selectedUrls = <String>{};
    for (final keyword in args.skip(1)) {
      stage = '搜索';
      final results = await engine.search(
        source,
        keyword,
        token: CancelToken(),
      );
      if (results.isEmpty) throw StateError('搜索无结果');
      final candidates = results
          .where((b) => !selectedUrls.contains(b.url))
          .toList();
      if (candidates.isEmpty) throw StateError('两次搜索未得到不同书籍');
      final book = candidates.first;
      selectedUrls.add(book.url);
      stage = '详情';
      final detail = await engine.detail(source, book, token: CancelToken());
      if (detail.name.trim().isEmpty ||
          detail.author.trim().isEmpty ||
          detail.name.trim() != book.name.trim() ||
          detail.author.trim() != book.author.trim() ||
          detail.author.contains('\n')) {
        throw StateError('详情书名或作者与搜索不一致');
      }
      stage = '目录';
      final chapters = await engine.chapters(
        source,
        detail,
        token: CancelToken(),
      );
      if (chapters.length < 3 ||
          chapters.map((c) => c.url).toSet().length != chapters.length) {
        throw StateError('目录不足三章或存在重复');
      }
      final lengths = <int>[];
      for (final chapter in chapters.take(3)) {
        stage = '正文';
        final content = await engine.content(
          source,
          chapter,
          token: CancelToken(),
        );
        if (content.trim().length < 100 || content.contains('<script')) {
          throw StateError('正文内容过短或未净化');
        }
        lengths.add(content.length);
      }
      reports.add({
        'keyword': keyword,
        'result_count': results.length,
        'book': detail.name,
        'author': detail.author,
        'chapter_count': chapters.length,
        'first_three_chapters': chapters.take(3).map((c) => c.name).toList(),
        'content_lengths': lengths,
      });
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
  }
}
