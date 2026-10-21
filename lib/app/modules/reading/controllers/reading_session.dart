import 'dart:async';

import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../data/reading/reading_book.dart';
import '../../../data/reading/reading_library.dart';
import '../../../data/reading/reading_source.dart';
import '../../../services/reading/reading_engine.dart';
import '../../../services/reading/reading_rule_parser.dart';
import '../../../services/reading/reading_source_repository.dart';
import '../../../services/reading/reading_store.dart';
import '../../../services/reading/reading_site_session_service.dart';
import '../../../services/reading/reading_site_cookie_bridge.dart';
import '../../../services/reading/reading_web_page_client.dart';

/// 一次阅读模块会话只属于一个登录账号；离开模块后保留文件，释放全部运行资源。
class ReadingSession extends GetxController {
  ReadingSession({
    required this.userId,
    required this.openStore,
    required this.loader,
    required this.currentUserId,
    required this.identities,
    ReadingEngine? engine,
    ReadingSiteSessionService? siteSessions,
  }) {
    this.siteSessions =
        siteSessions ??
        ReadingSiteSessionService(
          userId: userId,
          currentUserId: currentUserId,
          storage: ReadingMemorySecretStore(),
        );
    webPageClient = ReadingWebPageClient();
    this.engine =
        engine ??
        ReadingEngine(
          siteSessions: this.siteSessions,
          webPageLoader: webPageClient.load,
          recoverSiteSession: (source) async {
            final sync = _siteSyncs.putIfAbsent(
              source.id,
              () => cookieBridge.capture(source, this.siteSessions),
            );
            try {
              await sync;
            } catch (_) {
              _siteSyncs.remove(source.id);
              rethrow;
            }
            return this.siteSessions.hasSession(source);
          },
        );
  }
  final String userId;
  final Future<ReadingStore> Function() openStore;
  final ReadingSourceLoader loader;
  final String? Function() currentUserId;
  final Stream<String?> identities;
  late final ReadingEngine engine;
  late final ReadingSiteSessionService siteSessions;
  late final ReadingWebPageClient webPageClient;
  final ReadingSiteCookieBridge cookieBridge = const ReadingSiteCookieBridge();
  late final Future<void> ready;
  ReadingStore? _store;
  ReadingSourceRepository? _repository;
  StreamSubscription<String?>? _auth;
  final entries = <String, ReadingEntry>{}.obs;
  final sources = <ReadingSource>[].obs;
  final settings = const ReadingSettings().obs;
  final downloads = <String, ReadingDownload>{}.obs;
  final loading = true.obs,
      syncing = false.obs,
      invalidated = false.obs,
      fromCache = false.obs;
  final error = ''.obs, sourceError = ''.obs;
  final rejectedSources = 0.obs, cacheSize = 0.obs;
  final compatibilityIssues = <String>[].obs;
  final _tokens = <CancelToken>{};
  final _siteSyncs = <String, Future<int>>{};
  int _cacheEpoch = 0;
  bool _clearingCache = false;
  bool _closed = false, _initialized = false;
  CancelToken? _downloadToken;
  Future<void>? _downloadRun;
  int _downloadCommand = 0;
  Timer? _saveTimer;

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
      final library = await store.read('library');
      check();
      entries.assignAll(
        (library['entries'] as List? ?? [])
            .map(
              (j) => ReadingEntry.fromJson(Map<String, dynamic>.from(j as Map)),
            )
            .fold<Map<String, ReadingEntry>>(
              {},
              (map, e) => map..[e.book.id] = e,
            ),
      );
      settings.value = ReadingSettings.fromJson(await store.read('settings'));
      check();
      final saved = await store.read('downloads');
      check();
      for (final value in (saved['jobs'] as List? ?? [])) {
        final job = ReadingDownload.fromJson(
          Map<String, dynamic>.from(value as Map),
        );
        if (entries.containsKey(job.bookId)) downloads[job.bookId] = job;
      }
      _repository = ReadingSourceRepository(
        store: store,
        load: loader,
        currentUserId: currentUserId,
      );
      _initialized = true;
      await refreshSources();
      check();
      await refreshCacheSize();
    } catch (e) {
      if (active) error.value = message(e);
    } finally {
      if (active) loading.value = false;
    }
  }

  Future<void> refreshSources() async {
    check();
    if (_repository == null || syncing.value) return;
    syncing.value = true;
    sourceError.value = '';
    try {
      final snapshot = await _repository!.sync();
      check();
      sources.assignAll(snapshot.sources);
      fromCache.value = snapshot.fromCache;
      rejectedSources.value = snapshot.rejectedCount;
      compatibilityIssues.assignAll(snapshot.issues);
    } catch (e) {
      if (active) {
        sourceError.value = message(e);
        // 服务端权限或 schema 错误不继续暴露旧的在线源。
        sources.clear();
      }
    } finally {
      if (active) syncing.value = false;
    }
  }

  ReadingSource? source(String id) =>
      sources.firstWhereOrNull((s) => s.id == id);

  Future<int> captureSiteLogin(ReadingSource source) async {
    check();
    final count = await cookieBridge.capture(source, siteSessions);
    _siteSyncs[source.id] = Future.value(count);
    check();
    return count;
  }

  Future<void> logoutSite(ReadingSource source) async {
    check();
    await cookieBridge.logout(source, siteSessions);
    _siteSyncs[source.id] = Future.value(0);
    check();
  }

  List<ReadingEntry> get shelf =>
      entries.values.where((e) => e.onShelf).toList()
        ..sort((a, b) => b.lastRead.compareTo(a.lastRead));
  ReadingEntry? get recent {
    final all = entries.values.where((e) => e.position != null).toList()
      ..sort((a, b) => b.lastRead.compareTo(a.lastRead));
    return all.firstOrNull;
  }

  CancelToken token() {
    check();
    final t = CancelToken();
    _tokens.add(t);
    return t;
  }

  void release(CancelToken token) => _tokens.remove(token);
  void _checkToken(CancelToken token) {
    check();
    if (token.isCancelled) throw token.cancelError!;
  }

  Future<ReadingEntry> openBook(ReadingBook book, CancelToken token) async {
    await ready;
    _checkToken(token);
    final existing = entries[book.id];
    final src = source(book.sourceId);
    if (src == null) {
      if (existing != null && existing.chapters.isNotEmpty) return existing;
      throw StateError('该书源暂不可用，请刷新书源后重试');
    }
    try {
      final detail = await engine.detail(src, book, token: token);
      _checkToken(token);
      final chapters = await engine.chapters(src, detail, token: token);
      _checkToken(token);
      // 更新目录时保留本地阅读位置及书签，不用旧索引裁剪成另一章节。
      final entry = (entries[book.id] ?? ReadingEntry(book: book)).copyWith(
        book: detail,
        chapters: chapters,
      );
      entries[book.id] = entry;
      await persistLibrary();
      _checkToken(token);
      return entry;
    } catch (e) {
      _checkToken(token);
      if (existing != null && existing.chapters.isNotEmpty) return existing;
      rethrow;
    }
  }

  Future<void> setShelf(String id, bool value) async {
    check();
    final entry = entries[id];
    if (entry == null) return;
    entries[id] = entry.copyWith(onShelf: value);
    await persistLibrary();
  }

  void position(String id, ReadingPosition value) {
    if (!active || !entries.containsKey(id)) return;
    entries[id] = entries[id]!.copyWith(
      position: value,
      lastRead: DateTime.now().millisecondsSinceEpoch,
    );
    _saveTimer?.cancel();
    _saveTimer = Timer(
      const Duration(milliseconds: 350),
      () => unawaited(persistLibrary().catchError(report)),
    );
  }

  Future<void> toggleBookmark(String id, ReadingBookmark bookmark) async {
    check();
    final entry = entries[id];
    if (entry == null) return;
    final values = [...entry.bookmarks];
    if (values.any((b) => b.id == bookmark.id)) {
      values.removeWhere((b) => b.id == bookmark.id);
    } else {
      values.add(bookmark);
    }
    entries[id] = entry.copyWith(bookmarks: values);
    await persistLibrary();
  }

  Future<void> setSettings(ReadingSettings value) async {
    check();
    settings.value = value;
    await _store!.write('settings', value.toJson());
  }

  Future<void> persistLibrary() async {
    _saveTimer?.cancel();
    // 允许关闭时将已捕获的原账号状态刷入原账号目录。
    if (!_initialized || _store == null) return;
    await _store!.write('library', {
      'entries': entries.values.map((e) => e.toJson()).toList(),
    });
  }

  Future<void> _persistDownloads() async {
    if (_store == null) return;
    await _store!.write('downloads', {
      'jobs': downloads.values.map((e) => e.toJson()).toList(),
    });
  }

  Future<String> content(
    String id,
    ReadingChapter chapter,
    CancelToken token,
  ) async {
    _checkToken(token);
    if (_clearingCache) throw StateError('缓存正在清理，请稍后重试');
    final store = _store!;
    final entry = entries[id];
    if (entry == null) throw StateError('找不到本地书籍');
    final epoch = _cacheEpoch;
    final src = source(entry.book.sourceId);
    final oldVersion = entry.cachedVersions[chapter.url];
    if (src != null) {
      final cached = await store.chapter(src.id, src.version, chapter.url);
      _checkToken(token);
      if (cached != null) {
        if (oldVersion != src.version) {
          final latest = entries[id]!;
          entries[id] = latest.copyWith(
            cachedVersions: {
              ...latest.cachedVersions,
              chapter.url: src.version,
            },
          );
          await persistLibrary();
          _checkToken(token);
        }
        return cached;
      }
      try {
        final text = await engine.content(
          src,
          chapter,
          token: token,
          book: entry.book,
        );
        _checkToken(token);
        if (epoch != _cacheEpoch) throw StateError('缓存操作已取消');
        await store.cacheChapter(src.id, src.version, chapter.url, text);
        _checkToken(token);
        if (epoch != _cacheEpoch) throw StateError('缓存操作已取消');
        final latest = entries[id]!;
        entries[id] = latest.copyWith(
          cachedVersions: {...latest.cachedVersions, chapter.url: src.version},
        );
        await persistLibrary();
        _checkToken(token);
        await refreshCacheSize();
        _checkToken(token);
        return text;
      } catch (e) {
        _checkToken(token);
        if (epoch != _cacheEpoch || oldVersion == null) rethrow;
        final cached = await store.chapter(
          entry.book.sourceId,
          oldVersion,
          chapter.url,
        );
        _checkToken(token);
        if (cached != null) return cached;
        rethrow;
      }
    }
    if (oldVersion != null) {
      final cached = await store.chapter(
        entry.book.sourceId,
        oldVersion,
        chapter.url,
      );
      _checkToken(token);
      if (cached != null) return cached;
    }
    throw StateError('此章节尚未缓存，书源恢复后可重试');
  }

  Future<void> startDownload(String id) async {
    check();
    if (_clearingCache) throw StateError('缓存正在清理，请稍后重试');
    final command = ++_downloadCommand;
    await _pauseExisting();
    check();
    if (command != _downloadCommand) return;
    final entry = entries[id];
    if (entry == null || entry.chapters.isEmpty) return;
    final t = token();
    _downloadToken = t;
    final run = _download(id, [...entry.chapters], t);
    _downloadRun = run;
    // 调用方只等待任务已启动，后台任务自身处理所有失败。
    unawaited(
      run.whenComplete(() {
        release(t);
        if (identical(_downloadToken, t)) {
          _downloadToken = null;
          _downloadRun = null;
        }
      }),
    );
  }

  Future<void> _download(
    String id,
    List<ReadingChapter> chapters,
    CancelToken t,
  ) async {
    var count = 0;
    try {
      for (final chapter in chapters) {
        _checkToken(t);
        downloads[id] = ReadingDownload(
          bookId: id,
          status: 'running',
          completed: count,
          total: chapters.length,
        );
        await _persistDownloads();
        _checkToken(t);
        await content(id, chapter, t);
        _checkToken(t);
        count++;
      }
      downloads[id] = ReadingDownload(
        bookId: id,
        status: 'completed',
        completed: count,
        total: chapters.length,
      );
    } catch (e) {
      downloads[id] = ReadingDownload(
        bookId: id,
        status: t.isCancelled || !active ? 'paused' : 'failed',
        completed: count,
        total: chapters.length,
        message: t.isCancelled || !active ? '' : message(e),
      );
    } finally {
      try {
        await _persistDownloads();
        if (active) await refreshCacheSize();
      } catch (e) {
        if (active) report(e);
      }
    }
  }

  Future<void> pauseDownload() async {
    _downloadCommand++;
    await _pauseExisting();
  }

  Future<void> _pauseExisting() async {
    final t = _downloadToken;
    if (t != null && !t.isCancelled) t.cancel();
    await _downloadRun;
  }

  Future<void> clearCache() async {
    check();
    if (_clearingCache) return;
    _clearingCache = true;
    try {
      _cacheEpoch++;
      for (final t in _tokens.toList()) {
        if (!t.isCancelled) t.cancel();
      }
      await pauseDownload();
      check();
      await _store!.clearChapterCache();
      check();
      for (final entry in entries.values.toList()) {
        entries[entry.book.id] = entry.copyWith(cachedVersions: {});
      }
      downloads.clear();
      await persistLibrary();
      await _persistDownloads();
      await refreshCacheSize();
    } finally {
      _clearingCache = false;
    }
  }

  Future<void> refreshCacheSize() async {
    final size = await _store!.cacheBytes();
    if (active) cacheSize.value = size;
  }

  void invalidate() {
    if (invalidated.value) return;
    invalidated.value = true;
    _downloadCommand++;
    _cacheEpoch++;
    _repository?.invalidate();
    _saveTimer?.cancel();
    for (final t in _tokens.toList()) {
      if (!t.isCancelled) t.cancel();
    }
    engine.close();
    unawaited(webPageClient.close().catchError((Object _) {}));
    siteSessions.invalidate();
    unawaited(persistLibrary().catchError((Object _) {}));
  }

  void report(Object e) {
    if (active) error.value = message(e);
  }

  static String message(Object e) {
    if (e is ReadingSiteLoginRequired) {
      return '此书源需要先登录站点';
    }
    if (e is ReadingRuleException) return e.message;
    if (e is StateError) return e.message;
    if (e is PostgrestException) return '书源服务尚未就绪或无访问权限，请稍后重试';
    if (e is AuthException) return '登录状态已失效，请重新登录';
    if (e is FormatException) return '阅读数据格式异常，请检查书源或本地数据';
    return '操作失败，请检查网络后重试';
  }

  @override
  void onClose() {
    invalidate();
    _closed = true;
    unawaited(_auth?.cancel() ?? Future.value());
    _saveTimer?.cancel();
    super.onClose();
  }
}
