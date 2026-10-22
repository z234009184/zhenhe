import 'dart:async';
import 'dart:convert';

import 'package:zhenhe/app/services/douban_html_parser.dart';
import 'package:zhenhe/app/services/douban_load_models.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

abstract class DoubanPageLoader {
  Future<DoubanLoadResult<String>> load({
    required String url,
    required String urlMustContain,
    required List<String> selectors,
    required Duration timeout,
  });

  Future<void> dispose();
}

class DoubanPageClient {
  static final DoubanPageClient instance = DoubanPageClient();

  final DoubanPageLoader _loader;
  final List<_DoubanPageTask> _pending = [];
  final Map<String, Future<DoubanLoadResult<String>>> _inFlight = {};
  bool _isDraining = false;
  bool _disposed = false;
  int _sequence = 0;

  DoubanPageClient({DoubanPageLoader? loader})
    : _loader = loader ?? HeadlessDoubanPageLoader();

  Future<DoubanLoadResult<String>> fetchHtml({
    required String key,
    required String url,
    required String urlMustContain,
    required List<String> selectors,
    bool interactive = false,
    Duration timeout = const Duration(seconds: 22),
  }) {
    if (_disposed) {
      return Future.value(
        DoubanLoadResult.failure(
          const DoubanFailure(DoubanFailureType.cancelled, '豆瓣页面客户端已释放'),
        ),
      );
    }

    final existing = _inFlight[key];
    if (existing != null) return existing;

    final completer = Completer<DoubanLoadResult<String>>();
    final task = _DoubanPageTask(
      key: key,
      url: url,
      urlMustContain: urlMustContain,
      selectors: selectors,
      timeout: timeout,
      interactive: interactive,
      sequence: _sequence++,
      completer: completer,
    );
    _pending.add(task);
    _pending.sort((left, right) {
      if (left.interactive != right.interactive) {
        return left.interactive ? -1 : 1;
      }
      return left.sequence.compareTo(right.sequence);
    });
    _inFlight[key] = completer.future;
    unawaited(_drain());
    return completer.future;
  }

  Future<DoubanLoadResult<T>> fetchParsed<T>({
    required String key,
    required String url,
    required String urlMustContain,
    required List<String> selectors,
    required FutureOr<T?> Function(String html) parser,
    required String parseFailureMessage,
    bool interactive = false,
    Duration timeout = const Duration(seconds: 22),
  }) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      final htmlResult = await fetchHtml(
        key: attempt == 0 ? key : '$key:parse-retry',
        url: url,
        urlMustContain: urlMustContain,
        selectors: selectors,
        interactive: interactive,
        timeout: timeout,
      );
      final html = htmlResult.data;
      if (html == null) {
        return DoubanLoadResult.failure(
          htmlResult.failure ??
              const DoubanFailure(DoubanFailureType.network, '豆瓣页面加载失败'),
        );
      }

      final parsed = await parser(html);
      if (_disposed) {
        return DoubanLoadResult.failure(
          const DoubanFailure(DoubanFailureType.cancelled, '加载已取消'),
        );
      }
      if (parsed != null) {
        return DoubanLoadResult.success(parsed);
      }
    }

    return DoubanLoadResult.failure(
      DoubanFailure(DoubanFailureType.parse, parseFailureMessage),
    );
  }

  Future<void> _drain() async {
    if (_isDraining || _disposed) return;
    _isDraining = true;
    try {
      while (_pending.isNotEmpty && !_disposed) {
        final task = _pending.removeAt(0);
        var result = await _safeLoad(task);

        if (!_disposed && _shouldRetry(result.failure)) {
          await Future<void>.delayed(const Duration(milliseconds: 800));
          if (!_disposed) {
            result = await _safeLoad(task);
          }
        }

        _inFlight.remove(task.key);
        if (!task.completer.isCompleted) {
          task.completer.complete(
            _disposed
                ? DoubanLoadResult.failure(
                    const DoubanFailure(DoubanFailureType.cancelled, '加载已取消'),
                  )
                : result,
          );
        }
      }
    } finally {
      _isDraining = false;
    }
  }

  bool _shouldRetry(DoubanFailure? failure) {
    return failure != null &&
        failure.type != DoubanFailureType.unsupportedPlatform &&
        failure.type != DoubanFailureType.cancelled;
  }

  Future<DoubanLoadResult<String>> _safeLoad(_DoubanPageTask task) async {
    try {
      return await _loader.load(
        url: task.url,
        urlMustContain: task.urlMustContain,
        selectors: task.selectors,
        timeout: task.timeout,
      );
    } catch (error) {
      return DoubanLoadResult.failure(
        DoubanFailure(DoubanFailureType.network, error.toString()),
      );
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    for (final task in _pending) {
      if (!task.completer.isCompleted) {
        task.completer.complete(
          DoubanLoadResult.failure(
            const DoubanFailure(DoubanFailureType.cancelled, '加载已取消'),
          ),
        );
      }
    }
    _pending.clear();
    _inFlight.clear();
    await _loader.dispose();
  }
}

class HeadlessDoubanPageLoader implements DoubanPageLoader {
  static const String _userAgent =
      'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) '
      'AppleWebKit/537.36 (KHTML, like Gecko) '
      'Chrome/120.0.0.0 Safari/537.36';

  HeadlessInAppWebView? _activeWebView;
  int _generation = 0;

