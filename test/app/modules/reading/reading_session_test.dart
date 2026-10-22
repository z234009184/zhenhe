import 'dart:async';
import 'dart:io';
import 'package:zhenhe/app/data/reading/reading_book.dart';
import 'package:zhenhe/app/data/reading/reading_library.dart';
import 'package:zhenhe/app/data/reading/reading_source.dart';
import 'package:zhenhe/app/modules/reading/controllers/reading_session.dart';
import 'package:zhenhe/app/modules/reading/controllers/reading_reader_controller.dart';
import 'package:zhenhe/app/services/reading/reading_engine.dart';
import 'package:zhenhe/app/services/reading/reading_store.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../services/reading/reading_source_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late ReadingStore store;
  late ReadingSession session;
  late StreamController<String?> auth;
  String? user;
  late List<Map<String, dynamic>> rows;
  late ReadingBook book;
  final chapters = List.generate(
    3,
    (i) => ReadingChapter(name: '第$i章', url: 'https://books.example/c$i'),
  );
  Future<void> start({ReadingTransport? transport}) async {
    session = ReadingSession(
      userId: 'a',
      openStore: () async => store,
      loader: () async => rows,
      currentUserId: () => user,
      identities: auth.stream,
      engine: ReadingEngine(
        transport:
            transport ??
            (r, t) async =>
                '<div id="content">自编正文 ${r.url.path}<p>第二段</p></div>',
      ),
    );
    session.onInit();
    await session.ready;
  }

  Future<void> until(bool Function() predicate) async {
    for (var i = 0; i < 200 && !predicate(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(predicate(), isTrue);
  }

  setUp(() async {
    root = await Directory.systemTemp.createTemp('reading-session-test-');
    store = await ReadingStore.open(root, 'a');
    auth = StreamController<String?>.broadcast(sync: true);
    user = 'a';
    final source = ReadingSource.fromDefinition(sourceFixture(), id: 'source');
    rows = [
      {...source.toImportRow(), 'id': 'source', 'enabled': true},
    ];
    book = const ReadingBook(
      sourceId: 'source',
      url: 'https://books.example/book',
      name: '测试书',
    );
    await store.write('library', {
      'entries': [
        ReadingEntry(book: book, chapters: chapters, onShelf: true).toJson(),
      ],
    });
  });
  tearDown(() async {
    await session.pauseDownload();
    await session.persistLibrary();
    session.onClose();
    await session.persistLibrary();
    await auth.close();
    await root.delete(recursive: true);
  });
  test('下载完成、进程恢复、书源下架离线及清理保留进度书签', () async {
    await start();
    final pos = ReadingPosition(
      chapterUrl: chapters[1].url,
      paragraph: 1,
      offset: 2,
    );
    session.position(book.id, pos);
    await session.toggleBookmark(book.id, ReadingBookmark(pos, '书签'));
    await session.startDownload(book.id);
    await until(() => session.downloads[book.id]?.status == 'completed');
    await session.pauseDownload();
    expect(session.cacheSize.value, greaterThan(0));
    await session.persistLibrary();
    session.onClose();
    rows = [];
    await start(transport: (_, _) => throw StateError('下架禁止网络'));
    final t = session.token();
    expect(await session.content(book.id, chapters[1], t), contains('第二段'));
    session.release(t);
    expect(session.entries[book.id]!.position!.offset, 2);
    expect(session.entries[book.id]!.bookmarks, hasLength(1));
    await session.clearCache();
    expect(session.cacheSize.value, 0);
    expect(session.shelf, hasLength(1));
    expect(session.entries[book.id]!.bookmarks, hasLength(1));
    expect(session.entries[book.id]!.position!.chapterUrl, pos.chapterUrl);
  });
  test('两个同时启动的下载只运行最后一个，暂停后可继续', () async {
    final arrived = Completer<void>();
    var calls = 0;
    var block = true;
    await start(
      transport: (r, t) async {
        calls++;
        if (!arrived.isCompleted) arrived.complete();
        if (block) {
          await t.whenCancel;
          throw t.cancelError!;
        }
        return '<div id="content">正文</div>';
      },
    );
    await Future.wait([
      session.startDownload(book.id),
      session.startDownload(book.id),
    ]);
    await arrived.future;
    expect(calls, 1);
    await session.pauseDownload();
    expect(session.downloads[book.id]!.status, 'paused');
    block = false;
    await session.startDownload(book.id);
    await until(() => session.downloads[book.id]?.status == 'completed');
    expect(session.downloads[book.id]!.completed, 3);
  });
  test('退出取消请求，旧响应不能写入新账号或原账号缓存', () async {
    final gate = Completer<String>();
    final arrived = Completer<void>();
    await start(
      transport: (_, t) {
        arrived.complete();
        return gate.future;
      },
    );
    final t = session.token();
    final pending = session.content(book.id, chapters.first, t);
    final failure = expectLater(pending, throwsStateError);
    await arrived.future;
    user = 'b';
    auth.add(user);
    expect(t.isCancelled, isTrue);
    gate.complete('<div id="content">旧账号结果</div>');
    await failure;
    expect(await store.cacheBytes(), 0);
    final other = await ReadingStore.open(root, 'b');
    expect(await other.read('library'), isEmpty);
    expect(session.invalidated.value, true);
  });
  test('源版本升级重新请求，离线回退旧正文', () async {
    var offline = false, calls = 0;
    await start(
      transport: (r, t) async {
        calls++;
        if (offline) throw const SocketException('离线');
        return '<div id="content">版本 $calls</div>';
      },
    );
    final t = session.token();
    expect(await session.content(book.id, chapters.first, t), '版本 1');
    rows = [
      {...rows.first, 'version': 2},
    ];
    await session.refreshSources();
    offline = true;
    expect(await session.content(book.id, chapters.first, t), '版本 1');
    offline = false;
    expect(await session.content(book.id, chapters.first, t), '版本 3');
    expect(session.entries[book.id]!.cachedVersions[chapters.first.url], 2);
    session.release(t);
  });
  test('失败任务可重试，已缓存章节不重复请求', () async {
    var failing = true;
    final requests = <String>[];
    await start(
      transport: (r, t) async {
        requests.add(r.url.path);
        if (failing && r.url.path == '/c1') {
          throw const SocketException('临时网络失败');
        }
        return '<div id="content">自编正文</div>';
      },
    );
    await session.startDownload(book.id);
    await until(() => session.downloads[book.id]?.status == 'failed');
    await session.pauseDownload();
    expect(session.downloads[book.id]!.completed, 1);
    failing = false;
    await session.startDownload(book.id);
    await until(() => session.downloads[book.id]?.status == 'completed');
    expect(requests.where((p) => p == '/c0'), hasLength(1));
  });

  test('进程中断的下载恢复暂停，不自行请求网络', () async {
    await store.write('downloads', {
      'jobs': [
        ReadingDownload(
          bookId: book.id,
          status: 'running',
          completed: 1,
          total: 3,
        ).toJson(),
      ],
    });
    var calls = 0;
    await start(
      transport: (_, _) async {
        calls++;
        return '';
      },
    );
    expect(session.downloads[book.id]!.status, 'paused');
    expect(session.downloads[book.id]!.completed, 1);
    expect(calls, 0);
  });
  test('跨章失败保留正文和进度，重试保留上一章末页意图', () async {
    var fail = true;
    await start(
      transport: (request, token) async {
        if (request.url.path == '/c1' && fail) throw StateError('测试断网');
        return '<div id="content">正文 ${request.url.path}</div>';
      },
    );
    final reader = ReadingReaderController(session, book.id);
    await reader.open(chapters[2]);
    reader.save(0, 2);
    await reader.step(-1, end: true);
    expect(reader.chapter.value!.url, chapters[2].url);
    expect(reader.paragraphs.single, contains('/c2'));
    expect(reader.entry!.position!.offset, 2);
    expect(reader.error.value, isNotEmpty);
    fail = false;
    await reader.retry();
    expect(reader.chapter.value!.url, chapters[1].url);
    expect(reader.restoreAtEnd, isTrue);
    expect(reader.error.value, isEmpty);
    reader.onClose();
  });
  test('快速切章只发布最后结果', () async {
    final old = Completer<String>(), newer = Completer<String>();
    final arrived = Completer<void>();
    await start(
      transport: (r, t) {
        if (r.url.path == '/c0') {
          arrived.complete();
          return old.future;
        }
        if (r.url.path == '/c2') return newer.future;
        return Future.value('<div id="content">预取</div>');
      },
    );
    final reader = ReadingReaderController(session, book.id);
    reader.onInit();
    await arrived.future;
    final next = reader.open(chapters[2]);
    newer.complete('<div id="content">最新章节</div>');
    await next;
    old.complete('<div id="content">旧章节</div>');
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(reader.chapter.value!.url, chapters[2].url);
    expect(reader.paragraphs.single, '最新章节');
    reader.onClose();
  });
}
