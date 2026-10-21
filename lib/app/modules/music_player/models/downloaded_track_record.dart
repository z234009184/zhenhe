import 'dart:io';

import 'track_model.dart';

/// 已下载音乐记录
class DownloadedTrackRecord {
  final String uid;
  final String filePath;
  final Track? track;
  final int downloadedAt;

  const DownloadedTrackRecord({
    required this.uid,
    required this.filePath,
    this.track,
    required this.downloadedAt,
  });

  factory DownloadedTrackRecord.fromJson(Map<String, dynamic> json) {
    return DownloadedTrackRecord(
      uid: json['uid'] as String,
      filePath: json['filePath'] as String,
      track: json['track'] is Map<String, dynamic>
          ? Track.fromJson(json['track'] as Map<String, dynamic>)
          : null,
      downloadedAt: json['downloadedAt'] as int? ?? 0,
    );
  }

  factory DownloadedTrackRecord.fromLegacy(
    String uid,
    String filePath, {
    Track? track,
  }) {
    final file = File(filePath);
    final downloadedAt = file.existsSync()
        ? file.lastModifiedSync().millisecondsSinceEpoch
        : 0;

    return DownloadedTrackRecord(
      uid: uid,
      filePath: filePath,
      track: track,
      downloadedAt: downloadedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'filePath': filePath,
      'track': track?.toJson(),
      'downloadedAt': downloadedAt,
    };
  }

  String get fileName => filePath.split(Platform.pathSeparator).last;

  String get displayTitle {
    if (track?.title != null && track!.title.trim().isNotEmpty) {
      return track!.title;
    }
    final name = fileName;
    final dotIndex = name.lastIndexOf('.');
    return dotIndex > 0 ? name.substring(0, dotIndex) : name;
  }

  String get displaySubtitle {
    if (track?.artist != null && track!.artist.trim().isNotEmpty) {
      return track!.artist;
    }
    return fileName;
  }

  String get directoryPath {
    final index = filePath.lastIndexOf(Platform.pathSeparator);
    if (index <= 0) return filePath;
    return filePath.substring(0, index);
  }

  Track toPlayableTrack() {
    final baseTrack =
        track ??
        Track(uid: uid, source: 'local', title: displayTitle, artist: '本地文件');

    return baseTrack.copyWith(audioUrl: filePath, detailsLoaded: true);
  }

  DownloadedTrackRecord copyWith({
    String? uid,
    String? filePath,
    Track? track,
    bool clearTrack = false,
    int? downloadedAt,
  }) {
    return DownloadedTrackRecord(
      uid: uid ?? this.uid,
      filePath: filePath ?? this.filePath,
      track: clearTrack ? null : (track ?? this.track),
      downloadedAt: downloadedAt ?? this.downloadedAt,
    );
  }
}
