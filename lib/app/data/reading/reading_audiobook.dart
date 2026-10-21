import 'reading_book.dart';

class AudiobookPosition {
  const AudiobookPosition({required this.chapterUrl, this.milliseconds = 0});
  final String chapterUrl;
  final int milliseconds;
  Map<String, dynamic> toJson() => {
    'chapterUrl': chapterUrl,
    'milliseconds': milliseconds,
  };
  factory AudiobookPosition.fromJson(Map<String, dynamic> json) =>
      AudiobookPosition(
        chapterUrl: json['chapterUrl'] as String,
        milliseconds: (json['milliseconds'] as num? ?? 0).toInt().clamp(
          0,
          1000000000,
        ),
      );
}

class AudiobookEntry {
  const AudiobookEntry({
    required this.book,
    this.chapters = const [],
    this.position,
    this.onShelf = false,
    this.lastPlayed = 0,
    this.downloadedChapters = const {},
  });
  final ReadingBook book;
  final List<ReadingChapter> chapters;
  final AudiobookPosition? position;
  final bool onShelf;
  final int lastPlayed;
  final Map<String, int> downloadedChapters;
  AudiobookEntry copyWith({
    ReadingBook? book,
    List<ReadingChapter>? chapters,
    AudiobookPosition? position,
    bool? onShelf,
    int? lastPlayed,
    Map<String, int>? downloadedChapters,
  }) => AudiobookEntry(
    book: book ?? this.book,
    chapters: chapters ?? this.chapters,
    position: position ?? this.position,
    onShelf: onShelf ?? this.onShelf,
    lastPlayed: lastPlayed ?? this.lastPlayed,
    downloadedChapters: downloadedChapters ?? this.downloadedChapters,
  );
  Map<String, dynamic> toJson() => {
    'book': book.toJson(),
    'chapters': chapters.map((chapter) => chapter.toJson()).toList(),
    'position': position?.toJson(),
    'onShelf': onShelf,
    'lastPlayed': lastPlayed,
    'downloadedChapters': downloadedChapters,
  };
  factory AudiobookEntry.fromJson(Map<String, dynamic> json) => AudiobookEntry(
    book: ReadingBook.fromJson(Map<String, dynamic>.from(json['book'] as Map)),
    chapters: (json['chapters'] as List? ?? [])
        .map(
          (value) =>
              ReadingChapter.fromJson(Map<String, dynamic>.from(value as Map)),
        )
        .toList(),
    position: json['position'] is Map
        ? AudiobookPosition.fromJson(
            Map<String, dynamic>.from(json['position'] as Map),
          )
        : null,
    onShelf: json['onShelf'] == true,
    lastPlayed: (json['lastPlayed'] as num? ?? 0).toInt(),
    downloadedChapters: Map<String, dynamic>.from(
      json['downloadedChapters'] as Map? ?? {},
    ).map((key, value) => MapEntry(key, (value as num).toInt())),
  );
}
