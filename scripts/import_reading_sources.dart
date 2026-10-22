import 'dart:convert';
import 'dart:io';

import 'package:zhenhe/app/data/reading/reading_source.dart';

/// 仅转换本地文件，不连接数据库，不自动启用任何源。
Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln(
      '用法：fvm dart run scripts/import_reading_sources.dart 输入.json 输出.csv',
    );
    exitCode = 64;
    return;
  }
  final input = File(args[0]);
  final output = File(args[1]);
  final report = File('${args[1]}.report.json');
  if (await output.exists() || await report.exists()) {
    stderr.writeln('输出文件已存在，请使用新的输出路径，避免覆盖原始数据');
    exitCode = 73;
    return;
  }
  try {
    if (await input.length() > 20 * 1024 * 1024) {
      throw const FormatException('输入文件超过 20 MB');
    }
    final result = convertReadingSources(
      jsonDecode(await input.readAsString()),
    );
    // 全部拒绝时只写诊断，不生成会被误当成成功导入的空 CSV。
    if (result.rows.isNotEmpty) {
      await output.writeAsString(result.csv, flush: true);
    }
    await report.writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'accepted': result.rows.length,
        'rejected': result.errors.length,
        'duplicates': result.duplicates,
        'errors': result.errors,
        'notice': '通过静态校验不代表真实站点可用；全部以 enabled=false 导入。',
      }),
      flush: true,
    );
    stdout.writeln(
      '静态校验通过 ${result.rows.length} 个，拒绝 ${result.errors.length} 个，重复 ${result.duplicates} 个；未连接数据库',
    );
    if (result.errors.isNotEmpty || result.rows.isEmpty) exitCode = 2;
  } on FileSystemException {
    stderr.writeln('读取或写入失败，请检查文件权限及输出目录');
    exitCode = 74;
  } on FormatException {
    stderr.writeln('输入必须是有效的书源 JSON 对象或数组，且不超过 20 MB');
    exitCode = 65;
  }
}

class ReadingImportResult {
  ReadingImportResult(this.rows, this.errors, this.duplicates);
  final List<Map<String, dynamic>> rows;
  final List<Map<String, Object>> errors;
  final int duplicates;
  String get csv {
    const columns = [
      'source_url',
      'name',
      'group_name',
      'definition',
      'original_definition',
      'enabled',
      'sort_order',
    ];
    String cell(Object? value) => value == null
        ? ''
        : '"${(value is Map ? jsonEncode(value) : '$value').replaceAll('"', '""')}"';
    return '${columns.join(',')}\r\n${rows.map((row) => columns.map((k) => cell(row[k])).join(',')).join('\r\n')}\r\n';
  }
}

ReadingImportResult convertReadingSources(Object? input) {
  final List<Object?> entries;
  if (input is List) {
    entries = input;
  } else if (input is Map) {
    entries = [input];
  } else {
    throw const FormatException('输入必须是对象或数组');
  }
  final rows = <Map<String, dynamic>>[];
  final errors = <Map<String, Object>>[];
  final seen = <String>{};
  var duplicates = 0;
  for (var i = 0; i < entries.length; i++) {
    try {
      if (entries[i] is! Map) throw const FormatException('条目必须是对象');
      final entry = Map<String, dynamic>.from(entries[i] as Map);
      final adapted = entry.containsKey('definition')
          ? Map<String, dynamic>.from(entry['definition'] as Map)
          : entry;
      _checkOriginalDefinition(adapted);
      final original = entry['original_definition'];
      if (original != null) {
        if (original is! Map) {
          throw const FormatException('original_definition 必须是对象');
        }
        _checkOriginalDefinition(original);
        if (original['bookSourceUrl'] != adapted['bookSourceUrl']) {
          throw const FormatException('原始定义与适配定义来源地址不一致');
        }
      }
      final source = ReadingSource.fromDefinition(adapted);
      if (!seen.add(source.sourceUrl)) {
        duplicates++;
        continue;
      }
      rows.add({...source.toImportRow(), 'original_definition': original});
    } on FormatException catch (error) {
      // 仅记录序号和由本地校验器生成的字段诊断，不回显第三方原始值。
      errors.add({'index': i + 1, 'reason': error.message});
    } catch (_) {
      errors.add({'index': i + 1, 'reason': '书源结构无效'});
    }
  }
  return ReadingImportResult(rows, errors, duplicates);
}

void _checkOriginalDefinition(Object? input) {
  if (input is Map) {
    for (final entry in input.entries) {
      final key = entry.key.toString();
      if (RegExp(
            r'cookie|authorization|token|secret|password|api.?key|login',
            caseSensitive: false,
          ).hasMatch(key) &&
          entry.value != false &&
          entry.value != null &&
          entry.value != '') {
        throw const FormatException('原始定义包含敏感字段');
      }
      _checkOriginalDefinition(entry.value);
    }
  } else if (input is List) {
    for (final item in input) {
      _checkOriginalDefinition(item);
    }
  } else if (input is String &&
      RegExp(
        r'bearer\s+\S+|cookie|authorization|token|password|api.?key|PHPSESSID',
        caseSensitive: false,
      ).hasMatch(input)) {
    throw const FormatException('原始定义包含敏感配置');
  }
}
