class RemovedHlsRange {
  const RemovedHlsRange(this.start, this.end);
  final Duration start;
  final Duration end;
  Duration get duration => end - start;
}

/// 播放器采用去广告时间轴，历史和原片源消费者采用原列表时间轴。
class PlaybackTimeline {
  PlaybackTimeline({
    required this.originalDuration,
    required List<RemovedHlsRange> ranges,
  }) : ranges = List.unmodifiable(ranges) {
    var previousEnd = Duration.zero;
    for (final range in this.ranges) {
      if (range.start < previousEnd ||
          range.end <= range.start ||
          range.end > originalDuration) {
        throw ArgumentError('移除区间无效或重叠');
      }
      previousEnd = range.end;
    }
  }
  const PlaybackTimeline.identity()
    : originalDuration = Duration.zero,
      ranges = const [];
  final Duration originalDuration;
  final List<RemovedHlsRange> ranges;
  Duration get removedDuration =>
      ranges.fold(Duration.zero, (sum, range) => sum + range.duration);
  Duration get playbackDuration => originalDuration - removedDuration;
  Duration toPlayback(Duration source) {
    var removed = Duration.zero;
    for (final range in ranges) {
      if (source < range.start) break;
      if (source < range.end) return range.start - removed;
      removed += range.duration;
    }
    return source - removed;
  }

  Duration toSource(Duration playback) {
    var removed = Duration.zero;
    for (final range in ranges) {
      if (playback < range.start - removed) break;
      // 衔接点选择广告后正片，避免保存的新历史又落进广告。
      removed += range.duration;
    }
    return playback + removed;
  }

  bool containsRemovedSource(Duration source) =>
      ranges.any((range) => source >= range.start && source < range.end);
}
