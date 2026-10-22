import 'dart:async';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_search_controller.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import '../shortplay_storage_fixture.dart';

class SearchApi implements ShortplaySearchApi {
  final calls =
      <
        ({
          String key,
          int offset,
          CancelToken token,
          Completer<ShortplaySearchPage> result,
        })
      >[];
  @override
  Future<ShortplaySearchPage> searchSeries(
    String keyword, {
    int offset = 0,
    required CancelToken cancelToken,
  }) {
    final result = Completer<ShortplaySearchPage>();
    calls.add((
      key: keyword,
      offset: offset,
      token: cancelToken,
      result: result,
    ));
    return result.future;
  }

  @override
  void dispose() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ShortplayStorageFixture fixture;
  late SearchApi api;
  late ShortplaySearchController c;
  const a = ShortplaySeries(id: 'a', title: 'A'),
      b = ShortplaySeries(id: 'b', title: 'B');
  setUp(() async {
    fixture = ShortplayStorageFixture();
    await fixture.open();
    api = SearchApi();
    c = ShortplaySearchController(library: fixture.library, api: api);
    c.onInit();
  });
  tearDown(() async {
    c.onClose();
    await fixture.close();
  });
  test('旧关键词迟到响应不能覆盖新搜索，分页使用游标并跨页去重', () async {
    final first = c.search('旧');
    final second = c.search('新');
    expect(api.calls.first.token.isCancelled, true);
    api.calls.last.result.complete(
      const ShortplaySearchPage(items: [a], nextOffset: 6),
    );
    await second;
    api.calls.first.result.complete(const ShortplaySearchPage(items: [b]));
    await first;
    expect(c.items.map((s) => s.id), ['a']);
    final paging = c.loadMore();
    expect(api.calls.last.offset, 6);
    api.calls.last.result.complete(
      const ShortplaySearchPage(items: [a, b], nextOffset: 16),
    );
    await paging;
    expect(c.items.map((s) => s.id), ['a', 'b']);
    expect(fixture.library.searchHistory, ['新', '旧']);
  });
  test('分页失败保留结果与游标，重试不清空首屏；清空或身份切换取消请求', () async {
    final first = c.search('关键词');
    api.calls.last.result.complete(
      const ShortplaySearchPage(items: [a], nextOffset: 6),
    );
    await first;
    final paging = c.loadMore();
    api.calls.last.result.completeError(const ShortplayApiException('搜索网络失败'));
    await paging;
    expect(c.items.single.id, 'a');
    expect(c.error, isNotEmpty);
    final retry = c.retry();
    expect(api.calls.last.offset, 6);
    api.calls.last.result.complete(const ShortplaySearchPage(items: [b]));
    await retry;
    expect(c.items.length, 2);
    final pending = c.search('另一个');
    c.clear();
    expect(api.calls.last.token.isCancelled, true);
    api.calls.last.result.complete(const ShortplaySearchPage(items: [b]));
    await pending;
    expect(c.items, isEmpty);
    expect(c.keyword, isEmpty);
    final oldAccount = c.search('游客');
    fixture.user = 'new-user';
    fixture.library.refreshIdentity();
    api.calls.last.result.complete(const ShortplaySearchPage(items: [a]));
    await oldAccount;
    expect(c.items, isEmpty);
    expect(c.history, isEmpty);
  });
}
