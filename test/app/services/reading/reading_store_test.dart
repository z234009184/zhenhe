import 'dart:async';
import 'dart:io';

import 'package:zhenhe/app/data/reading/reading_source.dart';
import 'package:zhenhe/app/services/reading/reading_store.dart';
import 'package:zhenhe/app/services/reading/reading_source_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reading_source_test.dart' show sourceFixture;

void main() {
  late Directory root;
  late ReadingStore a;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('zhenhe-reading-test-');
    a = await ReadingStore.open(root, 'account-a');
  });
  tearDown(() async => root.delete(recursive: true));

  Map<String, dynamic> row() => {
    ...ReadingSource.fromDefinition(sourceFixture()).toImportRow(),
    'enabled': true,
  };

  test('账号隔离、进程重开与清理正文不删除书架', () async {
    final b = await ReadingStore.open(root, 'account-b');
    await a.write('library', {'book': 'a'});
    await a.cacheChapter('s', 1, 'https://books.example/chapter', '正文');
    expect(await b.read('library'), isEmpty);
    expect(await b.chapter('s', 1, 'https://books.example/chapter'), isNull);
    expect(await a.cacheBytes(), greaterThan(0));
    final reopened = await ReadingStore.open(root, 'account-a');
    expect(await reopened.read('library'), {'book': 'a'});
    await reopened.clearChapterCache();
    expect(await reopened.cacheBytes(), 0);
    expect(await reopened.read('library'), {'book': 'a'});
  });

  test('成功空列表替换，网络失败使用有效缓存', () async {
    var rows = [row()];
    var fail = false;
    final repo = ReadingSourceRepository(
      store: a,
      currentUserId: () => 'account-a',
      load: () async {
        if (fail) throw const SocketException('离线');
        return rows;
      },
    );
    expect((await repo.sync()).sources, hasLength(1));
    fail = true;
    expect((await repo.sync()).fromCache, true);
    fail = false;
    rows = [];
    expect((await repo.sync()).sources, isEmpty);
    fail = true;
    expect((await repo.sync()).sources, isEmpty);
  });

  test('不支持的新源逐条拒绝，已兼容来源仍可同步和缓存', () async {
    final unsupportedDefinition = sourceFixture()
      ..['bookSourceUrl'] = 'https://unsupported.example'
      ..['ruleSearch'] = {
        'bookList': '@js:java.get()',
        'name': 'h2@text',
        'bookUrl': 'a@href',
      };
    final unsupported = {
      ...row(),
      'source_url': 'https://unsupported.example',
      'name': '不支持来源',
      'definition': unsupportedDefinition,
    };
    final repo = ReadingSourceRepository(
      store: a,
      currentUserId: () => 'account-a',
      load: () async => [row(), unsupported],
    );
    final snapshot = await repo.sync();
    expect(snapshot.sources, hasLength(1));
    expect(snapshot.rejectedCount, 1);
    expect((await a.read('sources'))['rows'], hasLength(1));
  });

  test('身份变化后不保存旧请求，不能读取新账号', () async {
    final pending = Completer<List<Map<String, dynamic>>>();
    String? user = 'account-a';
    final repo = ReadingSourceRepository(
      store: a,
      currentUserId: () => user,
      load: () => pending.future,
    );
    final future = repo.sync();
    final expectation = expectLater(future, throwsStateError);
    user = 'account-b';
    pending.complete([row()]);
    await expectation;
    expect(await a.read('sources'), isEmpty);
  });

  test('同账号两个实例共享写入队列，不争用临时文件', () async {
    final reopened = await ReadingStore.open(root, 'account-a');
    await Future.wait(
      List.generate(
        40,
        (i) => (i.isEven ? a : reopened).write('library', {'revision': i}),
      ),
    );
    expect((await a.read('library'))['revision'], 39);
  });

  test('权限或表结构错误不伪装网络降级', () async {
    var broken = false;
    final repo = ReadingSourceRepository(
      store: a,
      currentUserId: () => 'account-a',
      load: () async {
        if (broken) throw StateError('服务端 schema 错误');
        return [row()];
      },
    );
    await repo.sync();
    broken = true;
    await expectLater(repo.sync(), throwsStateError);
  });

  test('损坏文件保持原状，不自动清空', () async {
    final file = File('${a.directory.path}/library.json');
    await file.writeAsString('broken');
    await expectLater(a.read('library'), throwsFormatException);
    expect(await file.readAsString(), 'broken');
  });

  test('旧同步完成不能覆盖更新的快照', () async {
    final old = Completer<List<Map<String, dynamic>>>();
    var calls = 0;
    final repo = ReadingSourceRepository(
      store: a,
      currentUserId: () => 'account-a',
      load: () => ++calls == 1 ? old.future : Future.value([]),
    );
    final first = repo.sync();
    final firstCheck = expectLater(first, throwsStateError);
    expect((await repo.sync()).sources, isEmpty);
    old.complete([row()]);
    await firstCheck;
    expect((await a.read('sources'))['rows'], isEmpty);
  });
}