  @override
  Future<DoubanLoadResult<String>> load({
    required String url,
    required String urlMustContain,
    required List<String> selectors,
    required Duration timeout,
  }) async {
    try {
      if (!HeadlessInAppWebView.isClassSupported()) {
        return DoubanLoadResult.failure(
          const DoubanFailure(
            DoubanFailureType.unsupportedPlatform,
            'Headless WebView 不可用',
          ),
        );
      }
    } catch (_) {
      return DoubanLoadResult.failure(
        const DoubanFailure(
          DoubanFailureType.unsupportedPlatform,
          'Headless WebView 不可用',
        ),
      );
    }

    await dispose();
    final generation = _generation;
    final controllerCompleter = Completer<InAppWebViewController>();
    WebResourceError? mainFrameError;
    DateTime? mainFrameErrorAt;
    final selectorsJson = json.encode(selectors);
    final page = HeadlessInAppWebView(
      initialUrlRequest: URLRequest(
        url: WebUri(url),
        headers: const {
          'User-Agent': _userAgent,
          'Accept-Language': 'zh-CN,zh;q=0.9,en;q=0.8',
          'Referer': 'https://movie.douban.com/',
        },
      ),
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: true,
        userAgent: _userAgent,
        transparentBackground: true,
        mediaPlaybackRequiresUserGesture: true,
      ),
      onWebViewCreated: (controller) {
        if (!controllerCompleter.isCompleted) {
          controllerCompleter.complete(controller);
        }
      },
      onReceivedError: (controller, request, error) {
        if (request.isForMainFrame != false) {
          mainFrameError = error;
          mainFrameErrorAt = DateTime.now();
        }
      },
    );
    _activeWebView = page;

    try {
      await page.run();
      final controller = await controllerCompleter.future.timeout(
        const Duration(seconds: 5),
      );
      final deadline = DateTime.now().add(timeout);
      var sawSecurityPage = false;

      while (DateTime.now().isBefore(deadline)) {
        if (generation != _generation) {
          return DoubanLoadResult.failure(
            const DoubanFailure(DoubanFailureType.cancelled, '加载已取消'),
          );
        }
        final snapshot = await _readSnapshot(
          controller,
          selectorsJson: selectorsJson,
        );
        if (snapshot != null) {
          final href = (snapshot['href'] ?? '').toString();
          final title = (snapshot['title'] ?? '').toString();
          final bodyText = (snapshot['bodyText'] ?? '').toString();
          final html = (snapshot['html'] ?? '').toString();
          sawSecurityPage =
              sawSecurityPage ||
              DoubanHtmlParser.isSecurityPage(
                '$title\n$bodyText\n$html',
                url: href,
              );

          final readyState = (snapshot['readyState'] ?? '').toString();
          final isReady =
              href.contains(urlMustContain) &&
              (readyState == 'interactive' || readyState == 'complete') &&
              snapshot['hasTarget'] == true &&
              html.isNotEmpty &&
              !DoubanHtmlParser.isSecurityPage(html, url: href);
          if (isReady) {
            return DoubanLoadResult.success(html);
          }
        }

        final errorAt = mainFrameErrorAt;
        if (mainFrameError != null &&
            errorAt != null &&
            DateTime.now().difference(errorAt) >
                const Duration(milliseconds: 700)) {
          return DoubanLoadResult.failure(
            DoubanFailure(
              DoubanFailureType.network,
              mainFrameError!.description,
            ),
          );
        }
        await Future<void>.delayed(const Duration(milliseconds: 350));
      }

      return DoubanLoadResult.failure(
        DoubanFailure(
          sawSecurityPage
              ? DoubanFailureType.blocked
              : DoubanFailureType.timeout,
          sawSecurityPage ? '豆瓣安全验证未完成' : '等待豆瓣页面超时',
        ),
      );
    } on TimeoutException {
      return DoubanLoadResult.failure(
        const DoubanFailure(DoubanFailureType.timeout, '创建豆瓣页面超时'),
      );
    } catch (error) {
      return DoubanLoadResult.failure(
        DoubanFailure(DoubanFailureType.network, error.toString()),
      );
    } finally {
      await dispose();
    }
  }

  Future<Map<String, dynamic>?> _readSnapshot(
    InAppWebViewController controller, {
    required String selectorsJson,
  }) async {
    try {
      final result = await controller.evaluateJavascript(
        source:
            '''
          (() => {
            const selectors = $selectorsJson;
            const bodyText = document.body
              ? (document.body.innerText || document.body.textContent || '')
                  .trim().slice(0, 1000)
              : '';
            return JSON.stringify({
              href: window.location.href || '',
              title: document.title || '',
              readyState: document.readyState || '',
              bodyText,
              hasTarget: selectors.some(
                (selector) => document.querySelector(selector) !== null
              ),
              html: document.documentElement
                ? document.documentElement.outerHTML
                : ''
            });
          })();
        ''',
      );
      if (result is Map) {
        return Map<String, dynamic>.from(result);
      }
      if (result is String && result.isNotEmpty) {
        final decoded = json.decode(result);
        if (decoded is Map) {
          return Map<String, dynamic>.from(decoded);
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  @override
  Future<void> dispose() async {
    _generation++;
    final page = _activeWebView;
    _activeWebView = null;
    if (page != null && page.isRunning()) {
      try {
        await page.dispose();
      } catch (_) {}
    }
  }
}

class _DoubanPageTask {
  final String key;
  final String url;
  final String urlMustContain;
  final List<String> selectors;
  final Duration timeout;
  final bool interactive;
  final int sequence;
  final Completer<DoubanLoadResult<String>> completer;

  const _DoubanPageTask({
    required this.key,
    required this.url,
    required this.urlMustContain,
    required this.selectors,
    required this.timeout,
    required this.interactive,
    required this.sequence,
    required this.completer,
  });
}
