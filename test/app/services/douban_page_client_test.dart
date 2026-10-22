import 'dart:async';

import 'package:zhenhe/app/services/douban_load_models.dart';
import 'package:zhenhe/app/services/douban_page_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('异步解析期间释放客户端后不发布过期结果', () async {
    final loader = _SequenceLoader([
      DoubanLoadResult.success('<html>ok</html>'),
    ]);
    final client = DoubanPageClient(loader: loader);
    final parsing = Completer<String?>();
    final started = Completer<void>();
    final result = client.fetchParsed<String>(
      key: 'async',
      url: 'https://example.com/a',
      urlMustContain: '/a',
      selectors: const ['main'],
      parser: (_) {
        started.complete();
        return parsing.future;
      },
      parseFailureMessage: '解析失败',
    );
    await started.future;
    await client.dispose();
    parsing.complete('late');
    expect((await result).failure?.type, DoubanFailureType.cancelled);
  });

  test('相同请求合并且底层只执行一次', () async {
    final loader = _ControlledLoader();
    final client = DoubanPageClient(loader: loader);

    final first = client.fetchHtml(
      key: 'same',
      url: 'https://example.com/a',
      urlMustContain: '/a',
      selectors: const ['#a'],
    );
    final second = client.fetchHtml(
      key: 'same',
      url: 'https://example.com/a',
      urlMustContain: '/a',
      selectors: const ['#a'],
    );
    await Future<void>.delayed(Duration.zero);

    expect(loader.calls, ['https://example.com/a']);
    loader.completeNext(DoubanLoadResult.success('<html>a</html>'));

    expect((await first).data, '<html>a</html>');
    expect((await second).data, '<html>a</html>');
    expect(loader.calls, hasLength(1));
    await client.dispose();
  });

  test('运行中的后台任务结束后，交互任务优先于等待中的后台任务', () async {
    final loader = _ControlledLoader();
    final client = DoubanPageClient(loader: loader);

    final first = client.fetchHtml(
      key: 'background-1',
      url: 'https://example.com/background-1',
      urlMustContain: '/background-1',
      selectors: const ['#a'],
    );
    final second = client.fetchHtml(
      key: 'background-2',
      url: 'https://example.com/background-2',
      urlMustContain: '/background-2',
      selectors: const ['#a'],
    );
    final interactive = client.fetchHtml(
      key: 'interactive',
      url: 'https://example.com/interactive',
      urlMustContain: '/interactive',
      selectors: const ['#a'],
      interactive: true,
    );
    await Future<void>.delayed(Duration.zero);

    loader.completeNext(DoubanLoadResult.success('first'));
    await Future<void>.delayed(Duration.zero);
    expect(loader.calls[1], 'https://example.com/interactive');

    loader.completeNext(DoubanLoadResult.success('interactive'));
    await Future<void>.delayed(Duration.zero);
    expect(loader.calls[2], 'https://example.com/background-2');

    loader.completeNext(DoubanLoadResult.success('second'));
    expect((await first).data, 'first');
    expect((await interactive).data, 'interactive');
    expect((await second).data, 'second');
    await client.dispose();
  });

  test('瞬时失败只自动重试一次', () async {
    final loader = _SequenceLoader([
      DoubanLoadResult.failure(
        const DoubanFailure(DoubanFailureType.timeout, 'timeout'),
      ),
      DoubanLoadResult.success('<html>ok</html>'),
    ]);
    final client = DoubanPageClient(loader: loader);

    final result = await client.fetchHtml(
      key: 'retry',
      url: 'https://example.com/retry',
      urlMustContain: '/retry',
      selectors: const ['#a'],
    );

    expect(result.data, '<html>ok</html>');
    expect(loader.callCount, 2);
    await client.dispose();
  });

  test('解析失败时重建页面并只重试一次', () async {
    final loader = _SequenceLoader([
      DoubanLoadResult.success('<html>missing</html>'),
      DoubanLoadResult.success('<html><main>ready</main></html>'),
    ]);
    final client = DoubanPageClient(loader: loader);

    final result = await client.fetchParsed<String>(
      key: 'parse-retry',
      url: 'https://example.com/parse',
      urlMustContain: '/parse',
      selectors: const ['main'],
      parser: (html) => html.contains('<main>') ? html : null,
      parseFailureMessage: 'parse failed',
    );

    expect(result.data, contains('<main>'));
    expect(loader.callCount, 2);
    await client.dispose();
  });

  test('不支持的平台不会自动重试', () async {
    final loader = _SequenceLoader([
      DoubanLoadResult.failure(
        const DoubanFailure(
          DoubanFailureType.unsupportedPlatform,
          'unsupported',
        ),
      ),
    ]);
    final client = DoubanPageClient(loader: loader);

    final result = await client.fetchHtml(
      key: 'unsupported',
      url: 'https://example.com/unsupported',
      urlMustContain: '/unsupported',
      selectors: const ['main'],
    );

    expect(result.failure?.type, DoubanFailureType.unsupportedPlatform);
    expect(loader.callCount, 1);
    await client.dispose();
  });
}

class _ControlledLoader implements DoubanPageLoader {
  final List<String> calls = [];
  final List<Completer<DoubanLoadResult<String>>> _completers = [];

  @override
  Future<DoubanLoadResult<String>> load({
    required String url,
    required String urlMustContain,
    required List<String> selectors,
    required Duration timeout,
  }) {
    calls.add(url);
    final completer = Completer<DoubanLoadResult<String>>();
    _completers.add(completer);
    return completer.future;
  }

  void completeNext(DoubanLoadResult<String> result) {
    _completers.firstWhere((item) => !item.isCompleted).complete(result);
  }

  @override
  Future<void> dispose() async {}
}

class _SequenceLoader implements DoubanPageLoader {
  final List<DoubanLoadResult<String>> results;
  int callCount = 0;

  _SequenceLoader(this.results);

  @override
  Future<DoubanLoadResult<String>> load({
    required String url,
    required String urlMustContain,
    required List<String> selectors,
    required Duration timeout,
  }) async {
    return results[callCount++];
  }

  @override
  Future<void> dispose() async {}
}
