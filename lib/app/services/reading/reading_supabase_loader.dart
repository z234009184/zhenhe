import 'package:supabase_flutter/supabase_flutter.dart';

/// 只使用现有登录会话。完整分页成功后才向仓库交付快照。
class ReadingSupabaseLoader {
  const ReadingSupabaseLoader(this.client, this.userId);
  final SupabaseClient client;
  final String userId;
  Future<List<Map<String, dynamic>>> call() async {
    final result = <Map<String, dynamic>>[];
    const size = 200;
    for (var offset = 0; ; offset += size) {
      if (client.auth.currentUser?.id != userId) throw StateError('阅读会话已失效');
      final rows = await client
          .from('reading_sources')
          .select(
            'id,source_url,name,group_name,definition,enabled,version,sort_order,updated_at',
          )
          .eq('enabled', true)
          .order('sort_order', ascending: true)
          .order('id', ascending: true)
          .range(offset, offset + size - 1)
          .timeout(const Duration(seconds: 20));
      if (client.auth.currentUser?.id != userId) throw StateError('阅读会话已失效');
      result.addAll(rows);
      if (rows.length < size) return result;
    }
  }
}
