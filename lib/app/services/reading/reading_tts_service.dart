import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../data/reading/reading_book.dart';
import '../../data/reading/reading_library.dart';
import '../../data/reading/reading_source.dart';
import '../../data/reading/reading_speech.dart';
import '../media_playback_coordinator.dart';
import 'reading_engine.dart';
import 'reading_store.dart';
import 'reading_tts_engine.dart';
import 'reading_online_tts.dart';
import 'reading_tts_handler.dart';

typedef ReadingTtsStoreOpener = Future<ReadingStore> Function(String userId);

/// 持有语音引擎和章节队列；阅读页销毁不会销毁朗读状态。
class ReadingTtsService extends GetxService {
  ReadingTtsService({
    required this.currentUserId,
    required this.identities,
    required this.openStore,
    required this.coordinator,
    ReadingTtsEngine? engine,
    ReadingTtsEngine? systemEngine,
    PreparedReadingTtsEngine? onlineEngine,
    ReadingEngine? readingEngine,
  }) : _injectedEngine = engine,
       _systemEngine = engine ?? systemEngine ?? FlutterReadingTtsEngine(),
       _onlineEngine = onlineEngine ?? OnlineReadingTtsEngine(),
       _readingEngine = readingEngine ?? ReadingEngine();

  final String? Function() currentUserId;
  final Stream<String?> identities;
  final ReadingTtsStoreOpener openStore;
  final MediaPlaybackCoordinator coordinator;
  final ReadingTtsEngine? _injectedEngine;
  final ReadingTtsEngine _systemEngine;
  final PreparedReadingTtsEngine _onlineEngine;
  ReadingTtsEngine get _engine =>
      _injectedEngine ??
      (settings.value.isOnline ? _onlineEngine : _systemEngine);
  String? _preferencesUser;
  Future<void>? _preferencesLoading;

  Future<void> loadSettings() {
    final user = currentUserId();
    if (user == null || _preferencesUser == user) return Future.value();
    final pending = _preferencesLoading;
    if (pending != null) {
      return pending.then(
        (_) => currentUserId() == user ? loadSettings() : Future<void>.value(),
      );
    }
    return _preferencesLoading = () async {
      try {
        final store = await openStore(user);
        final data = await store.read('speechSettings');
        if (_closed || currentUserId() != user) return;
        settings.value = ReadingSpeechSettings.fromJson(data);
        _preferencesUser = user;
      } finally {
        _preferencesLoading = null;
      }
    }();
  }

  Future<void> _saveSettings() async {
    final user = currentUserId();
    if (user == null) return;
    final value = settings.value.toJson();
    final store = await openStore(user);
    if (currentUserId() == user) await store.write('speechSettings', value);
  }

  final ReadingEngine _readingEngine;
  late final ReadingTtsHandler handler = ReadingTtsHandler(
    onPlay: resume,
    onPause: pause,
    onStop: stop,
    onSkip: skip,
  );

  final playing = false.obs;
  final loading = false.obs;
  final error = ''.obs;
  final bookName = ''.obs;
  final chapterName = ''.obs;
  final currentParagraph = 0.obs;
  final settings = const ReadingSpeechSettings().obs;
  final position = Rxn<ReadingSpeechPosition>();

  /// 只用于前台文字跟随，不改变按片段保存的听书断点。
  final spokenPosition = Rxn<ReadingSpeechPosition>();
  final availableVoices = <Map<String, String>>[].obs;

  StreamSubscription<String?>? _auth;
  Timer? _timer;
  CancelToken? _contentToken;
  ReadingStore? _store;
  ReadingEntry? _entry;
  ReadingSource? _source;
  String? _userId;
  int _startRequest = 0;
  int _generation = 0, _chapterIndex = 0, _chunkIndex = 0;
  List<ReadingSpeechChunk> _chunks = [];
  List<String>? _initialParagraphs;
  Map<String, ReadingSpeechPosition> _saved = {};
  bool _closed = false;
  bool _navigationResume = false;

  bool get hasBook => _entry != null;
  String? get activeBookId => _entry?.book.id;
  ReadingSpeechPosition? savedPosition(String bookId) => _saved[bookId];

