import 'dart:async';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_catalog_controller.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class CatalogRequest {
  CatalogRequest(this.category, this.audience, this.cursor, this.cancel);
  final ShortplayCategory category;
  final ShortplayAudience audience;
  final ShortplayCursor? cursor;
  final CancelToken cancel;
  final result = Completer<ShortplayCatalogPage>();
}

class CatalogFixture implements ShortplayCatalogApi {
  final requests = <CatalogRequest>[];
  @override
  Future<ShortplayCatalogPage> fetchCatalog({
    required ShortplayCategory category,
    required ShortplayAudience audience,
    ShortplayCursor? cursor,
    required CancelToken cancelToken,
  }) {
    final r = CatalogRequest(category, audience, cursor, cancelToken);
    requests.add(r);
    return r.result.future;
  }

  @override
  void dispose() {}
}

ShortplayCatalogPage page(String id, {int? next}) => ShortplayCatalogPage(
  items: [ShortplaySeries(id: id, title: id)],
  nextCursor: next == null ? null : ShortplayCursor(next, 'session'),
);

void main() {
  test('刷新失败后的重试仍请求首页，不误追加旧游标页', () async {
    final api = CatalogFixture();
    final c = ShortplayCatalogController(api: api);
    final first = c.load();
    api.requests.last.result.complete(page('old', next: 10));
    await first;
    final refresh = c.refreshCatalog();
    api.requests.last.result.completeError(const ShortplayApiException('断网'));
    await refresh;
    final retry = c.retry();
    final requestedCursor = api.requests.last.cursor;
    api.requests.last.result.complete(page('fresh', next: 20));
    await retry;
    expect(requestedCursor, isNull);
    expect(c.current.items.map((e) => e.id), ['fresh']);
    c.onClose();
  });
  test('刷新取消旧请求，迟到页不覆盖新列表', () async {
    final api = CatalogFixture();
    final c = ShortplayCatalogController(api: api);
    final old = c.load();
    final fresh = c.refreshCatalog();
    expect(api.requests.first.cancel.isCancelled, isTrue);
    api.requests.last.result.complete(page('fresh'));
    await fresh;
    api.requests.first.result.complete(page('old'));
    await old;
    expect(c.current.items.map((e) => e.id), ['fresh']);
    c.onClose();
  });
  test('分类独立保留数据，切回不重复请求', () async {
    final api = CatalogFixture();
    final c = ShortplayCatalogController(api: api);
    final first = c.load();
    api.requests.last.result.complete(page('recommend'));
    await first;
    final live = c.selectCategory(ShortplayCategory.live);
    api.requests.last.result.complete(page('live'));
    await live;
    expect(c.current.items.single.id, 'live');
    await c.selectCategory(ShortplayCategory.recommend);
    expect(c.current.items.single.id, 'recommend');
    expect(api.requests.length, 2);
    c.onClose();
  });
  test('分页失败保留内容，重试去重且重复游标终止加载', () async {
    final api = CatalogFixture();
    final c = ShortplayCatalogController(api: api);
    final first = c.load();
    api.requests.last.result.complete(page('a', next: 10));
    await first;
    final fail = c.loadMore();
    api.requests.last.result.completeError(const ShortplayApiException('分页失败'));
    await fail;
    expect(c.current.items.single.id, 'a');
    expect(c.current.error, isNotEmpty);
    final retry = c.retry();
    expect(api.requests.last.cursor?.offset, 10);
    api.requests.last.result.complete(
      ShortplayCatalogPage(
        items: const [
          ShortplaySeries(id: 'a', title: 'a'),
          ShortplaySeries(id: 'b', title: 'b'),
        ],
        nextCursor: const ShortplayCursor(10, 'session'),
      ),
    );
    await retry;
    expect(c.current.items.map((e) => e.id), ['a', 'b']);
    await c.loadMore();
    expect(api.requests.length, 3);
    c.onClose();
  });
  test('关闭后迟到结果无效，后台不触发新分页', () async {
    final api = CatalogFixture();
    final c = ShortplayCatalogController(api: api);
    final loading = c.load();
    c.onClose();
    api.requests.last.result.complete(page('late'));
    await loading;
    await c.loadMore();
    expect(c.current.items, isEmpty);
    expect(api.requests.length, 1);
  });
}
