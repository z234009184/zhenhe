import 'package:supabase_flutter/supabase_flutter.dart';

/// 完整分页成功后交付结果；读取与文字书源分离以兼容旧版客户端。
class ReadingMediaLoader {
  const ReadingMediaLoader(this.client, this.userId);
  final SupabaseClient client;
  final String userId;

  Future<List<Map<String, dynamic>>> call() async {
    final all = <Map<String, dynamic>>[];
    const pageSize = 200;
    for (var offset = 0; ; offset += pageSize) {
      if (client.auth.currentUser?.id != userId) {
        throw StateError('阅读会话已失效');
      }
      final rows = await client
          .from('reading_media_sources')
          .select(
            'id,source_type,source_url,name,group_name,definition,enabled,sort_order,min_engine_version,version,updated_at',
          )
          .eq('enabled', true)
          .order('source_type')
          .order('sort_order')
          .order('id')
          .range(offset, offset + pageSize - 1)
          .timeout(const Duration(seconds: 20));
      if (client.auth.currentUser?.id != userId) {
        throw StateError('阅读会话已失效');
      }
      all.addAll(rows);
      if (rows.length < pageSize) return all;
    }
  }
}
