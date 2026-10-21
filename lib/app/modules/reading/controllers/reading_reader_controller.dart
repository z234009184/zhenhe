import 'dart:async';
import 'package:dio/dio.dart';
import 'package:get/get.dart';
import '../../../data/reading/reading_book.dart';
import '../../../data/reading/reading_library.dart';
import '../../../services/reading/reading_engine.dart';
import 'reading_session.dart';

class ReadingReaderController extends GetxController {
  ReadingReaderController(this.session, this.bookId);
  final ReadingSession session;
  final String? bookId;
  final loading = true.obs, error = ''.obs;
  final loginRequired = false.obs;
  final paragraphs = <String>[].obs;
  final chapter = Rxn<ReadingChapter>();
  ReadingPosition? restore;
  bool restoreAtEnd = false, _attemptedEnd = false;
  ReadingPosition? _attemptedPosition;
  ReadingChapter? attempted;
  Future<void> retry() => attempted == null
      ? _start()
      : open(attempted!, position: _attemptedPosition, end: _attemptedEnd);
  int _generation = 0;
  bool _openingForSpeech = false;
  CancelToken? _token, _prefetch;
  ReadingEntry? get entry => session.entries[bookId];
  @override
  void onInit() {
    super.onInit();
    unawaited(_start());
  }

  Future<void> _start() async {
    await session.ready;
    if (isClosed || !session.active) return;
    final e = entry;
    if (e == null || e.chapters.isEmpty) {
      error.value = '没有可读目录，请从书籍详情重新进入';
      loading.value = false;
      return;
    }
    final saved = e.position;
    final target = e.chapters.firstWhereOrNull(
      (c) => c.url == saved?.chapterUrl,
    );
    await open(
      target ?? e.chapters.first,
      position: target != null ? saved : null,
    );
  }

  Future<void> open(
    ReadingChapter value, {
    ReadingPosition? position,
    bool end = false,
    bool Function()? shouldApply,
  }) async {
    final generation = ++_generation;
    _openingForSpeech = shouldApply != null;
    attempted = value;
    _attemptedEnd = end;
    _attemptedPosition = position;
    CancelToken? local;
    if (_token != null && !_token!.isCancelled) _token!.cancel();
    if (_prefetch != null && !_prefetch!.isCancelled) _prefetch!.cancel();
    loading.value = true;
    error.value = '';
    loginRequired.value = false;
    try {
      final t = session.token();
      _token = local = t;
      final text = await session.content(bookId!, value, t);
      if (isClosed ||
          !session.active ||
          generation != _generation ||
          t.isCancelled ||
          shouldApply?.call() == false) {
        return;
      }
      restoreAtEnd = end;
      restore = position ?? ReadingPosition(chapterUrl: value.url);
      chapter.value = value;
      paragraphs.assignAll(
        text.split(RegExp(r'\n+')).where((p) => p.trim().isNotEmpty),
      );
      session.position(bookId!, restore!);
      unawaited(_prefetchNext(value, generation));
    } catch (e) {
      if (!isClosed &&
          session.active &&
          generation == _generation &&
          shouldApply?.call() != false) {
        error.value = ReadingSession.message(e);
        loginRequired.value = e is ReadingSiteLoginRequired;
      }
    } finally {
      if (local != null) session.release(local);
      if (!isClosed && generation == _generation) {
        _openingForSpeech = false;
        loading.value = false;
      }
    }
  }

  /// 只取消自动跟随发起的章节请求，不影响用户手动打开章节。
  void cancelSpeechFollow() {
    if (!_openingForSpeech || isClosed) return;
    _openingForSpeech = false;
    _generation++;
    _token?.cancel();
    loading.value = false;
  }

  Future<void> _prefetchNext(ReadingChapter current, int generation) async {
    final chapters = entry?.chapters ?? [];
    final index = chapters.indexWhere((c) => c.url == current.url);
    if (index < 0 ||
        index + 1 >= chapters.length ||
        session.downloads.values.any((d) => d.status == 'running')) {
      return;
    }
    final t = session.token();
    _prefetch = t;
    try {
      if (generation == _generation) {
        await session.content(bookId!, chapters[index + 1], t);
      }
    } catch (_) {
      /* 预取失败不打断正文。 */
    } finally {
      session.release(t);
    }
  }

  Future<void> step(int delta, {bool end = false}) async {
    final chapters = entry?.chapters ?? [];
    final index =
        chapters.indexWhere((c) => c.url == chapter.value?.url) + delta;
    if (index >= 0 && index < chapters.length) {
      await open(chapters[index], end: end);
    }
  }

  void save(int paragraph, int offset) {
    final c = chapter.value;
    if (!loading.value && c != null && session.active) {
      session.position(
        bookId!,
        ReadingPosition(
          chapterUrl: c.url,
          paragraph: paragraph,
          offset: offset,
        ),
      );
    }
  }

  @override
  void onClose() {
    _generation++;
    for (final t in [_token, _prefetch]) {
      if (t != null && !t.isCancelled) t.cancel();
    }
    unawaited(session.persistLibrary().catchError(session.report));
    super.onClose();
  }
}
