import 'dart:convert';

import 'package:crypto/crypto.dart';

class ReadingBook {
  const ReadingBook({
    required this.sourceId,
    required this.url,
    required this.name,
    this.author = '',
    this.coverUrl = '',
    this.intro = '',
    this.tocUrl = '',
  });
  final String sourceId, url, name, author, coverUrl, intro, tocUrl;
  String get id => sha256.convert(utf8.encode('$sourceId\n$url')).toString();
  Map<String, dynamic> toJson() => {
    'sourceId': sourceId,
    'url': url,
    'name': name,
    'author': author,
    'coverUrl': coverUrl,
    'intro': intro,
    'tocUrl': tocUrl,
  };
  factory ReadingBook.fromJson(Map<String, dynamic> json) => ReadingBook(
    sourceId: json['sourceId'] as String,
    url: json['url'] as String,
    name: json['name'] as String,
    author: json['author'] as String? ?? '',
    coverUrl: json['coverUrl'] as String? ?? '',
    intro: json['intro'] as String? ?? '',
    tocUrl: json['tocUrl'] as String? ?? '',
  );
}

class ReadingChapter {
  const ReadingChapter({required this.name, required this.url});
  final String name, url;
  Map<String, dynamic> toJson() => {'name': name, 'url': url};
  factory ReadingChapter.fromJson(Map<String, dynamic> json) =>
      ReadingChapter(name: json['name'] as String, url: json['url'] as String);
}
