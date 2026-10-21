
class WatchHistoryEntity {
  final String vodId;
  final String vodName;
  final String vodPic;
  final String episodeName;
  final int episodeIndex;
  final Duration position;
  final DateTime lastWatchTime;

  WatchHistoryEntity({
    required this.vodId,
    required this.vodName,
    required this.vodPic,
    required this.episodeName,
    required this.episodeIndex,
    required this.position,
    required this.lastWatchTime,
  });

  Map<String, dynamic> toJson() {
    return {
      'vodId': vodId,
      'vodName': vodName,
      'vodPic': vodPic,
      'episodeName': episodeName,
      'episodeIndex': episodeIndex,
      'position': position.inMilliseconds,
      'lastWatchTime': lastWatchTime.toIso8601String(),
    };
  }

  factory WatchHistoryEntity.fromJson(Map<String, dynamic> json) {
    return WatchHistoryEntity(
      vodId: json['vodId'],
      vodName: json['vodName'],
      vodPic: json['vodPic'],
      episodeName: json['episodeName'],
      episodeIndex: json['episodeIndex'],
      position: Duration(milliseconds: json['position']),
      lastWatchTime: DateTime.parse(json['lastWatchTime']),
    );
  }
} 