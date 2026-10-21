import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../../../data/reading/reading_book.dart';
import '../../../data/reading/reading_comic.dart';
import '../../../data/reading/reading_library.dart';
import '../../../data/reading/reading_media_source.dart';
import '../../../services/reading/reading_engine.dart';
import '../../../services/reading/reading_store.dart';
import 'reading_session.dart';

typedef MediaSourceLoader = Future<List<Map<String, dynamic>>> Function();

class ComicReadingSession extends GetxController {
  ComicReadingSession({
    required this.userId,
    required this.currentUserId,
    required this.identities,
    required this.openStore,
    required this.loadSources,
    ReadingEngine? engine,
    Dio? imageDio,
  }) : engine = engine ?? ReadingEngine(),
       _imageDio =
           imageDio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 12),
               receiveTimeout: const Duration(seconds: 20),
             ),
           );

  final String userId;
  final String? Function() currentUserId;
  final Stream<String?> identities;
  final Future<ReadingStore> Function() openStore;
  final MediaSourceLoader loadSources;
  final ReadingEngine engine;
  final Dio _imageDio;
  late final Future<void> ready;
  ReadingStore? _store;
  StreamSubscription<String?>? _auth;
  final sources = <ReadingMediaSource>[].obs;
  final entries = <String, ComicEntry>{}.obs;
  final downloads = <String, ReadingDownload>{}.obs;
  final loading = true.obs, syncing = false.obs, invalidated = false.obs;
  final sourceError = ''.obs;
  final cacheSize = 0.obs;
  final _tokens = <CancelToken>{};
  CancelToken? _downloadToken;
  Future<void>? _downloadRun;
  Timer? _saveTimer;
  int _generation = 0;
  bool _closed = false;

  bool get active =>
      !_closed && !invalidated.value && currentUserId() == userId;
  void check() {
    if (!active) throw StateError('阅读会话已失效，请重新进入');
  }

  @override
  void onInit() {
    super.onInit();
    _auth = identities.listen((id) {
      if (id != userId) invalidate();
    });
    ready = _initialize();
  }

  Future<void> _initialize() async {
    try {
      check();
      final store = await openStore();
      check();
      _store = store;
      final library = await store.read('comics');
      check();
      entries.assignAll({
        for (final value in library['entries'] as List? ?? [])
          if (value is Map)
            ComicEntry.fromJson(Map<String, dynamic>.from(value)).book.id:
                ComicEntry.fromJson(Map<String, dynamic>.from(value)),
      });
      final jobs = await store.read('comicDownloads');
      check();
      downloads.assignAll({
        for (final value in jobs['jobs'] as List? ?? [])
          if (value is Map)
            (value['bookId'] as String): ReadingDownload.fromJson(
              Map<String, dynamic>.from(value),
            ),
      });
      await refreshSources();
      await refreshCacheSize();
    } catch (error) {
      if (active) sourceError.value = ReadingSession.message(error);
    } finally {
      if (active) loading.value = false;
    }
  }

  Future<void> refreshSources() async {
    check();
    if (syncing.value || _store == null) return;
    syncing.value = true;
    final generation = ++_generation;
    try {
      List<Map<String, dynamic>> rows;
      try {
        rows = await loadSources();
        check();
        await _store!.write('mediaSources', {'rows': rows});
      } on SocketException {
        final cached = await _store!.read('mediaSources');
        rows = (cached['rows'] as List? ?? [])
            .map((value) => Map<String, dynamic>.from(value as Map))
            .toList();
      } on TimeoutException {
        final cached = await _store!.read('mediaSources');
        rows = (cached['rows'] as List? ?? [])
            .map((value) => Map<String, dynamic>.from(value as Map))
            .toList();
      }
      check();
      if (generation != _generation) return;
      final accepted = <ReadingMediaSource>[];
      final issues = <String>[];
      for (final row in rows) {
        if (row['enabled'] != true || row['source_type'] != 'comic') continue;
        try {
          accepted.add(ReadingMediaSource.fromRow(row));
        } catch (_) {
          issues.add((row['name'] as String?) ?? '未知漫画源');
        }
      }
      sources.assignAll(accepted);
      sourceError.value = issues.isEmpty ? '' : '${issues.length} 个漫画源与当前版本不兼容';
    } catch (error) {
      if (active && generation == _generation) {
        sources.clear();
        sourceError.value = ReadingSession.message(error);
      }
    } finally {
      if (active && generation == _generation) syncing.value = false;
    }
  }

  ReadingMediaSource? source(String id) =>
      sources.firstWhereOrNull((e) => e.id == id);
  List<ComicEntry> get shelf =>
      entries.values.where((e) => e.onShelf).toList()
        ..sort((a, b) => b.lastRead.compareTo(a.lastRead));
  ComicEntry? get recent {
    final read = entries.values.where((e) => e.position != null).toList()
      ..sort((a, b) => b.lastRead.compareTo(a.lastRead));
    return read.firstOrNull;
  }

  CancelToken token() {
    check();
    final token = CancelToken();
    _tokens.add(token);
    return token;
  }

  void release(CancelToken token) => _tokens.remove(token);
  void _valid(CancelToken token) {
    check();
    if (token.isCancelled) throw token.cancelError!;
  }

  Future<List<ReadingBook>> search(
    String keyword,
    CancelToken token, {
    int page = 1,
  }) async {
    await ready;
    _valid(token);
    final result = <ReadingBook>[];
    for (final src in [...sources]) {
      _valid(token);
      result.addAll(
        await engine.search(
          src.textCompatibleRules,
          keyword,
          token: token,
          page: page,
        ),
      );
    }
    return result;
  }

  Future<ComicEntry> openBook(ReadingBook book, CancelToken token) async {
    await ready;
    _valid(token);
    final existing = entries[book.id];
    final src = source(book.sourceId);
    if (src == null) {
      if (existing != null && existing.chapters.isNotEmpty) return existing;
      throw StateError('漫画源暂不可用');
    }
    try {
      final detail = await engine.detail(
        src.textCompatibleRules,
        book,
        token: token,
      );
      _valid(token);
      final chapters = await engine.chapters(
        src.textCompatibleRules,
        detail,
        token: token,
      );
      _valid(token);
      final entry = (existing ?? ComicEntry(book: book)).copyWith(
        book: detail,
        chapters: chapters,
      );
      entries[book.id] = entry;
      await persist();
      _valid(token);
      return entry;
    } catch (_) {
      _valid(token);
      if (existing != null && existing.chapters.isNotEmpty) return existing;
      rethrow;
    }
  }

  Future<List<String>> pages(
    String bookId,
    ReadingChapter chapter,
    CancelToken token,
  ) async {
    await ready;
    _valid(token);
    final entry = entries[bookId];
    if (entry == null) throw StateError('漫画尚未加入阅读记录');
    final src = source(entry.book.sourceId);
    if (src != null) {
      final cached = await _store!.comicPages(src.id, src.version, chapter.url);
      _valid(token);
      if (cached != null) return cached;
      final urls = await engine.mediaUrls(
        src.textCompatibleRules,
        chapter,
        token: token,
        book: entry.book,
      );
      _valid(token);
      await _store!.cacheComicPages(src.id, src.version, chapter.url, urls);
      _valid(token);
      return urls;
    }
    final old = entry.downloadedChapters[chapter.url];
    if (old != null) {
      final cached = await _store!.comicPages(
        entry.book.sourceId,
        old,
        chapter.url,
      );
      _valid(token);
      if (cached != null) return cached;
    }
    throw StateError('此话尚未缓存，漫画源恢复后可重试');
  }

  Future<File> image(String bookId, String url, CancelToken token) async {
    await ready;
    _valid(token);
    final entry = entries[bookId];
    if (entry == null) throw StateError('找不到漫画');
    final src = source(entry.book.sourceId);
    final versions = <int>{
      if (src != null) src.version,
      ...entry.downloadedChapters.values,
    };
    for (final version in versions) {
      final cached = await _store!.comicImage(
        entry.book.sourceId,
        version,
        url,
      );
      _valid(token);
      if (cached != null) return cached;
    }
    if (src == null) throw StateError('图片尚未缓存，漫画源暂不可用');
    final response = await _imageDio.get<List<int>>(
      url,
      cancelToken: token,
      options: Options(responseType: ResponseType.bytes, headers: src.headers),
      onReceiveProgress: (received, _) {
        if (received > 15 * 1024 * 1024 && !token.isCancelled) token.cancel();
      },
    );
    _valid(token);
    final bytes = response.data ?? [];
    if (bytes.isEmpty ||
        bytes.length > 15 * 1024 * 1024 ||
        !(response.headers.value('content-type') ?? '')
            .toLowerCase()
            .startsWith('image/')) {
      throw StateError('图片响应无效或过大');
    }
    await _store!.cacheComicImage(src.id, src.version, url, bytes);
    _valid(token);
    return (await _store!.comicImage(src.id, src.version, url))!;
  }

  void position(String bookId, ComicPosition value) {
    if (!active || !entries.containsKey(bookId)) return;
    entries[bookId] = entries[bookId]!.copyWith(
      position: value,
      lastRead: DateTime.now().millisecondsSinceEpoch,
    );
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 350), () {
      unawaited(persist());
    });
  }

  Future<void> setShelf(String bookId, bool value) async {
    check();
    final entry = entries[bookId];
    if (entry == null) return;
    entries[bookId] = entry.copyWith(onShelf: value);
    await persist();
  }

  Future<void> persist() async {
    _saveTimer?.cancel();
    final store = _store;
    if (store == null) return;
    await store.write('comics', {
      'entries': entries.values.map((e) => e.toJson()).toList(),
    });
  }

  Future<void> downloadChapter(String bookId, ReadingChapter chapter) async {
    check();
    await pauseDownload();
    final token = this.token();
    _downloadToken = token;
    final id = '$bookId|${chapter.url}';
    final run = () async {
      var completed = 0;
      var total = 0;
      try {
        final urls = await pages(bookId, chapter, token);
        total = urls.length;
        for (final url in urls) {
          _valid(token);
          await image(bookId, url, token);
          completed++;
          downloads[id] = ReadingDownload(
            bookId: id,
            status: 'running',
            completed: completed,
            total: total,
          );
          await _persistDownloads();
        }
        final src = source(entries[bookId]!.book.sourceId);
        if (src != null) {
          entries[bookId] = entries[bookId]!.copyWith(
            downloadedChapters: {
              ...entries[bookId]!.downloadedChapters,
              chapter.url: src.version,
            },
          );
          await persist();
        }
        downloads[id] = ReadingDownload(
          bookId: id,
          status: 'completed',
          completed: completed,
          total: total,
        );
      } catch (error) {
        downloads[id] = ReadingDownload(
          bookId: id,
          status: token.isCancelled || !active ? 'paused' : 'failed',
          completed: completed,
          total: total,
          message: token.isCancelled ? '' : ReadingSession.message(error),
        );
      } finally {
        await _persistDownloads();
        if (active) await refreshCacheSize();
        release(token);
        if (identical(_downloadToken, token)) _downloadToken = null;
      }
    }();
    _downloadRun = run;
    unawaited(
      run.whenComplete(() {
        if (identical(_downloadRun, run)) _downloadRun = null;
      }),
    );
  }

  Future<void> _persistDownloads() async {
    final store = _store;
    if (store == null) return;
    await store.write('comicDownloads', {
      'jobs': downloads.values.map((e) => e.toJson()).toList(),
    });
  }

  Future<void> pauseDownload() async {
    final token = _downloadToken;
    if (token != null && !token.isCancelled) token.cancel();
    await _downloadRun;
  }

  Future<void> resumeDownload(String id) async {
    check();
    final divider = id.indexOf('|');
    if (divider <= 0) throw StateError('下载记录无效');
    final bookId = id.substring(0, divider);
    final chapterUrl = id.substring(divider + 1);
    final chapter = entries[bookId]?.chapters.firstWhereOrNull(
      (e) => e.url == chapterUrl,
    );
    if (chapter == null) throw StateError('下载章节已不存在');
    await downloadChapter(bookId, chapter);
  }

  Future<void> refreshCacheSize() async {
    final bytes = await _store?.comicCacheBytes() ?? 0;
    if (active) cacheSize.value = bytes;
  }

  Future<void> clearCache() async {
    check();
    for (final token in _tokens.toList()) {
      if (!token.isCancelled) token.cancel();
    }
    await pauseDownload();
    check();
    await _store!.clearComicCache();
    check();
    for (final entry in entries.values.toList()) {
      entries[entry.book.id] = entry.copyWith(downloadedChapters: {});
    }
    downloads.clear();
    await persist();
    await _persistDownloads();
    await refreshCacheSize();
  }

  void invalidate() {
    if (invalidated.value) return;
    invalidated.value = true;
    _generation++;
    _saveTimer?.cancel();
    for (final token in _tokens.toList()) {
      if (!token.isCancelled) token.cancel();
    }
    engine.close();
    _imageDio.close(force: true);
    unawaited(persist());
  }

  @override
  void onClose() {
    invalidate();
    _closed = true;
    unawaited(_auth?.cancel() ?? Future.value());
    super.onClose();
  }
}
