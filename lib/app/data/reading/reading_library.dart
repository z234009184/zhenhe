import 'reading_book.dart';

class ReadingPosition {
  const ReadingPosition({
    required this.chapterUrl,
    this.paragraph = 0,
    this.offset = 0,
  });
  final String chapterUrl;
  final int paragraph, offset;
  Map<String, dynamic> toJson() => {
    'chapterUrl': chapterUrl,
    'paragraph': paragraph,
    'offset': offset,
  };
  factory ReadingPosition.fromJson(Map<String, dynamic> json) =>
      ReadingPosition(
        chapterUrl: json['chapterUrl'] as String,
        paragraph: (json['paragraph'] as num? ?? 0).toInt().clamp(0, 1000000),
        offset: (json['offset'] as num? ?? 0).toInt().clamp(0, 2000000),
      );
}

class ReadingBookmark {
  const ReadingBookmark(this.position, this.label);
  final ReadingPosition position;
  final String label;
  String get id =>
      '${position.chapterUrl}:${position.paragraph}:${position.offset}';
  Map<String, dynamic> toJson() => {
    'position': position.toJson(),
    'label': label,
  };
  factory ReadingBookmark.fromJson(Map<String, dynamic> json) =>
      ReadingBookmark(
        ReadingPosition.fromJson(
          Map<String, dynamic>.from(json['position'] as Map),
        ),
        json['label'] as String,
      );
}

class ReadingEntry {
  const ReadingEntry({
    required this.book,
    this.chapters = const [],
    this.onShelf = false,
    this.position,
    this.lastRead = 0,
    this.bookmarks = const [],
    this.cachedVersions = const {},
  });
  final ReadingBook book;
  final List<ReadingChapter> chapters;
  final bool onShelf;
  final ReadingPosition? position;
  final int lastRead;
  final List<ReadingBookmark> bookmarks;
  final Map<String, int> cachedVersions;
  ReadingEntry copyWith({
    ReadingBook? book,
    List<ReadingChapter>? chapters,
    bool? onShelf,
    ReadingPosition? position,
    int? lastRead,
    List<ReadingBookmark>? bookmarks,
    Map<String, int>? cachedVersions,
  }) => ReadingEntry(
    book: book ?? this.book,
    chapters: chapters ?? this.chapters,
    onShelf: onShelf ?? this.onShelf,
    position: position ?? this.position,
    lastRead: lastRead ?? this.lastRead,
    bookmarks: bookmarks ?? this.bookmarks,
    cachedVersions: cachedVersions ?? this.cachedVersions,
  );
  Map<String, dynamic> toJson() => {
    'book': book.toJson(),
    'chapters': chapters.map((c) => c.toJson()).toList(),
    'onShelf': onShelf,
    'position': position?.toJson(),
    'lastRead': lastRead,
    'bookmarks': bookmarks.map((b) => b.toJson()).toList(),
    'cachedVersions': cachedVersions,
  };
  factory ReadingEntry.fromJson(Map<String, dynamic> j) => ReadingEntry(
    book: ReadingBook.fromJson(Map<String, dynamic>.from(j['book'] as Map)),
    chapters: (j['chapters'] as List? ?? [])
        .map(
          (c) => ReadingChapter.fromJson(Map<String, dynamic>.from(c as Map)),
        )
        .toList(),
    onShelf: j['onShelf'] == true,
    position: j['position'] is Map
        ? ReadingPosition.fromJson(
            Map<String, dynamic>.from(j['position'] as Map),
          )
        : null,
    lastRead: (j['lastRead'] as num? ?? 0).toInt(),
    bookmarks: (j['bookmarks'] as List? ?? [])
        .map(
          (b) => ReadingBookmark.fromJson(Map<String, dynamic>.from(b as Map)),
        )
        .toList(),
    cachedVersions: Map<String, dynamic>.from(
      j['cachedVersions'] as Map? ?? {},
    ).map((k, v) => MapEntry(k, (v as num).toInt())),
  );
}

class ReadingSettings {
  static const modes = {'paged', 'cover', 'simulation', 'slide', 'scroll'};
  static const defaultMode = 'simulation';

  const ReadingSettings({
    this.fontSize = 20,
    this.lineHeight = 1.8,
    this.margin = 24,
    this.palette = 'system',
    this.readingMode = defaultMode,
  });
  final double fontSize, lineHeight, margin;
  final String palette, readingMode;
  bool get isPaged => readingMode != 'scroll';
  ReadingSettings copyWith({
    double? fontSize,
    double? lineHeight,
    double? margin,
    String? palette,
    String? readingMode,
  }) => ReadingSettings(
    fontSize: fontSize ?? this.fontSize,
    lineHeight: lineHeight ?? this.lineHeight,
    margin: margin ?? this.margin,
    palette: palette ?? this.palette,
    readingMode: readingMode ?? this.readingMode,
  );
  Map<String, dynamic> toJson() => {
    'fontSize': fontSize,
    'lineHeight': lineHeight,
    'margin': margin,
    'palette': palette,
    'readingMode': readingMode,
  };
  factory ReadingSettings.fromJson(Map<String, dynamic> j) => ReadingSettings(
    readingMode: modes.contains(j['readingMode'])
        ? j['readingMode'] as String
        : defaultMode,
    fontSize: (j['fontSize'] as num? ?? 20).toDouble().clamp(14, 32),
    lineHeight: (j['lineHeight'] as num? ?? 1.8).toDouble().clamp(1.3, 2.5),
    margin: (j['margin'] as num? ?? 24).toDouble().clamp(12, 48),
    palette: {'system', 'light', 'paper', 'dark'}.contains(j['palette'])
        ? j['palette'] as String
        : 'system',
  );
}

class ReadingDownload {
  const ReadingDownload({
    required this.bookId,
    this.status = 'paused',
    this.completed = 0,
    this.total = 0,
    this.message = '',
  });
  final String bookId, status, message;
  final int completed, total;
  Map<String, dynamic> toJson() => {
    'bookId': bookId,
    'status': status,
    'completed': completed,
    'total': total,
    'message': message,
  };
  factory ReadingDownload.fromJson(Map<String, dynamic> j) => ReadingDownload(
    bookId: j['bookId'] as String,
    status: j['status'] == 'running'
        ? 'paused'
        : j['status'] as String? ?? 'paused',
    completed: (j['completed'] as num? ?? 0).toInt(),
    total: (j['total'] as num? ?? 0).toInt(),
    message: j['message'] as String? ?? '',
  );
}
