import 'track_model.dart';

/// 播放列表数据模型
class Playlist {
  /// 唯一标识
  final String id;

  /// 歌单名称
  String name;

  /// 歌曲列表
  List<Track> tracks;

  /// 创建时间
  final DateTime createdAt;

  /// 更新时间
  DateTime updatedAt;

  Playlist({
    required this.id,
    required this.name,
    List<Track>? tracks,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : tracks = tracks ?? [],
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  /// 从JSON创建
  factory Playlist.fromJson(Map<String, dynamic> json) {
    return Playlist(
      id: json['id'] as String,
      name: json['name'] as String,
      tracks:
          (json['tracks'] as List<dynamic>?)
              ?.map((e) => Track.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'] as String)
          : null,
    );
  }

  /// 转换为JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'tracks': tracks.map((e) => e.toJson()).toList(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  /// 歌曲数量
  int get trackCount => tracks.length;

  /// 是否为空
  bool get isEmpty => tracks.isEmpty;

  /// 是否包含指定歌曲
  bool containsTrack(Track track) {
    return tracks.any((t) => t.uid == track.uid);
  }

  /// 添加歌曲
  void addTrack(Track track) {
    if (!containsTrack(track)) {
      tracks.add(track);
      updatedAt = DateTime.now();
    }
  }

  /// 移除歌曲
  void removeTrack(Track track) {
    tracks.removeWhere((t) => t.uid == track.uid);
    updatedAt = DateTime.now();
  }

  /// 清空歌曲
  void clear() {
    tracks.clear();
    updatedAt = DateTime.now();
  }
}
