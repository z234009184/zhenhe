import 'dart:convert';
import 'dart:io';

import 'package:get_storage/get_storage.dart';

/// GetStorage 2.1.1 的 write/erase 不等待磁盘队列，备份又独立于该队列。
/// 测试退出前观察最后一笔备份，避免过早卸载 path_provider mock。
/// 只用于独立测试目录；调用后不能再写入该 box。
Future<void> finishGetStorageWrites(
  GetStorage storage,
  Directory directory,
  String container,
) async {
  final marker = DateTime.now().microsecondsSinceEpoch.toString();
  await storage.write('__test_cleanup_marker__', marker);
  await storage.queue.add<void>(() async {});
  final backup = File('${directory.path}/$container.bak');
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (true) {
    try {
      final value = jsonDecode(await backup.readAsString());
      if (value is Map && value['__test_cleanup_marker__'] == marker) return;
    } on FileSystemException {
      // 备份尚未创建/写完时继续等待实际文件。
    } on FormatException {
      // writeAsString 截断和写入之间可能读到不完整 JSON。
    }
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('测试存储备份未完成，保留路径 mock 和临时目录');
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}
