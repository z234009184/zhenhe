import 'dart:convert';

import 'package:webview_flutter/webview_flutter.dart';

/// 豆瓣页面抓取辅助工具。
class DoubanWebViewHelper {
  static const String desktopUserAgent =
      'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';

  static Map<String, String> browserLikeHeaders(String url) {
    final uri = Uri.tryParse(url);
    final host = uri?.host ?? '';
    final referer = host == 'www.douban.com'
        ? 'https://www.douban.com/'
        : 'https://movie.douban.com/';

    return {
      'User-Agent': desktopUserAgent,
      'Accept':
          'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,*/*;q=0.8',
      'Accept-Language': 'zh-CN,zh;q=0.9,en;q=0.8',
      'Referer': referer,
      'Upgrade-Insecure-Requests': '1',
    };
  }

  static Future<void> loadBrowserLikeRequest(
    WebViewController controller,
    String url,
  ) {
    return controller.loadRequest(
      Uri.parse(url),
      headers: browserLikeHeaders(url),
    );
  }

  static const List<String> _securityHints = [
    'sec.douban.com',
    '豆瓣安全中心',
    '验证你是不是机器人',
    '检测到有异常请求',
    '请先验证后继续访问',
  ];

  static Future<DoubanPageSnapshot?> inspectPage(
    WebViewController controller, {
    required List<String> selectors,
  }) async {
    final selectorsJson = json.encode(selectors);

    try {
      final result = await controller.runJavaScriptReturningResult('''
        (() => {
          const selectors = $selectorsJson;
          const href = window.location.href || '';
          const readyState = document.readyState || '';
          const title = document.title || '';
          const bodyText = (
            document.body &&
            (document.body.innerText || document.body.textContent)
          ? (document.body.innerText || document.body.textContent)
              .trim()
              .slice(0, 800)
          : '');
          const hasTarget = selectors.length === 0
            ? true
            : selectors.some((selector) => !!document.querySelector(selector));

          return JSON.stringify({
            href,
            readyState,
            title,
            bodyText,
            hasTarget,
            hasBody: bodyText.length > 0
          });
        })();
      ''');

      final normalized = normalizeJavaScriptResult(result);
      if (normalized.isEmpty) {
        return null;
      }

      final state = json.decode(normalized) as Map<String, dynamic>;
      final href = (state['href'] ?? '').toString();
      final title = (state['title'] ?? '').toString();
      final bodyText = (state['bodyText'] ?? '').toString();
      final combined = '$href\n$title\n$bodyText';
      final isSecurityPage = _securityHints.any(combined.contains);

      return DoubanPageSnapshot(
        href: href,
        readyState: (state['readyState'] ?? '').toString(),
        title: title,
        bodyText: bodyText,
        hasTarget: state['hasTarget'] == true,
        hasBody: state['hasBody'] == true,
        isSecurityPage: isSecurityPage,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<bool> waitForPageReady(
    WebViewController controller, {
    required List<String> selectors,
    String? urlMustContain,
    int maxAttempts = 10,
    Duration interval = const Duration(milliseconds: 400),
    Duration? maxWait,
    bool ignoreSecurityPage = true,
  }) async {
    final deadline = DateTime.now().add(
      maxWait ??
          Duration(milliseconds: interval.inMilliseconds * maxAttempts * 3),
    );
    var effectiveAttempts = 0;

    while (effectiveAttempts < maxAttempts &&
        DateTime.now().isBefore(deadline)) {
      final snapshot = await inspectPage(controller, selectors: selectors);
      if (snapshot != null &&
          snapshot.isReady(urlMustContain: urlMustContain)) {
        return true;
      }

      final shouldSkipAttempt =
          ignoreSecurityPage && (snapshot?.isSecurityPage ?? false);
      if (!shouldSkipAttempt) {
        effectiveAttempts++;
      }

      await Future.delayed(interval);
    }

    return false;
  }

  static String normalizeJavaScriptResult(dynamic result) {
    final raw = result?.toString() ?? '';
    if (raw.isEmpty || raw == 'null' || raw == 'undefined') {
      return '';
    }

    try {
      final decoded = json.decode(raw);
      if (decoded is String) {
        return decoded;
      }
      return json.encode(decoded);
    } catch (_) {
      return raw;
    }
  }
}

class DoubanPageSnapshot {
  final String href;
  final String readyState;
  final String title;
  final String bodyText;
  final bool hasTarget;
  final bool hasBody;
  final bool isSecurityPage;

  const DoubanPageSnapshot({
    required this.href,
    required this.readyState,
    required this.title,
    required this.bodyText,
    required this.hasTarget,
    required this.hasBody,
    required this.isSecurityPage,
  });

  bool isReady({String? urlMustContain}) {
    final urlMatches = urlMustContain == null || href.contains(urlMustContain);
    return (readyState == 'interactive' || readyState == 'complete') &&
        hasBody &&
        hasTarget &&
        urlMatches &&
        !isSecurityPage;
  }
}
