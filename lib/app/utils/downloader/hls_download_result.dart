import 'dart:math' as math;

import 'package:flutter_hls_parser/flutter_hls_parser.dart';

/// 按原始序号记录成功切片，避免缺片后文件名与时长错位。
class HlsDownloadResult {
  HlsDownloadResult(this.playlist, Iterable<int> downloadedIndices)
    : downloadedIndices = List.unmodifiable(
        downloadedIndices.toSet().toList()..sort(),
      );

  final HlsMediaPlaylist playlist;
  final List<int> downloadedIndices;
  static const maxMissingSegments = 5;
  static const maxMissingFraction = 0.05;

  int get missingCount => playlist.segments.length - downloadedIndices.length;

  bool get canComplete {
    if (downloadedIndices.isEmpty) return false;
    if (missingCount == 0) return true;
    if (missingCount > maxMissingSegments ||
        missingCount / playlist.segments.length > maxMissingFraction) {
      return false;
    }
    final total = playlist.segments.fold<int>(
      0,
      (sum, s) => sum + (s.durationUs ?? 0),
    );
    final retained = downloadedIndices.fold<int>(
      0,
      (sum, i) => sum + (playlist.segments[i].durationUs ?? 0),
    );
    return total > 0 && (total - retained) / total <= maxMissingFraction;
  }

  String get localPlaylist {
    final target = downloadedIndices.fold<int>(
      1,
      (value, i) => math.max(
        value,
        ((playlist.segments[i].durationUs ?? 0) / 1000000).ceil(),
      ),
    );
    final content = StringBuffer()
      ..writeln('#EXTM3U')
      ..writeln('#EXT-X-VERSION:3')
      ..writeln('#EXT-X-TARGETDURATION:$target')
      ..writeln('#EXT-X-MEDIA-SEQUENCE:0');
    int? previous;
    for (final index in downloadedIndices) {
      final segment = playlist.segments[index];
      if (previous != null &&
          (index != previous + 1 ||
              segment.relativeDiscontinuitySequence !=
                  playlist.segments[previous].relativeDiscontinuitySequence)) {
        content.writeln('#EXT-X-DISCONTINUITY');
      }
      content
        ..writeln('#EXTINF:${(segment.durationUs ?? 0) / 1000000},')
        ..writeln('$index.ts');
      previous = index;
    }
    content.writeln('#EXT-X-ENDLIST');
    return content.toString();
  }
}
