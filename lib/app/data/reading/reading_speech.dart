import 'package:characters/characters.dart';

class ReadingSpeechPosition {
  const ReadingSpeechPosition({
    required this.bookId,
    required this.chapterUrl,
    this.paragraph = 0,
    this.offset = 0,
  });

  final String bookId, chapterUrl;
  final int paragraph, offset;

  Map<String, dynamic> toJson() => {
    'bookId': bookId,
    'chapterUrl': chapterUrl,
    'paragraph': paragraph,
    'offset': offset,
  };

  factory ReadingSpeechPosition.fromJson(Map<String, dynamic> json) =>
      ReadingSpeechPosition(
        bookId: json['bookId'] as String,
        chapterUrl: json['chapterUrl'] as String,
        paragraph: (json['paragraph'] as num? ?? 0).toInt().clamp(0, 1000000),
        offset: (json['offset'] as num? ?? 0).toInt().clamp(0, 2000000),
      );
}

enum ReadingSpeechMode { online, system }

class ReadingSpeechSettings {
  const ReadingSpeechSettings({
    this.rate = .5,
    this.voice = const {},
    this.mode = ReadingSpeechMode.online,
    this.onlineRate = 1,
  });

  final double rate, onlineRate;
  final Map<String, String> voice;
  final ReadingSpeechMode mode;
  bool get isOnline => mode == ReadingSpeechMode.online;
  double get activeRate => isOnline ? onlineRate : rate;

  ReadingSpeechSettings copyWith({
    double? rate,
    Map<String, String>? voice,
    ReadingSpeechMode? mode,
    double? onlineRate,
  }) => ReadingSpeechSettings(
    rate: rate ?? this.rate,
    voice: voice ?? this.voice,
    mode: mode ?? this.mode,
    onlineRate: onlineRate ?? this.onlineRate,
  );

  Map<String, dynamic> toJson() => {
    'rate': rate,
    'voice': voice,
    'mode': mode.name,
    'onlineRate': onlineRate,
  };

  factory ReadingSpeechSettings.fromJson(Map<String, dynamic> json) =>
      ReadingSpeechSettings(
        rate: (json['rate'] as num? ?? .5).toDouble().clamp(.25, .9),
        onlineRate: (json['onlineRate'] as num? ?? 1).toDouble().clamp(.5, 2),
        mode: json['mode'] == 'system'
            ? ReadingSpeechMode.system
            : ReadingSpeechMode.online,
        voice: (json['voice'] as Map? ?? {}).map(
          (key, value) => MapEntry(key.toString(), value.toString()),
        ),
      );
}

class ReadingSpeechChunk {
  const ReadingSpeechChunk(this.paragraph, this.start, this.end, this.text);

  final int paragraph, start, end;
  final String text;
}

/// 片段索引始终采用 Dart 字符串的 UTF-16 偏移，与视觉阅读位置一致。
List<ReadingSpeechChunk> splitReadingSpeech(
  List<String> paragraphs, {
  int maxLength = 180,
}) {
  if (maxLength < 2) throw ArgumentError.value(maxLength, 'maxLength');
  final chunks = <ReadingSpeechChunk>[];
  for (var p = 0; p < paragraphs.length; p++) {
    final text = paragraphs[p];
    final graphemes = text.characters.toList();
    final ends = <int>[];
    var offset = 0;
    for (final grapheme in graphemes) {
      offset += grapheme.length;
      ends.add(offset);
    }
    var first = 0;
    while (first < graphemes.length) {
      final start = first == 0 ? 0 : ends[first - 1];
      var last = first;
      while (last + 1 < graphemes.length &&
          ends[last + 1] - start <= maxLength) {
        last++;
      }
      if (last + 1 < graphemes.length) {
        for (var index = last; index > first; index--) {
          if (ends[index] - start > maxLength ~/ 2 &&
              '。！？!?；;，,'.contains(graphemes[index])) {
            last = index;
            break;
          }
        }
      }
      final end = ends[last];
      chunks.add(ReadingSpeechChunk(p, start, end, text.substring(start, end)));
      first = last + 1;
    }
  }
  return chunks;
}

/// 在线接口只有音频，没有字级时间戳；按播放比例估算字素位置。
/// 返回字素起点，避免落在代理对中间或提前越过片段末尾。
class ReadingSpeechTiming {
  ReadingSpeechTiming(String text) {
    var offset = 0;
    for (final grapheme in text.characters) {
      _starts.add(offset);
      offset += grapheme.length;
    }
  }
  final _starts = <int>[];
  int offsetAt(Duration position, Duration duration) {
    if (_starts.isEmpty || duration.inMicroseconds <= 0) return 0;
    final ratio = (position.inMicroseconds / duration.inMicroseconds).clamp(
      0.0,
      1.0,
    );
    return _starts[(ratio * _starts.length).floor().clamp(
      0,
      _starts.length - 1,
    )];
  }
}
