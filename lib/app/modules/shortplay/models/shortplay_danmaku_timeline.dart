import 'dart:math' as math;
import '../../../data/shortplay/shortplay_danmaku.dart';

/// 原生每250ms提供位置；仅在期间有界插值，暂停/缓冲时不走墙上时间。
class ShortplayDanmakuClock {
  int _position = 0, _anchor = 0;
  double _speed = 1;
  bool _playing = false;
  void sync({
    required int positionMs,
    required bool playing,
    required double speed,
    required int nowMs,
  }) {
    _position = positionMs;
    _anchor = nowMs;
    _speed = speed;
    _playing = playing;
  }

  int positionAt(int nowMs) =>
      _position +
      (_playing
          ? (math.max(0, nowMs - _anchor).clamp(0, 600) * _speed).round()
          : 0);
}

class ShortplayDanmakuFrame {
  const ShortplayDanmakuFrame(this.comment, this.track, this.width, this.x);
  final ShortplayDanmakuComment comment;
  final int track;
  final double width, x;
}

class _TrackEntry {
  const _TrackEntry(this.comment, this.track, this.width, this.speed);
  final ShortplayDanmakuComment comment;
  final int track;
  final double width, speed;
}

/// 轨道只选择可读的真实评论，不挪动发送时间、不积压过时弹幕。
class ShortplayDanmakuTimeline {
  ShortplayDanmakuTimeline({
    required List<ShortplayDanmakuComment> comments,
    required this.viewWidth,
    required double Function(String) measure,
    int tracks = 3,
  }) {
    final last = List<_TrackEntry?>.filled(math.max(1, tracks), null);
    final sorted = List.of(comments)
      ..sort((a, b) => a.offsetMs.compareTo(b.offsetMs));
    for (final c in sorted) {
      final width = measure(c.text), speed = (viewWidth + width) / durationMs;
      for (var lane = 0; lane < last.length; lane++) {
        final previous = last[lane];
        if (previous != null) {
          final age = c.offsetMs - previous.comment.offsetMs;
          final tail = viewWidth + previous.width - previous.speed * age;
          final remaining = durationMs - age;
          if (remaining > 0 &&
              (tail + 20 > viewWidth ||
                  speed > previous.speed &&
                      tail + 20 + (speed - previous.speed) * remaining >
                          viewWidth)) {
            continue;
          }
        }
        final entry = _TrackEntry(c, lane, width, speed);
        _entries.add(entry);
        last[lane] = entry;
        break;
      }
    }
  }
  static const durationMs = 7500;
  final double viewWidth;
  final _entries = <_TrackEntry>[];
  List<ShortplayDanmakuFrame> framesAt(int positionMs) {
    final result = <ShortplayDanmakuFrame>[];
    // 列表按真实时间排序，二分定位当前可见的时间窗口。
    var low = 0, high = _entries.length;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (_entries[mid].comment.offsetMs <= positionMs - durationMs) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    for (var i = low; i < _entries.length; i++) {
      final item = _entries[i], age = positionMs - item.comment.offsetMs;
      if (age < 0) break;
      result.add(
        ShortplayDanmakuFrame(
          item.comment,
          item.track,
          item.width,
          viewWidth - item.speed * age,
        ),
      );
    }
    return result;
  }
}
