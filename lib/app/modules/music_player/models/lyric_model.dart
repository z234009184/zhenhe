/// 歌词行数据模型
class LyricLine {
  /// 时间点（秒）
  final double time;

  /// 歌词文本
  final String text;

  LyricLine({required this.time, required this.text});

  @override
  String toString() => '[$time] $text';
}

/// LRC歌词解析器
class LrcParser {
  /// 解析LRC格式歌词
  ///
  /// LRC格式示例:
  /// [00:12.00]第一行歌词
  /// [00:17.20]第二行歌词
  static List<LyricLine> parse(String? lrcText) {
    if (lrcText == null || lrcText.isEmpty) {
      return [];
    }

    final lines = lrcText.split(RegExp(r'\r?\n'));
    final timeRegex = RegExp(r'\[(\d{1,2}):(\d{1,2})(?:\.(\d{1,3}))?\]');
    final result = <LyricLine>[];

    for (final line in lines) {
      final match = timeRegex.firstMatch(line);
      if (match == null) continue;

      final minutes = int.tryParse(match.group(1) ?? '0') ?? 0;
      final seconds = int.tryParse(match.group(2) ?? '0') ?? 0;
      final msString = match.group(3) ?? '0';
      // 处理不同精度的毫秒（1位、2位、3位）
      final ms = int.tryParse(msString.padRight(3, '0')) ?? 0;

      final time = minutes * 60 + seconds + ms / 1000;
      final text = line.replaceFirst(timeRegex, '').trim();

      if (text.isNotEmpty) {
        result.add(LyricLine(time: time, text: text));
      }
    }

    // 按时间排序
    result.sort((a, b) => a.time.compareTo(b.time));

    return result;
  }

  /// 根据当前播放时间获取当前歌词索引
  static int getCurrentIndex(List<LyricLine> lyrics, double currentTime) {
    if (lyrics.isEmpty) return -1;

    // 歌词已按时间排序，查找最后一个满足提前 50ms 高亮的条目。
    // 避免每次播放进度回调都从末尾扫描整首歌词。
    var low = 0;
    var high = lyrics.length;
    while (low < high) {
      final middle = low + ((high - low) >> 1);
      if (currentTime >= lyrics[middle].time - 0.05) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low - 1;
  }

  /// 格式化时间为 mm:ss 格式
  static String formatTime(double seconds) {
    if (!seconds.isFinite || seconds < 0) seconds = 0;
    final m = (seconds / 60).floor();
    final s = (seconds % 60).floor();
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  /// 格式化时间为 mm:ss 格式（Duration版本）
  static String formatDuration(Duration duration) {
    return formatTime(duration.inMilliseconds / 1000);
  }
}
