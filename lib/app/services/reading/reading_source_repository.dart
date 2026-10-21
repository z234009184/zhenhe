import 'dart:async';
import 'dart:io';
import '../../data/reading/reading_source.dart';
import 'reading_store.dart';

typedef ReadingSourceLoader = Future<List<Map<String, dynamic>>> Function();

class ReadingSourceSnapshot {
  const ReadingSourceSnapshot(
    this.sources, {
    required this.fromCache,
    this.rejectedCount = 0,
    this.issues = const [],
  });
  final List<ReadingSource> sources;
  final bool fromCache;
  final int rejectedCount;
  final List<String> issues;
}

/// UI 接入时由 Binding 注入 Supabase 拉取方法及当前身份 getter。
class ReadingSourceRepository {
  ReadingSourceRepository({
    required this.store,
    required this.load,
    required this.currentUserId,
  });
  final ReadingStore store;
  final ReadingSourceLoader load;
  final String? Function() currentUserId;
  int _generation = 0;
  bool _closed = false;

  void invalidate() {
    _closed = true;
    _generation++;
  }

  void _check(int generation) {
    if (_closed ||
        generation != _generation ||
        currentUserId() != store.userId) {
      throw StateError('阅读会话已失效');
    }
  }

  Future<ReadingSourceSnapshot> sync() async {
    final generation = ++_generation;
    _check(generation);
    List<Map<String, dynamic>> rows;
    var fromCache = false;
    try {
      rows = await load();
    } catch (error) {
      _check(generation);
      if (error is! SocketException && error is! TimeoutException) rethrow;
      final cache = await store.read('sources');
      _check(generation);
      if (cache['rows'] is! List) throw StateError('书源同步失败，暂无本地缓存');
      rows = (cache['rows'] as List)
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();
      fromCache = true;
    }
    _check(generation);
    final sources = <ReadingSource>[];
    final accepted = <Map<String, dynamic>>[];
    var rejected = 0;
    final issues = <String>[];
    for (final row in rows) {
      if (row['enabled'] != true) continue;
      try {
        sources.add(ReadingSource.fromRow(row));
        accepted.add(row);
      } catch (error) {
        rejected++;
        final name = row['name'] is String ? row['name'] as String : '未知书源';
        final label = name.length > 80 ? name.substring(0, 80) : name;
        issues.add(
          '$label：${error is FormatException ? error.message : '书源定义格式异常'}',
        );
      }
    }
    _check(generation);
    if (!fromCache) {
      // 成功空列表也是权威结果，必须覆盖旧缓存。
      await store.write('sources', {'rows': accepted});
      _check(generation);
    }
    return ReadingSourceSnapshot(
      List.unmodifiable(sources),
      fromCache: fromCache,
      rejectedCount: rejected,
      issues: List.unmodifiable(issues),
    );
  }
}
