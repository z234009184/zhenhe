import 'dart:async';
import 'dart:io';
import 'package:zhenhe/app/data/reading/reading_book.dart';
import 'package:zhenhe/app/data/reading/reading_source.dart';
import 'package:zhenhe/app/modules/reading/controllers/reading_search_controller.dart';
import 'package:zhenhe/app/modules/reading/controllers/reading_session.dart';
import 'package:zhenhe/app/services/reading/reading_engine.dart';
import 'package:zhenhe/app/services/reading/reading_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';
import '../../services/reading/reading_source_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('搜索并发上限四，渐进返回，旧搜索不能覆盖新搜索', () async {
    final root = await Directory.systemTemp.createTemp('reading-search-');
    final store = await ReadingStore.open(root, 'user');
    final blocked = Completer<String>();
    final fourStarted = Completer<void>();
    var count = 0, peak = 0;
    var newerCalls = 0;
    final session = ReadingSession(
      userId: 'user',
      openStore: () async => store,
      currentUserId: () => 'user',
      identities: const Stream.empty(),
      loader: () async => List.generate(
        7,
        (i) => {
          ...ReadingSource.fromDefinition(
            sourceFixture(),
            id: 's$i',
          ).toImportRow(),
          'id': 's$i',
          'enabled': true,
        },
      ),
      engine: ReadingEngine(
        transport: (r, t) async {
          if (r.url.queryParameters['q'] == '旧书') {
            count++;
            if (count > peak) peak = count;
            if (count == 4 && !fourStarted.isCompleted) fourStarted.complete();
            try {
              return await blocked.future;
            } finally {
              count--;
            }
          }
          newerCalls++;
          // 最后一个源失败时，前面成功结果仍然显示。
          if (newerCalls == 7) throw const SocketException('单源失败');
          return '<div class="book"><h2>新书</h2><a href="/new">详情</a></div>';
        },
      ),
    );
    session.onInit();
    await session.ready;
    final controller = ReadingSearchController(session);
    final old = controller.search('旧书');
    await fourStarted.future;
    expect(peak, 4);
    await controller.search('新书');
    expect(controller.results, hasLength(6));
    expect(controller.failures, hasLength(1));
    blocked.complete(
      '<div class="book"><h2>旧书</h2><a href="/old">详情</a></div>',
    );
    await old;
    expect(controller.results.every((b) => b.name == '新书'), isTrue);
    expect(controller.searching.value, isFalse);
    controller.onClose();
    session.onClose();
    await session.persistLibrary();
    await root.delete(recursive: true);
  });

  test('书名匹配优先，异步返回和加载下一页后保持同档原有顺序', () async {
    final root = await Directory.systemTemp.createTemp('reading-search-order-');
    final store = await ReadingStore.open(root, 'user');
    final delayed = Completer<List<ReadingBook>>();
    final firstReturned = Completer<void>();
    final session = ReadingSession(
      userId: 'user',
      openStore: () async => store,
      currentUserId: () => 'user',
      identities: const Stream.empty(),
      loader: () async => List.generate(
        2,
        (i) => {
          ...ReadingSource.fromDefinition(
            sourceFixture(),
            id: 's$i',
          ).toImportRow(),
          'id': 's$i',
          'enabled': true,
        },
      ),
      engine: _OrderEngine(delayed, firstReturned),
    );
    session.onInit();
    await session.ready;
    final controller = ReadingSearchController(session);
    final searching = controller.search('星河');
    await firstReturned.future;
    await Future<void>.delayed(Duration.zero);
    expect(controller.results.map((b) => b.name), ['星河旧梦', '远方']);
    delayed.complete([_book('s1', '漫游星河'), _book('s1', '星河故事')]);
    await searching;
    expect(controller.results.map((b) => b.name), [
      '星河旧梦',
      '星河故事',
      '漫游星河',
      '远方',
    ]);
    await controller.more();
    expect(controller.results.map((b) => b.name), [
      '星河',
      '星河旧梦',
      '星河故事',
      '漫游星河',
      '远方',
    ]);
    controller.onClose();
    session.onClose();
    await session.persistLibrary();
    await root.delete(recursive: true);
  });
}

ReadingBook _book(String sourceId, String name) => ReadingBook(
  sourceId: sourceId,
  url: 'https://books.example/$sourceId/$name',
  name: name,
  author: '星河',
);

class _OrderEngine extends ReadingEngine {
  _OrderEngine(this.delayed, this.firstReturned);
  final Completer<List<ReadingBook>> delayed;
  final Completer<void> firstReturned;

  @override
  Future<List<ReadingBook>> search(
    ReadingSource source,
    String keyword, {
    required CancelToken token,
    int page = 1,
  }) async {
    if (page == 2) {
      return source.id == 's0' ? [_book('s0', '星河')] : [];
    }
    if (source.id == 's0') {
      final books = [_book('s0', '远方'), _book('s0', '星河旧梦')];
      firstReturned.complete();
      return books;
    }
    return delayed.future;
  }
}
