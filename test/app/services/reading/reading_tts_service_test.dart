import 'dart:async';
import 'dart:io';

import 'package:zhenhe/app/data/reading/reading_book.dart';
import 'package:zhenhe/app/data/reading/reading_library.dart';
import 'package:zhenhe/app/data/reading/reading_speech.dart';
import 'package:zhenhe/app/services/media_playback_coordinator.dart';
import 'package:zhenhe/app/services/reading/reading_store.dart';
import 'package:zhenhe/app/services/reading/reading_tts_engine.dart';
import 'package:zhenhe/app/services/reading/reading_tts_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late StreamController<String?> identities;
  late _PreparedEngine engine;
  late ReadingTtsService service;
  String? currentUser;
  const book = ReadingBook(sourceId: 'source', url: 'book', name: '测试书');
  const chapter = ReadingChapter(name: '第一章', url: 'chapter-1');
  final entry = ReadingEntry(book: book, chapters: const [chapter]);

  setUp(() async {
    root = await Directory.systemTemp.createTemp('reading_tts_test_');
    identities = StreamController<String?>.broadcast();
    currentUser = 'user-a';
    engine = _PreparedEngine();
    final coordinator = MediaPlaybackCoordinator(isMobilePlatform: false);
    await coordinator.initialize();
    service = ReadingTtsService(
      currentUserId: () => currentUser,
      identities: identities.stream,
      openStore: (id) => ReadingStore.open(root, id),
      coordinator: coordinator,
      engine: engine,
    )..onInit();
  });

  tearDown(() async {
    await service.stop();
    service.onClose();
    await identities.close();
    await root.delete(recursive: true);
  });

  test(
    'pause and restart restore the account-scoped speech position',
    () async {
      await service.start(
        entry: entry,
        source: null,
        visualPosition: const ReadingPosition(chapterUrl: 'chapter-1'),
        initialParagraphs: ['第一段。', '第二段。'],
      );
      await _until(() => engine.spoken.isNotEmpty);
      expect(engine.spoken.single, '第一段。');
      await service.skip(1);
      await _until(() => engine.spoken.length >= 2);
      expect(engine.spoken.last, '第二段。');
      await service.stop();
      expect(service.hasBook, isFalse);

      final store = await ReadingStore.open(root, 'user-a');
      final saved = await store.read('speechPositions');
      expect((saved['positions'] as Map)[book.id]['paragraph'], 1);

      await service.start(
        entry: entry,
        source: null,
        visualPosition: const ReadingPosition(chapterUrl: 'chapter-1'),
        initialParagraphs: ['第一段。', '第二段。'],
        continueListening: true,
      );
      await _until(() => engine.spoken.length >= 3);
      expect(engine.spoken.last, '第二段。');
    },
  );

  test('account switch stops playback and keeps the old partition', () async {
    await service.start(
      entry: entry,
      source: null,
      visualPosition: const ReadingPosition(chapterUrl: 'chapter-1'),
      initialParagraphs: ['只属于 A 的正文。'],
    );
    await _until(() => service.playing.value);
    currentUser = 'user-b';
    identities.add('user-b');
    await _until(() => !service.hasBook);
    expect(service.playing.value, isFalse);
    final oldStore = await ReadingStore.open(root, 'user-a');
    expect((await oldStore.read('speechPositions'))['positions'], isNotEmpty);
    final newStore = await ReadingStore.open(root, 'user-b');
    expect(await newStore.read('speechPositions'), isEmpty);
  });

  test('finishing a chapter advances to the next cached chapter', () async {
    const next = ReadingChapter(name: '第二章', url: 'chapter-2');
    final store = await ReadingStore.open(root, 'user-a');
    await store.cacheChapter('source', 1, next.url, '下一章正文。');
    await service.start(
      entry: ReadingEntry(
        book: book,
        chapters: const [chapter, next],
        cachedVersions: const {'chapter-2': 1},
      ),
      source: null,
      visualPosition: const ReadingPosition(chapterUrl: 'chapter-1'),
      initialParagraphs: ['本章正文。'],
    );
    await _until(() => engine.spoken.isNotEmpty);
    engine.finishCurrent();
    await _until(() => engine.spoken.length == 2);
    expect(engine.spoken.last, '下一章正文。');
    expect(service.position.value?.chapterUrl, next.url);
  });

  test(
    'manual chapter change uses cached body and preserves chapter position',
    () async {
      const next = ReadingChapter(name: '第二章', url: 'chapter-2');
      final store = await ReadingStore.open(root, 'user-a');
      await store.cacheChapter('source', 1, next.url, '第二章正文。');
      await service.start(
        entry: ReadingEntry(
          book: book,
          chapters: const [chapter, next],
          cachedVersions: const {'chapter-2': 1},
        ),
        source: null,
        visualPosition: const ReadingPosition(chapterUrl: 'chapter-1'),
        initialParagraphs: ['第一章正文。'],
      );
      await _until(() => engine.spoken.isNotEmpty);
      await service.skipChapter(1);
      await _until(() => engine.spoken.length == 2);
      expect(service.position.value?.chapterUrl, next.url);
      expect(service.chapterName.value, '第二章');
    },
  );

  test('speech engine failure leaves position available for retry', () async {
    engine.failNext = true;
    await service.start(
      entry: entry,
      source: null,
      visualPosition: const ReadingPosition(chapterUrl: 'chapter-1'),
      initialParagraphs: ['可重试段落。'],
    );
    await _until(() => service.error.value.isNotEmpty);
    expect(service.playing.value, isFalse);
    await service.resume();
    await _until(() => engine.spoken.length == 2);
    expect(engine.spoken.last, '可重试段落。');
    expect(service.error.value, isEmpty);
  });

  test('native plugin failure identifies the speech stage', () async {
    engine.failWith = PlatformException(code: 'TtsError');
    await service.start(
      entry: entry,
      source: null,
      visualPosition: const ReadingPosition(chapterUrl: 'chapter-1'),
      initialParagraphs: ['待朗读正文。'],
    );
    await _until(() => service.error.value.isNotEmpty);
    expect(service.error.value, contains('语音播报失败'));
    expect(service.error.value, contains('TtsError'));
  });

  test('sleep timer pauses speech without removing the book', () async {
    await service.start(
      entry: entry,
      source: null,
      visualPosition: const ReadingPosition(chapterUrl: 'chapter-1'),
      initialParagraphs: ['定时朗读正文。'],
    );
    await _until(() => service.playing.value);
    service.sleepAfter(const Duration(milliseconds: 20));
    await _until(() => !service.playing.value);
    expect(service.hasBook, isTrue);
  });

  test('rapid book switch invalidates the old speech completion', () async {
    await service.start(
      entry: entry,
      source: null,
      visualPosition: const ReadingPosition(chapterUrl: 'chapter-1'),
      initialParagraphs: ['旧书正文。'],
    );
    await _until(() => engine.spoken.isNotEmpty);
    const nextBook = ReadingBook(sourceId: 'source', url: 'other', name: '新书');
    await service.start(
      entry: const ReadingEntry(book: nextBook, chapters: [chapter]),
      source: null,
      visualPosition: const ReadingPosition(chapterUrl: 'chapter-1'),
      initialParagraphs: ['新书正文。'],
    );
    await _until(() => engine.spoken.length == 2);
    expect(service.activeBookId, nextBook.id);
    expect(service.position.value?.bookId, nextBook.id);
    expect(engine.spoken.last, '新书正文。');
  });

  test('播放第一段时预合成下一段但不推进进度', () async {
    await service.start(
      entry: entry,
      source: null,
      visualPosition: const ReadingPosition(chapterUrl: 'chapter-1'),
      initialParagraphs: ['第一段。', '第二段。', '第三段。'],
    );
    await _until(() => engine.prepared.contains('第二段。'));
    expect(engine.spoken, ['第一段。']);
    expect(engine.prepared, isNot(contains('第三段。')));
    expect(service.currentParagraph.value, 0);
    engine.finishCurrent();
    await _until(() => engine.spoken.length == 2);
    expect(engine.spoken.last, '第二段。');
    expect(engine.released, contains('第一段。'));
  });

  test('前瞻失败不打断当前段，下一段失败后原位重试', () async {
    engine.prepareFailure = '第二段。';
    await service.start(
      entry: entry,
      source: null,
      visualPosition: const ReadingPosition(chapterUrl: 'chapter-1'),
      initialParagraphs: ['第一段。', '第二段。'],
    );
    await _until(() => engine.prepared.contains('第二段。'));
    expect(service.error.value, isEmpty);
    expect(service.playing.value, isTrue);
    engine.finishCurrent();
    await _until(() => service.error.value.isNotEmpty);
    expect(service.position.value?.paragraph, 1);
    engine.prepareFailure = null;
    await service.resume();
    await _until(() => engine.spoken.length == 2);
    expect(engine.spoken.last, '第二段。');
  });

  test('合成期间暂停使迟到结果失效，恢复重播当前片段', () async {
    engine.prepareGate = Completer<void>();
    await service.start(
      entry: entry,
      source: null,
      visualPosition: const ReadingPosition(chapterUrl: 'chapter-1'),
      initialParagraphs: ['等待合成。'],
    );
    await _until(() => engine.prepared.isNotEmpty);
    await service.pause();
    engine.prepareGate!.complete();
    engine.prepareGate = null;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(engine.spoken, isEmpty);
    expect(service.loading.value, isFalse);
    await service.resume();
    await _until(() => engine.spoken.isNotEmpty);
    expect(engine.spoken.single, '等待合成。');
  });

  test('在线和系统偏好独立保存且开始前的选择不被覆盖', () async {
    await service.setRate(1.5);
    await service.setMode(ReadingSpeechMode.system);
    await service.setRate(.7);
    await service.setMode(ReadingSpeechMode.online);
    await service.start(
      entry: entry,
      source: null,
      visualPosition: const ReadingPosition(chapterUrl: 'chapter-1'),
      initialParagraphs: ['测试。'],
    );
    await _until(() => engine.spoken.isNotEmpty);
    expect(service.settings.value.onlineRate, 1.5);
    expect(service.settings.value.rate, .7);
    expect(service.settings.value.mode, ReadingSpeechMode.online);
    final store = await ReadingStore.open(root, 'user-a');
    expect((await store.read('speechSettings'))['onlineRate'], 1.5);
  });

  test('默认使用在线引擎，手动系统切换保留当前位置', () async {
    final system = _FakeEngine();
    final online = _PreparedEngine();
    final coordinator = MediaPlaybackCoordinator(isMobilePlatform: false);
    await coordinator.initialize();
    final target = ReadingTtsService(
      currentUserId: () => currentUser,
      identities: identities.stream,
      openStore: (id) => ReadingStore.open(root, id),
      coordinator: coordinator,
      systemEngine: system,
      onlineEngine: online,
    )..onInit();
    try {
      await target.start(
        entry: entry,
        source: null,
        visualPosition: const ReadingPosition(chapterUrl: 'chapter-1'),
        initialParagraphs: ['在线转系统。'],
      );
      await _until(() => online.spoken.isNotEmpty);
      expect(system.spoken, isEmpty);
      await target.setMode(ReadingSpeechMode.system);
      await _until(() => system.spoken.isNotEmpty);
      expect(system.spoken.single, '在线转系统。');
      expect(target.position.value?.paragraph, 0);
      await target.setMode(ReadingSpeechMode.online);
      await _until(() => online.spoken.length == 2);
    } finally {
      await target.stop();
      target.onClose();
    }
  });

  test('章末播放中预合成下一章，不提前更改章节位置', () async {
    const next = ReadingChapter(name: '第二章', url: 'chapter-2');
    final store = await ReadingStore.open(root, 'user-a');
    await store.cacheChapter('source', 1, next.url, '下一章首段。');
    await service.start(
      entry: ReadingEntry(
        book: book,
        chapters: const [chapter, next],
        cachedVersions: const {'chapter-2': 1},
      ),
      source: null,
      visualPosition: const ReadingPosition(chapterUrl: 'chapter-1'),
      initialParagraphs: ['本章末段。'],
    );
    await _until(() => engine.prepared.contains('下一章首段。'));
    expect(service.position.value?.chapterUrl, chapter.url);
    expect(engine.spoken, ['本章末段。']);
    engine.finishCurrent();
    await _until(() => engine.spoken.length == 2);
    expect(service.position.value?.chapterUrl, next.url);
  });

  test('快速跳段后只有最后一次命令恢复播放', () async {
    await service.start(
      entry: entry,
      source: null,
      visualPosition: const ReadingPosition(chapterUrl: 'chapter-1'),
      initialParagraphs: ['一', '二', '三'],
    );
    await _until(() => engine.spoken.isNotEmpty);
    await Future.wait([service.skip(1), service.skip(2)]);
    await _until(() => engine.spoken.length == 2);
    expect(engine.spoken.last, '三');
    expect(service.position.value?.paragraph, 2);
  });

  test('朗读显示进度不改变断点，暂停和旧片段回调失效', () async {
    await service.start(
      entry: entry,
      source: null,
      visualPosition: const ReadingPosition(chapterUrl: 'chapter-1'),
      initialParagraphs: ['当前播放的正文足够长。', '下一段正文。'],
    );
    await _until(() => engine.spoken.isNotEmpty);
    final oldProgress = engine.reportProgress!;
    oldProgress(5);
    expect(service.spokenPosition.value?.offset, 5);
    expect(service.position.value?.offset, 0);
    oldProgress(2);
    expect(service.spokenPosition.value?.offset, 5);
    engine.finishCurrent();
    await _until(() => engine.spoken.length == 2);
    oldProgress(9);
    expect(service.spokenPosition.value?.paragraph, 1);
    expect(service.spokenPosition.value?.offset, 0);
    await service.pause();
    engine.reportProgress!(3);
    expect(service.spokenPosition.value?.offset, 0);
  });

  test('unavailable chapter does not leave a false playing state', () async {
    await expectLater(
      service.start(
        entry: entry,
        source: null,
        visualPosition: const ReadingPosition(chapterUrl: 'chapter-1'),
      ),
      throwsStateError,
    );
    expect(service.hasBook, isFalse);
    expect(service.playing.value, isFalse);
    expect(service.error.value, isNotEmpty);
  });
}

