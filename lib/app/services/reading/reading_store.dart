import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// 阅读独立数据区；用户 ID 固定，不随全局账号变动而改变写入目标。
class ReadingStore {
  ReadingStore._(this.directory, this.userId);
  final Directory directory;
  final String userId;
  // 快速退出再进入时，同一账号的新旧 Store 也必须共享写入顺序。
  static final _pendingWrites = <String, Future<void>>{};
  Future<void> get _writes => _pendingWrites[directory.path] ?? Future.value();

  static Future<ReadingStore> open(Directory root, String userId) async {
    if (userId.isEmpty) throw StateError('阅读需要登录');
    final partition = sha256.convert(utf8.encode(userId)).toString();
    final directory = Directory('${root.path}/reading_v1/$partition');
    await directory.create(recursive: true);
    return ReadingStore._(directory, userId);
  }

  Future<Map<String, dynamic>> read(String key) async {
    _validateKey(key);
    await _writes;
    final file = File('${directory.path}/$key.json');
    if (!await file.exists()) return {};
    try {
      final json =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      if (json['schemaVersion'] != 1 || json['data'] is! Map) {
        throw const FormatException();
      }
      return Map<String, dynamic>.from(json['data'] as Map);
    } catch (_) {
      // 保留原文件，不通过清空用户数据“恢复”。
      throw const FormatException('阅读本地数据无法读取，原文件已保留');
    }
  }

  Future<void> write(String key, Map<String, dynamic> value) {
    _validateKey(key);
    final bytes = utf8.encode(jsonEncode({'schemaVersion': 1, 'data': value}));
    return _enqueue(() async {
      final temp = File('${directory.path}/$key.json.tmp');
      await temp.writeAsBytes(bytes, flush: true);
      await temp.rename('${directory.path}/$key.json');
    });
  }

  String _chapterKey(String sourceId, int version, String url) =>
      sha256.convert(utf8.encode('$sourceId\n$version\n$url')).toString();

  Future<String?> chapter(String sourceId, int version, String url) async {
    await _writes;
    final file = File(
      '${directory.path}/chapters/${_chapterKey(sourceId, version, url)}.txt',
    );
    return await file.exists() ? file.readAsString() : null;
  }

  Future<void> cacheChapter(
    String sourceId,
    int version,
    String url,
    String content,
  ) {
    return _enqueue(() async {
      final dir = Directory('${directory.path}/chapters');
      await dir.create(recursive: true);
      final path = '${dir.path}/${_chapterKey(sourceId, version, url)}.txt';
      await File('$path.tmp').writeAsString(content, flush: true);
      await File('$path.tmp').rename(path);
    });
  }

  Future<int> cacheBytes() async {
    await _writes;
    final dir = Directory('${directory.path}/chapters');
    if (!await dir.exists()) return 0;
    var size = 0;
    await for (final file in dir.list(followLinks: false)) {
      if (file is File) size += await file.length();
    }
    return size;
  }