  Future<ReadingSpeechPosition?> savedPositionFor(String bookId) async {
    final userId = currentUserId();
    if (userId == null) return null;
    if (_userId == userId && _saved.containsKey(bookId)) {
      return _saved[bookId];
    }
    final store = await openStore(userId);
    final data = await store.read('speechPositions');
    if (currentUserId() != userId) return null;
    final raw = (data['positions'] as Map?)?[bookId];
    return raw is Map
        ? ReadingSpeechPosition.fromJson(Map<String, dynamic>.from(raw))
        : null;
  }

  @override
  void onInit() {
    super.onInit();
    _auth = identities.listen((id) {
      if (_userId != null && id != _userId) unawaited(stop());
    });
  }

  Future<void> start({
    required ReadingEntry entry,
    required ReadingSource? source,
    required ReadingPosition visualPosition,
    List<String>? initialParagraphs,
    bool continueListening = false,
  }) async {
    final request = ++_startRequest;
    if (hasBook) await stop(invalidateStart: false);
    if (request != _startRequest) return;
    final generation = ++_generation;
    _contentToken?.cancel();
    if (_closed) return;
    final userId = currentUserId();
    if (userId == null) throw StateError('朗读需要登录');
    if (entry.chapters.isEmpty) throw StateError('此书没有可朗读的章节');
    if (_userId != userId || _store == null) {
      _store = await openStore(userId);
      if (_closed || generation != _generation || currentUserId() != userId) {
        return;
      }
      await loadSettings();
      final data = await _store!.read('speechPositions');
      _saved = (data['positions'] as Map? ?? {}).map(
        (key, value) => MapEntry(
          key.toString(),
          ReadingSpeechPosition.fromJson(
            Map<String, dynamic>.from(value as Map),
          ),
        ),
      );
    }
    if (generation != _generation || currentUserId() != userId) return;
    _userId = userId;
    _entry = entry;
    _source = source;
    _initialParagraphs = initialParagraphs;
    bookName.value = entry.book.name;
    error.value = '';
    final saved = continueListening ? _saved[entry.book.id] : null;
    final target =
        saved ??
        ReadingSpeechPosition(
          bookId: entry.book.id,
          chapterUrl: visualPosition.chapterUrl,
          paragraph: visualPosition.paragraph,
          offset: visualPosition.offset,
        );
    _chapterIndex = entry.chapters.indexWhere(
      (c) => c.url == target.chapterUrl,
    );
    if (_chapterIndex < 0) _chapterIndex = 0;
    position.value = target;
    try {
      await _prepareChapter(generation, at: target);
    } catch (cause) {
      if (generation == _generation) {
        await stop();
        error.value = cause is StateError ? cause.message : '无法加载朗读章节';
      }
      rethrow;
    }
    if (generation != _generation) return;
    unawaited(_run(generation));
  }

  Future<void> _prepareChapter(
    int generation, {
    ReadingSpeechPosition? at,
  }) async {
    final entry = _entry!;
    final chapter = entry.chapters[_chapterIndex];
    loading.value = true;
    try {
      final paragraphs =
          _initialParagraphs != null && at?.chapterUrl == chapter.url
          ? _initialParagraphs!
          : await _loadParagraphs(chapter, generation);
      if (generation != _generation || _closed) return;
      _initialParagraphs = null;
      _chunks = splitReadingSpeech(paragraphs);
      if (_chunks.isEmpty) throw StateError('此章没有可朗读的文字');
      _chunkIndex = at == null
          ? 0
          : _chunks.indexWhere(
              (chunk) =>
                  chunk.paragraph > at.paragraph ||
                  (chunk.paragraph == at.paragraph && chunk.end > at.offset),
            );
      if (_chunkIndex < 0) _chunkIndex = _chunks.length - 1;
      chapterName.value = chapter.name;
    } finally {
      if (generation == _generation) loading.value = false;
    }
  }

