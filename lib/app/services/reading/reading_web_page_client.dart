import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../data/reading/reading_source.dart';
import 'reading_rule_parser.dart';

/// 仅返回受限大小的渲染后 HTML；正文解析仍由阅读解析任务执行。
class ReadingWebPageClient {
  final _pages = <HeadlessInAppWebView>{};
  bool _closed = false;

  Future<({String body, String url})> load(
    ReadingSource source,
    ReadingRequest request,
    CancelToken token,
  ) async {
    if (_closed || token.isCancelled) throw StateError('网页加载已取消');
    if (request.method != 'GET') {
      throw const ReadingRuleException('当前网页书源只支持 GET 请求');
    }
    if (!HeadlessInAppWebView.isClassSupported()) {
      throw const ReadingRuleException('当前平台不支持网页书源');
    }
    final created = Completer<InAppWebViewController>();
    String? mainError;
    final page = HeadlessInAppWebView(
      initialUrlRequest: URLRequest(
        url: WebUri(request.url.toString()),
        headers: request.headers,
      ),
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: true,
        useShouldOverrideUrlLoading: true,
        mediaPlaybackRequiresUserGesture: true,
      ),
      onWebViewCreated: (controller) {
        if (!created.isCompleted) created.complete(controller);
      },
      shouldOverrideUrlLoading: (_, action) async {
        if (action.isForMainFrame == false) {
          return NavigationActionPolicy.ALLOW;
        }
        final uri = Uri.tryParse(action.request.url?.toString() ?? '');
        if (uri == null ||
            uri.scheme != 'https' ||
            !source.allowsAuthHost(uri.host)) {
          return NavigationActionPolicy.CANCEL;
        }
        return NavigationActionPolicy.ALLOW;
      },
      onReceivedError: (_, action, error) {
        if (action.isForMainFrame != false) mainError = error.description;
      },
    );
    _pages.add(page);
    token.whenCancel.then((_) {
      if (page.isRunning()) unawaited(page.dispose().catchError((Object _) {}));
    });
    try {
      await page.run();
      final controller = await created.future.timeout(
        const Duration(seconds: 6),
      );
      final deadline = DateTime.now().add(const Duration(seconds: 25));
      while (DateTime.now().isBefore(deadline)) {
        if (_closed || token.isCancelled) throw StateError('网页加载已取消');
        final snapshot = await _snapshot(controller, request.waitSelector);
        if (snapshot != null) {
          final uri = Uri.tryParse(snapshot.url);
          if (uri == null ||
              uri.scheme != 'https' ||
              !source.allowsAuthHost(uri.host)) {
            throw const ReadingRuleException('网页跳转到未允许的站点');
          }
          if (snapshot.body.length > ReadingRuleParser.maxInputLength) {
            throw const ReadingRuleException('书源网页内容过大');
          }
          if (snapshot.ready && snapshot.found && snapshot.body.isNotEmpty) {
            return (body: snapshot.body, url: snapshot.url);
          }
        }
        if (mainError != null) throw const ReadingRuleException('书源网页加载失败');
        await Future.any<void>([
          Future<void>.delayed(const Duration(milliseconds: 300)),
          token.whenCancel.then<void>((error) => throw error),
        ]);
      }
      throw const ReadingRuleException('书源网页加载超时或未找到内容');
    } on TimeoutException {
      throw const ReadingRuleException('书源网页创建超时');
    } finally {
      _pages.remove(page);
      if (page.isRunning()) await page.dispose();
    }
  }

  Future<({String url, String body, bool ready, bool found})?> _snapshot(
    InAppWebViewController controller,
    String? waitSelector,
  ) async {
    try {
      final selector = jsonEncode(waitSelector);
      final result = await controller.evaluateJavascript(
        source:
            '''
        (() => JSON.stringify({
          url: location.href,
          ready: document.readyState === 'complete',
          found: $selector === null || document.querySelector($selector) !== null,
          body: document.documentElement ? document.documentElement.outerHTML : ''
        }))();
      ''',
      );
      final value = result is String ? jsonDecode(result) : result;
      if (value is! Map) return null;
      return (
        url: (value['url'] ?? '').toString(),
        body: (value['body'] ?? '').toString(),
        ready: value['ready'] == true,
        found: value['found'] == true,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> close() async {
    _closed = true;
    for (final page in _pages.toList()) {
      if (page.isRunning()) {
        try {
          await page.dispose();
        } catch (_) {}
      }
    }
    _pages.clear();
  }
}
