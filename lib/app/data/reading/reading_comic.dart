import 'reading_book.dart';

class ComicPosition {
  const ComicPosition({
    required this.chapterUrl,
    this.imageIndex = 0,
    this.fraction = 0,
  });
  final String chapterUrl;
  final int imageIndex;
  final double fraction;
  Map<String, dynamic> toJson() => {
    'chapterUrl': chapterUrl,
    'imageIndex': imageIndex,
    'fraction': fraction,
  };
  factory ComicPosition.fromJson(Map<String, dynamic> json) => ComicPosition(
    chapterUrl: json['chapterUrl'] as String,
    imageIndex: (json['imageIndex'] as num? ?? 0).toInt().clamp(0, 100000),
    fraction: (json['fraction'] as num? ?? 0).toDouble().clamp(0, 1),
  );
}

class ComicEntry {
  const ComicEntry({
    required this.book,
    this.chapters = const [],
    this.position,
    this.onShelf = false,
    this.lastRead = 0,
    this.downloadedChapters = const {},
  });
  final ReadingBook book;
  final List<ReadingChapter> chapters;
  final ComicPosition? position;
  final bool onShelf;
  final int lastRead;
  final Map<String, int> downloadedChapters;
  ComicEntry copyWith({
    ReadingBook? book,
    List<ReadingChapter>? chapters,
    ComicPosition? position,
    bool? onShelf,
    int? lastRead,
    Map<String, int>? downloadedChapters,
  }) => ComicEntry(
    book: book ?? this.book,
    chapters: chapters ?? this.chapters,
    position: position ?? this.position,
    onShelf: onShelf ?? this.onShelf,
    lastRead: lastRead ?? this.lastRead,
    downloadedChapters: downloadedChapters ?? this.downloadedChapters,
  );
  Map<String, dynamic> toJson() => {
    'book': book.toJson(),
    'chapters': chapters.map((e) => e.toJson()).toList(),
    'position': position?.toJson(),
    'onShelf': onShelf,
    'lastRead': lastRead,
    'downloadedChapters': downloadedChapters,
  };
  factory ComicEntry.fromJson(Map<String, dynamic> json) => ComicEntry(
    book: ReadingBook.fromJson(Map<String, dynamic>.from(json['book'] as Map)),
    chapters: (json['chapters'] as List? ?? [])
        .map(
          (e) => ReadingChapter.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList(),
    position: json['position'] is Map
        ? ComicPosition.fromJson(
            Map<String, dynamic>.from(json['position'] as Map),
          )
        : null,
    onShelf: json['onShelf'] == true,
    lastRead: (json['lastRead'] as num? ?? 0).toInt(),
    downloadedChapters: Map<String, dynamic>.from(
      json['downloadedChapters'] as Map? ?? {},
    ).map((key, value) => MapEntry(key, (value as num).toInt())),
  );
}