  Future<List<String>> _loadParagraphs(
    ReadingChapter chapter,
    int generation,
  ) async {
    final entry = _entry!;
    final store = _store!;
    final source = _source;
    final cachedVersion = entry.cachedVersions[chapter.url];
    String? text;
    if (source != null) {
      text = await store.chapter(source.id, source.version, chapter.url);
    }
    if (text == null && cachedVersion != null) {
      text = await store.chapter(
        entry.book.sourceId,
        cachedVersion,
        chapter.url,
      );
    }
    if (text == null) {
      if (source == null) throw StateError('书源不可用，且此章没有正文缓存');
      final token = CancelToken();
      _contentToken = token;
      text = await _readingEngine.content(
        source,
        chapter,
        book: entry.book,
        token: token,
      );
      if (generation != _generation ||
          token.isCancelled ||
          currentUserId() != _userId) {
        throw StateError('朗读任务已取消');
      }
      await store.cacheChapter(source.id, source.version, chapter.url, text);
    }
    if (generation != _generation) throw StateError('朗读任务已取消');
    return text
        .split(RegExp(r'\n+'))
        .where((p) => p.trim().isNotEmpty)
        .toList();
  }

  bool _valid(int generation) =>
      generation == _generation && !_closed && currentUserId() == _userId;

  /// 前瞻只返回结果，不改变章节、进度或错误状态；错误到播放该段时才呈现。
  Future<_TtsAhead> _prefetch(
    int generation,
    PreparedReadingTtsEngine engine,
  ) async {
    try {
      List<ReadingSpeechChunk>? nextChapter;
      String? text;
      if (_chunkIndex + 1 < _chunks.length) {
        text = _chunks[_chunkIndex + 1].text;
      } else if (_chapterIndex + 1 < _entry!.chapters.length) {
        final chapter = _entry!.chapters[_chapterIndex + 1];
        nextChapter = splitReadingSpeech(
          await _loadParagraphs(chapter, generation),
        );
        if (nextChapter.isEmpty) throw StateError('下一章没有可朗读的文字');
        text = nextChapter.first.text;
      }
      if (!_valid(generation)) return const _TtsAhead();
      if (text != null) await engine.prepare(text);
      return _TtsAhead(chunks: nextChapter);
    } catch (error) {
      return _TtsAhead(error: error);
    }
  }

  Future<void> _run(int generation) async {
    var stage = '媒体切换';
    final engine = _engine;
    Future<_TtsAhead>? ahead;
    loading.value = true;
    playing.value = true;
    try {
      final activated = await coordinator.activateTts(handler);
      if (!_valid(generation)) return;
      if (!activated) throw StateError('系统媒体会话暂不可用');
      stage = '语音引擎准备';
      if (engine is PreparedReadingTtsEngine) {
        await engine.beginSession(_userId!);
        if (!_valid(generation)) return;
      }
      await engine.configure(settings.value.activeRate, settings.value.voice);
      if (!_valid(generation)) return;
      _publish();
      while (_valid(generation)) {
        if (_chunkIndex >= _chunks.length) {
          if (_chapterIndex + 1 >= _entry!.chapters.length) {
            await stop();
            return;
          }
          stage = '章节加载';
          loading.value = true;
          _publish();
          final prefetched = await ahead;
          ahead = null;
          if (!_valid(generation)) return;
          if (prefetched?.error != null) throw prefetched!.error!;
          final previousIndex = _chapterIndex;
          final previousChunks = _chunks;
          _chapterIndex++;
          try {
            if (prefetched?.chunks != null) {
              _chunks = prefetched!.chunks!;
              _chunkIndex = 0;
              chapterName.value = _entry!.chapters[_chapterIndex].name;
            } else {
              await _prepareChapter(generation);
            }
          } catch (_) {
            if (_valid(generation)) {
              _chapterIndex = previousIndex;
              _chunks = previousChunks;
              chapterName.value = _entry!.chapters[previousIndex].name;
            }
            rethrow;
          }
          if (!_valid(generation)) return;
        }
        final chunk = _chunks[_chunkIndex];
        final chapter = _entry!.chapters[_chapterIndex];
        position.value = ReadingSpeechPosition(
          bookId: _entry!.book.id,
          chapterUrl: chapter.url,
          paragraph: chunk.paragraph,
          offset: chunk.start,
        );
        currentParagraph.value = chunk.paragraph;
        stage = '听书进度保存';
        await _savePosition();
        if (!_valid(generation)) return;
        if (engine is PreparedReadingTtsEngine) {
          stage = '在线合成';
          loading.value = true;
          _publish();
          final prefetched = await ahead;
          ahead = null;
          if (!_valid(generation)) return;
          if (prefetched?.error != null) throw prefetched!.error!;
          await engine.prepare(chunk.text);
          if (!_valid(generation)) return;
          ahead = _prefetch(generation, engine);
        }
        loading.value = false;
        _publish();
        stage = '语音播报';
        final spoken = position.value!;
        spokenPosition.value = spoken;
        if (engine is ReadingTtsProgressEngine) {
          var lastOffset = -1;
          var acceptingProgress = true;
          try {
            await engine.speakWithProgress(chunk.text, (offset) {
              if (!acceptingProgress ||
                  !_valid(generation) ||
                  !playing.value ||
                  loading.value) {
                return;
              }
              final bounded = offset.clamp(
                0,
                chunk.text.isEmpty ? 0 : chunk.text.length - 1,
              );
              if (bounded <= lastOffset) return;
              lastOffset = bounded;
              spokenPosition.value = ReadingSpeechPosition(
                bookId: spoken.bookId,
                chapterUrl: spoken.chapterUrl,
                paragraph: spoken.paragraph,
                offset: chunk.start + bounded,
              );
            });
          } finally {
            acceptingProgress = false;
          }
        } else {
          await engine.speak(chunk.text);
        }
        if (!_valid(generation)) return;
        if (engine is PreparedReadingTtsEngine) {
          await engine.release(chunk.text);
        }
        if (!_valid(generation)) return;
        _chunkIndex++;
      }
    } catch (cause) {
      if (_valid(generation)) {
        if (kDebugMode) {
          final code = cause is PlatformException ? ' / ${cause.code}' : '';
          debugPrint('阅读朗读失败：$stage / ${cause.runtimeType}$code');
        }
        error.value = switch (cause) {
          StateError() => cause.message.toString(),
          MissingPluginException() => '系统语音插件未就绪，请完全退出并重新启动应用',
          PlatformException() => '$stage失败（${cause.code}），请重试',
          _ => '$stage失败，请重试',
        };
        playing.value = false;
        loading.value = false;
        _publish();
        try {
          await engine.stop();
        } catch (_) {
          debugPrint('朗读失败后的资源清理未完成');
        }
        if (_valid(generation)) await coordinator.deactivateTts(handler);
      }
    }
  }