  Future<void> clearChapterCache() => _enqueue(() async {
    final dir = Directory('${directory.path}/chapters');
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  String _comicKey(String sourceId, int version, String url) =>
      sha256.convert(utf8.encode('$sourceId\n$version\n$url')).toString();

  Future<List<String>?> comicPages(
    String sourceId,
    int version,
    String chapterUrl,
  ) async {
    await _writes;
    final file = File(
      '${directory.path}/comic_pages/${_comicKey(sourceId, version, chapterUrl)}.json',
    );
    if (!await file.exists()) return null;
    final value = jsonDecode(await file.readAsString());
    if (value is! List || value.any((item) => item is! String)) {
      throw const FormatException('漫画缓存目录损坏，原文件已保留');
    }
    return value.cast<String>();
  }

  Future<void> cacheComicPages(
    String sourceId,
    int version,
    String chapterUrl,
    List<String> urls,
  ) => _enqueue(() async {
    final folder = Directory('${directory.path}/comic_pages');
    await folder.create(recursive: true);
    final path =
        '${folder.path}/${_comicKey(sourceId, version, chapterUrl)}.json';
    await File('$path.tmp').writeAsString(jsonEncode(urls), flush: true);
    await File('$path.tmp').rename(path);
  });

  Future<File?> comicImage(String sourceId, int version, String url) async {
    await _writes;
    final file = File(
      '${directory.path}/comic_images/${_comicKey(sourceId, version, url)}.bin',
    );
    return await file.exists() ? file : null;
  }

  Future<void> cacheComicImage(
    String sourceId,
    int version,
    String url,
    List<int> bytes,
  ) => _enqueue(() async {
    final folder = Directory('${directory.path}/comic_images');
    await folder.create(recursive: true);
    final path = '${folder.path}/${_comicKey(sourceId, version, url)}.bin';
    await File('$path.tmp').writeAsBytes(bytes, flush: true);
    await File('$path.tmp').rename(path);
  });

  Future<int> comicCacheBytes() async {
    await _writes;
    var bytes = 0;
    for (final name in ['comic_images', 'comic_pages']) {
      final folder = Directory('${directory.path}/$name');
      if (!await folder.exists()) continue;
      await for (final item in folder.list(followLinks: false)) {
        if (item is File) bytes += await item.length();
      }
    }
    return bytes;
  }

  Future<void> clearComicCache() => _enqueue(() async {
    for (final name in ['comic_images', 'comic_pages']) {
      final folder = Directory('${directory.path}/$name');
      if (await folder.exists()) await folder.delete(recursive: true);
    }
  });

  String _audioKey(String sourceId, int version, String chapterUrl) => sha256
      .convert(utf8.encode('$sourceId\n$version\n$chapterUrl'))
      .toString();

  Future<File?> audioChapter(
    String sourceId,
    int version,
    String chapterUrl,
  ) async {
    await _writes;
    final file = File(
      '${directory.path}/audio_chapters/${_audioKey(sourceId, version, chapterUrl)}.audio',
    );
    return await file.exists() ? file : null;
  }

  Future<void> cacheAudioChapter(
    String sourceId,
    int version,
    String chapterUrl,
    List<int> bytes,
  ) => _enqueue(() async {
    final folder = Directory('${directory.path}/audio_chapters');
    await folder.create(recursive: true);
    final path =
        '${folder.path}/${_audioKey(sourceId, version, chapterUrl)}.audio';
    await File('$path.tmp').writeAsBytes(bytes, flush: true);
    await File('$path.tmp').rename(path);
  });

  Future<int> audioCacheBytes() async {
    await _writes;
    final folder = Directory('${directory.path}/audio_chapters');
    if (!await folder.exists()) return 0;
    var bytes = 0;
    await for (final item in folder.list(followLinks: false)) {
      if (item is File) bytes += await item.length();
    }
    return bytes;
  }

  Future<void> clearAudioCache() => _enqueue(() async {
    final folder = Directory('${directory.path}/audio_chapters');
    if (await folder.exists()) await folder.delete(recursive: true);
  });

  Future<void> _enqueue(Future<void> Function() action) {
    final result = _writes.then((_) => action());
    // 一次失败不能堵塞后续重试，调用方仍收到本次错误。
    final tail = result.catchError((Object _) {});
    _pendingWrites[directory.path] = tail;
    tail.then((_) {
      if (identical(_pendingWrites[directory.path], tail)) {
        _pendingWrites.remove(directory.path);
      }
    });
    return result;
  }

  static void _validateKey(String key) {
    if (!{
      'sources',
      'library',
      'settings',
      'downloads',
      'mediaSources',
      'comics',
      'comicDownloads',
      'audiobooks',
      'audioDownloads',
      'audioPlayback',
      'speechSettings',
      'speechPositions',
    }.contains(key)) {
      throw ArgumentError('未知阅读存储分区');
    }
  }
}
