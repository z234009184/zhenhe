import 'dart:convert';

/// 只保留显示所需的评论身份、正文和真实播放时间；不保存用户资料。
class ShortplayDanmakuComment {
  const ShortplayDanmakuComment({
    required this.id,
    required this.text,
    required this.offsetMs,
  });
  final String id, text;
  final int offsetMs;
}

class ShortplayDanmakuPage {
  const ShortplayDanmakuPage({
    required this.comments,
    required this.cursor,
    required this.hasMore,
    required this.startOffsetMs,
    required this.endOffsetMs,
  });
  final List<ShortplayDanmakuComment> comments;
  final String cursor;
  final bool hasMore;
  final int startOffsetMs, endOffsetMs;
  factory ShortplayDanmakuPage.fromJson(Map<String, dynamic> json) {
    final data = json['data'];
    if (data is! Map ||
        data['common_list_info'] is! Map ||
        data['data_list'] is! List) {
      throw const FormatException('弹幕结构无效');
    }
    final info = data['common_list_info'] as Map;
    final cursor = info['cursor']?.toString() ?? '';
    final more =
        info['has_more'] == true ||
        info['has_more'] == 1 ||
        info['has_more'] == 'true';
    var start = 0, end = 0;
    if (cursor.isNotEmpty) {
      try {
        final boundary = jsonDecode(cursor);
        if (boundary is! Map) throw const FormatException();
        start = int.tryParse('${boundary['start_offset_time']}') ?? -1;
        end = int.tryParse('${boundary['end_offset_time']}') ?? -1;
        if (start < 0 || end <= start) throw const FormatException();
      } catch (_) {
        throw const FormatException('弹幕分页游标无效');
      }
    } else if (more) {
      throw const FormatException('弹幕分页游标缺失');
    }
    final comments = <ShortplayDanmakuComment>[];
    final ids = <String>{};
    for (final row in (data['data_list'] as List).take(500)) {
      if (row is! Map || row['comment'] is! Map) continue;
      final comment = row['comment'] as Map,
          common = (row['comment'] as Map)['common'],
          expand = (row['comment'] as Map)['expand'];
      if (common is! Map || common['content'] is! Map || expand is! Map) {
        continue;
      }
      final id = comment['comment_id']?.toString() ?? '';
      final offset = int.tryParse('${expand['offset_time']}');
      final raw = (common['content'] as Map)['text'];
      if (id.isEmpty ||
          offset == null ||
          offset < 0 ||
          raw is! String ||
          raw.trim().isEmpty ||
          !ids.add(id)) {
        continue;
      }
      final text = String.fromCharCodes(
        raw.replaceAll(RegExp(r'[\x00-\x1f\x7f]'), ' ').trim().runes.take(160),
      );
      comments.add(
        ShortplayDanmakuComment(id: id, text: text, offsetMs: offset),
      );
    }
    comments.sort((a, b) => a.offsetMs.compareTo(b.offsetMs));
    return ShortplayDanmakuPage(
      comments: List.unmodifiable(comments),
      cursor: cursor,
      hasMore: more,
      startOffsetMs: start,
      endOffsetMs: end,
    );
  }
}
