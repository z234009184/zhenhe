import 'playback_timeline.dart';

class HlsAdFilterResult {
  HlsAdFilterResult({
    required this.playlist,
    required this.timeline,
    required this.removedSegmentCount,
  });
  final String playlist;
  final PlaybackTimeline timeline;
  final int removedSegmentCount;
}

class HlsAdFilter {
  static const marker = '# ppvod-ad-injected v1';
  static const ruleId = 'ppvod-ad-injected-v1';
  static const _supportedTags = {
    '#EXTM3U',
    '#EXT-X-VERSION',
    '#EXT-X-TARGETDURATION',
    '#EXT-X-MEDIA-SEQUENCE',
    '#EXT-X-PLAYLIST-TYPE',
    '#EXT-X-INDEPENDENT-SEGMENTS',
    '#EXTINF',
    '#EXT-X-DISCONTINUITY',
    '#EXT-X-ENDLIST',
  };

  HlsAdFilterResult? filter(String playlist, Uri baseUri) {
    final lines = playlist
        .replaceFirst('\uFEFF', '')
        .split(RegExp(r'\r?\n'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (lines.isEmpty ||
        lines.first != '#EXTM3U' ||
        !lines.contains(marker) ||
        lines.last != '#EXT-X-ENDLIST') {
      return null;
    }
    final segments = <_Segment>[];
    var total = Duration.zero;
    int? pendingLine;
    Duration? pendingDuration;
    int? targetDuration;
    final seenHeaders = <String>{};
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.startsWith('#')) {
        final tag = line.split(':').first;
        if (tag.startsWith('#EXT') && !_supportedTags.contains(tag)) {
          return null;
        }
        if (tag == '#EXTINF') {
          if (pendingLine != null) return null;
          final match = RegExp(
            r'^#EXTINF:(\d+(?:\.\d{1,9})?),.*$',
          ).firstMatch(line);
          if (match == null) return null;
          final seconds = double.tryParse(match.group(1)!);
          if (seconds == null ||
              !seconds.isFinite ||
              seconds <= 0 ||
              seconds > 3600) {
            return null;
          }
          pendingDuration = Duration(microseconds: (seconds * 1000000).round());
          if (pendingDuration <= Duration.zero) return null;
          pendingLine = i;
        } else if (tag.startsWith('#EXT-X-') && tag != '#EXT-X-DISCONTINUITY') {
          if (pendingLine != null) return null;
          if (!seenHeaders.add(tag)) return null;
          if (tag == '#EXT-X-TARGETDURATION') {
            targetDuration = int.tryParse(line.split(':').last);
            if (targetDuration == null || targetDuration <= 0) return null;
          }
          if (tag == '#EXT-X-PLAYLIST-TYPE' &&
              line != '#EXT-X-PLAYLIST-TYPE:VOD') {
            return null;
          }
        } else if ((line == marker || line == '#EXT-X-DISCONTINUITY') &&
            pendingLine != null) {
          return null;
        }
        continue;
      }
      if (pendingLine == null || pendingDuration == null) return null;
      final uri = baseUri.resolve(line);
      if (!_isHttp(uri) || !uri.path.endsWith('.ts')) return null;
      segments.add(_Segment(pendingLine, i, uri, total, pendingDuration));
      total += pendingDuration;
      pendingLine = null;
      pendingDuration = null;
    }
    if (pendingLine != null ||
        targetDuration == null ||
        segments.any(
          (s) =>
              (s.duration.inMicroseconds / 1000000).round() > targetDuration!,
        )) {
      return null;
    }

    final removedLines = <int>{};
    final ranges = <RemovedHlsRange>[];
    var removedCount = 0;
    for (var i = 0; i < lines.length; i++) {
      if (lines[i] != marker) continue;
      if (i + 1 >= lines.length || lines[i + 1] != '#EXT-X-DISCONTINUITY') {
        return null;
      }
      var close = i + 2;
      while (close < lines.length && lines[close] != '#EXT-X-DISCONTINUITY') {
        if (lines[close] == marker) return null;
        close++;
      }
      if (close >= lines.length) return null;
      final ad = segments
          .where((s) => s.extinfLine > i + 1 && s.uriLine < close)
          .toList();
      final before = segments.where((s) => s.uriLine < i).lastOrNull;
      final after = segments.where((s) => s.extinfLine > close).firstOrNull;
      if (ad.isEmpty ||
          before == null ||
          after == null ||
          before.uriLine + 1 != i ||
          after.extinfLine != close + 1) {
        return null;
      }
      // 广告块只接受完整 EXTINF/URI 对，额外标签或注释不猜测处理。
      if (close - i - 2 != ad.length * 2) return null;
      final beforeName = _numberedName(before.uri);
      final afterName = _numberedName(after.uri);
      final firstAdName = _numberedName(ad.first.uri);
      if (beforeName == null ||
          afterName == null ||
          firstAdName == null ||
          beforeName.$1 != afterName.$1 ||
          afterName.$2 != beforeName.$2 + 1 ||
          _directory(before.uri) != _directory(after.uri) ||
          _directory(before.uri) == _directory(ad.first.uri) ||
          firstAdName.$2 != 0) {
        return null;
      }
      for (var j = 0; j < ad.length; j++) {
        final name = _numberedName(ad[j].uri);
        if (name == null ||
            name.$1 != firstAdName.$1 ||
            name.$2 != j ||
            _directory(ad[j].uri) != _directory(ad.first.uri)) {
          return null;
        }
      }
      if (ranges.isNotEmpty && ad.first.start < ranges.last.end) return null;
      ranges.add(
        RemovedHlsRange(ad.first.start, ad.last.start + ad.last.duration),
      );
      for (var line = i; line < close; line++) {
        removedLines.add(line);
      }
      removedCount += ad.length;
    }
    if (ranges.isEmpty) return null;
    final output = <String>[];
    for (var i = 0; i < lines.length; i++) {
      if (removedLines.contains(i)) continue;
      output.add(
        lines[i].startsWith('#')
            ? lines[i]
            : baseUri.resolve(lines[i]).toString(),
      );
    }
    return HlsAdFilterResult(
      playlist: '${output.join('\n')}\n',
      timeline: PlaybackTimeline(originalDuration: total, ranges: ranges),
      removedSegmentCount: removedCount,
    );
  }

  static bool _isHttp(Uri uri) => uri.scheme == 'https' || uri.scheme == 'http';
  static Uri _directory(Uri uri) => uri.resolve('.');
  static (String, int)? _numberedName(Uri uri) {
    final match = RegExp(
      r'^(.+)(\d{6})\.ts$',
    ).firstMatch(uri.pathSegments.last);
    return match == null ? null : (match.group(1)!, int.parse(match.group(2)!));
  }
}

class _Segment {
  const _Segment(
    this.extinfLine,
    this.uriLine,
    this.uri,
    this.start,
    this.duration,
  );
  final int extinfLine;
  final int uriLine;
  final Uri uri;
  final Duration start;
  final Duration duration;
}
