/// 音乐模式的一级目的地。
enum MusicDestination { discover, library }

/// 一次播放队列来自哪类集合。
enum MusicCollectionKind { searchResults, favorites, history, playlist, queue }

extension MusicDestinationLabel on MusicDestination {
  String get label => switch (this) {
    MusicDestination.discover => '发现',
    MusicDestination.library => '资料库',
  };
}

extension MusicCollectionKindLabel on MusicCollectionKind {
  String get label => switch (this) {
    MusicCollectionKind.searchResults => '搜索结果',
    MusicCollectionKind.favorites => '我的收藏',
    MusicCollectionKind.history => '最近播放',
    MusicCollectionKind.playlist => '歌单',
    MusicCollectionKind.queue => '播放队列',
  };
}
