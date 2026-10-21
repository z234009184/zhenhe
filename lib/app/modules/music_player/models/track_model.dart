/// 歌曲数据模型
class Track {
  /// 唯一标识
  final String uid;

  /// 音乐源 (netease, qq, kuwo, joox；migu 仅兼容旧数据)
  final String source;

  /// 歌曲ID（各平台原始ID）
  final String? songId;

  /// 歌曲名称
  String title;

  /// 歌手
  String artist;

  /// 专辑名称
  String? album;

  /// 封面图片URL
  String? cover;

  /// 音频播放URL
  String? audioUrl;

  /// LRC歌词文本
  String? lrc;

  /// 歌词URL
  String? lrcUrl;

  /// 音质 (normal, lossless)
  String quality;

  /// 详情是否已加载
  bool detailsLoaded;

  /// 搜索关键词（用于获取详情）
  String? keyword;

  /// 显示序号
  int displayIndex;

  /// QQ 音乐搜索时的索引位置（用于详情查询）
  int? qqIndex;

  /// QQ 音乐搜索关键词（用于详情查询）
  String? qqSearchKey;

  Track({
    required this.uid,
    required this.source,
    this.songId,
    required this.title,
    required this.artist,
    this.album,
    this.cover,
    this.audioUrl,
    this.lrc,
    this.lrcUrl,
    this.quality = 'normal',
    this.detailsLoaded = false,
    this.keyword,
    this.displayIndex = 0,
    this.qqIndex,
    this.qqSearchKey,
  });

  /// 从JSON创建
  factory Track.fromJson(Map<String, dynamic> json) {
    return Track(
      uid: json['uid'] as String,
      source: json['source'] as String,
      songId: json['songId'] as String?,
      title: json['title'] as String,
      artist: json['artist'] as String,
      album: json['album'] as String?,
      cover: json['cover'] as String?,
      audioUrl: json['audioUrl'] as String?,
      lrc: json['lrc'] as String?,
      lrcUrl: json['lrcUrl'] as String?,
      quality: json['quality'] as String? ?? 'normal',
      detailsLoaded: json['detailsLoaded'] as bool? ?? false,
      keyword: json['keyword'] as String?,
      displayIndex: json['displayIndex'] as int? ?? 0,
      qqIndex: json['qqIndex'] as int?,
      qqSearchKey: json['qqSearchKey'] as String?,
    );
  }

  /// 转换为JSON
  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'source': source,
      'songId': songId,
      'title': title,
      'artist': artist,
      'album': album,
      'cover': cover,
      'audioUrl': audioUrl,
      'lrc': lrc,
      'lrcUrl': lrcUrl,
      'quality': quality,
      'detailsLoaded': detailsLoaded,
      'keyword': keyword,
      'displayIndex': displayIndex,
      'qqIndex': qqIndex,
      'qqSearchKey': qqSearchKey,
    };
  }

  /// 复制并更新
  Track copyWith({
    String? uid,
    String? source,
    String? songId,
    String? title,
    String? artist,
    String? album,
    String? cover,
    String? audioUrl,
    String? lrc,
    String? lrcUrl,
    String? quality,
    bool? detailsLoaded,
    String? keyword,
    int? displayIndex,
    int? qqIndex,
    String? qqSearchKey,
  }) {
    return Track(
      uid: uid ?? this.uid,
      source: source ?? this.source,
      songId: songId ?? this.songId,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      cover: cover ?? this.cover,
      audioUrl: audioUrl ?? this.audioUrl,
      lrc: lrc ?? this.lrc,
      lrcUrl: lrcUrl ?? this.lrcUrl,
      quality: quality ?? this.quality,
      detailsLoaded: detailsLoaded ?? this.detailsLoaded,
      keyword: keyword ?? this.keyword,
      displayIndex: displayIndex ?? this.displayIndex,
      qqIndex: qqIndex ?? this.qqIndex,
      qqSearchKey: qqSearchKey ?? this.qqSearchKey,
    );
  }

  /// 获取音乐源显示名称
  String get sourceDisplayName {
    switch (source) {
      case 'migu':
        return '咪咕';
      case 'netease':
        return '网易云';
      case 'qq':
        return 'QQ音乐';
      case 'kuwo':
        return '酷我';
      case 'joox':
        return 'JOOX';
      default:
        return source;
    }
  }

  /// 是否为无损音质
  bool get isLossless => quality == 'lossless';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Track && other.uid == uid;
  }

  @override
  int get hashCode => uid.hashCode;
}