  Future<void> pause({bool preservePlaybackIntent = false}) async {
    if (preservePlaybackIntent) {
      _navigationResume = _navigationResume || playing.value;
    } else {
      _navigationResume = false;
    }
    if (!hasBook) return;
    _startRequest++;
    final generation = ++_generation;
    _contentToken?.cancel();
    playing.value = false;
    loading.value = false;
    await _engine.stop();
    if (!_valid(generation)) return;
    await _savePosition();
    if (_valid(generation)) _publish();
  }

  Future<void> resume() async {
    if (!hasBook || playing.value || loading.value) return;
    if (currentUserId() != _userId) throw StateError('朗读需要登录');
    error.value = '';
    final generation = ++_generation;
    unawaited(_run(generation));
  }

  Future<void> skip(int delta) async {
    if (!hasBook) return;
    final pausing = pause(preservePlaybackIntent: true);
    final generation = _generation;
    await pausing;
    if (!_valid(generation) || _chunks.isEmpty) return;
    _chunkIndex = (_chunkIndex + delta).clamp(0, _chunks.length - 1);
    final chunk = _chunks[_chunkIndex];
    position.value = ReadingSpeechPosition(
      bookId: _entry!.book.id,
      chapterUrl: _entry!.chapters[_chapterIndex].url,
      paragraph: chunk.paragraph,
      offset: chunk.start,
    );
    currentParagraph.value = chunk.paragraph;
    await _savePosition();
    if (_valid(generation) && _navigationResume) {
      _navigationResume = false;
      await resume();
    }
  }

  Future<void> skipChapter(int delta) async {
    if (!hasBook || delta == 0) return;
    final target = _chapterIndex + delta;
    if (target < 0 || target >= _entry!.chapters.length) return;
    final pausing = pause(preservePlaybackIntent: true);
    final generation = _generation;
    await pausing;
    if (!_valid(generation)) return;
    final previousIndex = _chapterIndex;
    final previousChunks = _chunks;
    final previousChunkIndex = _chunkIndex;
    _chapterIndex = target;
    try {
      await _prepareChapter(generation);
      if (generation != _generation || currentUserId() != _userId) return;
      _chunkIndex = 0;
      final chunk = _chunks.first;
      position.value = ReadingSpeechPosition(
        bookId: _entry!.book.id,
        chapterUrl: _entry!.chapters[target].url,
        paragraph: chunk.paragraph,
        offset: chunk.start,
      );
      currentParagraph.value = chunk.paragraph;
      await _savePosition();
      if (!_valid(generation)) return;
      error.value = '';
      if (_navigationResume) {
        _navigationResume = false;
        await resume();
      }
    } catch (cause) {
      if (generation != _generation) return;
      _chapterIndex = previousIndex;
      _chunks = previousChunks;
      _chunkIndex = previousChunkIndex;
      chapterName.value = _entry!.chapters[previousIndex].name;
      error.value = cause is StateError ? cause.message : '切换章节失败，请重试';
    }
  }