Future<void> _until(bool Function() condition) async {
  for (var i = 0; i < 100 && !condition(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(condition(), isTrue);
}

class _FakeEngine implements ReadingTtsEngine {
  final spoken = <String>[];
  Completer<void>? _active;
  bool failNext = false;
  Object? failWith;

  void finishCurrent() {
    if (_active != null && !_active!.isCompleted) _active!.complete();
  }

  @override
  Future<void> configure(double rate, Map<String, String> voice) async {}

  @override
  Future<void> speak(String text) {
    spoken.add(text);
    if (failWith != null) {
      final cause = failWith!;
      failWith = null;
      return Future.error(cause);
    }
    if (failNext) {
      failNext = false;
      return Future.error(StateError('语音引擎暂时失败'));
    }
    return (_active = Completer<void>()).future;
  }

  @override
  Future<void> stop() async {
    if (_active != null && !_active!.isCompleted) _active!.complete();
  }

  @override
  Future<List<Map<String, String>>> voices() async => [];
}

class _PreparedEngine extends _FakeEngine
    implements PreparedReadingTtsEngine, ReadingTtsProgressEngine {
  void Function(int)? reportProgress;
  @override
  Future<void> speakWithProgress(String text, void Function(int) onProgress) {
    reportProgress = onProgress;
    return speak(text);
  }

  final prepared = <String>[];
  final released = <String>[];
  String? prepareFailure;
  Completer<void>? prepareGate;
  @override
  Future<void> beginSession(String userId) async {}
  @override
  Future<void> prepare(String text) async {
    prepared.add(text);
    await prepareGate?.future;
    if (text == prepareFailure) throw StateError('在线合成失败');
  }

  @override
  Future<void> release(String text) async {
    released.add(text);
  }

  @override
  Future<void> dispose() async {
    await stop();
  }
}