  Future<void> _changeSettings(ReadingSpeechSettings next) async {
    final user = currentUserId();
    final pausing = hasBook
        ? pause(preservePlaybackIntent: true)
        : Future<void>.value();
    final generation = _generation;
    await pausing;
    if (_closed || generation != _generation || currentUserId() != user) return;
    settings.value = next;
    await _saveSettings();
    if (_valid(generation) && _navigationResume) {
      _navigationResume = false;
      await resume();
    }
  }

  Future<void> setMode(ReadingSpeechMode mode) async {
    await loadSettings();
    await _changeSettings(settings.value.copyWith(mode: mode));
    if (mode == ReadingSpeechMode.system) await loadVoices();
  }

  Future<void> setRate(double value) async {
    await loadSettings();
    await _changeSettings(
      settings.value.isOnline
          ? settings.value.copyWith(onlineRate: value.clamp(.5, 2))
          : settings.value.copyWith(rate: value.clamp(.25, .9)),
    );
  }

  Future<void> setVoice(Map<String, String> voice) async {
    await loadSettings();
    await _changeSettings(settings.value.copyWith(voice: voice));
  }

  Future<void> loadVoices() async {
    try {
      availableVoices.assignAll(await _systemEngine.voices());
    } catch (_) {
      if (!settings.value.isOnline) error.value = '无法获取系统声音，请检查语音引擎';
    }
  }

  void sleepAfter(Duration? duration) {
    _timer?.cancel();
    if (duration != null) {
      _timer = Timer(duration, () => unawaited(pause()));
    }
  }

  Future<void> stop({bool invalidateStart = true}) async {
    if (invalidateStart) _startRequest++;
    _navigationResume = false;
    final generation = ++_generation;
    _contentToken?.cancel();
    _timer?.cancel();
    playing.value = false;
    loading.value = false;
    await _engine.stop();
    if (generation != _generation) return;
    await _savePosition();
    if (generation != _generation) return;
    await coordinator.deactivateTts(handler);
    if (generation != _generation) return;
    _entry = null;
    _source = null;
    _chunks = [];
    _store = null;
    _userId = null;
    position.value = null;
    spokenPosition.value = null;
    bookName.value = '';
    chapterName.value = '';
    error.value = '';
    handler.mediaItem.add(null);
  }

  Future<void> _savePosition() async {
    final store = _store;
    final value = position.value;
    if (store == null || value == null) return;
    _saved[value.bookId] = value;
    await store.write('speechPositions', {
      'positions': _saved.map((key, value) => MapEntry(key, value.toJson())),
    });
  }

  void _publish() {
    final entry = _entry;
    if (entry == null) return;
    handler.publish(
      id: '${entry.book.id}/${sha256.convert(utf8.encode(position.value?.chapterUrl ?? ''))}',
      book: entry.book.name,
      chapter: chapterName.value,
      playing: playing.value,
      loading: loading.value,
    );
  }

  Future<void> _disposeEngines() async {
    try {
      try {
        await _systemEngine.stop();
      } finally {
        await _onlineEngine.dispose();
      }
    } catch (_) {
      debugPrint('朗读资源释放失败');
    }
  }

  @override
  void onClose() {
    _closed = true;
    _generation++;
    _contentToken?.cancel();
    _timer?.cancel();
    unawaited(_auth?.cancel() ?? Future<void>.value());
    unawaited(_disposeEngines());
    _readingEngine.close();
    super.onClose();
  }
}

class _TtsAhead {
  const _TtsAhead({this.chunks, this.error});
  final List<ReadingSpeechChunk>? chunks;
  final Object? error;
}
