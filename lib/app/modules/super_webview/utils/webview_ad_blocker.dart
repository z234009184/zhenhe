import 'dart:collection';
import 'dart:convert';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// WebView 广告拦截规则。
///
/// 网络层规则负责在脚本执行前阻止已知广告资源；文档开始脚本用于处理
/// `window.open` 和页面后续动态插入的广告节点。两者配合可以覆盖 Android、
/// iOS 和 macOS 上不同 WebView 回调能力的差异。
abstract final class WebviewAdBlocker {
  static const Set<String> blockedHosts = {
    'googleads.g.doubleclick.net',
    'googlesyndication.com',
    'googleadservices.com',
    'google-analytics.com',
    'googletagmanager.com',
    'doubleclick.net',
    'connect.facebook.net',
    'amazon-adsystem.com',
    'adsystem.amazon.com',
    'adsystem.amazon.co.jp',
    'adsense.google.com',
    'ads.yahoo.com',
    'advertising.com',
    'adsystem.com',
    'adnxs.com',
    'pos.baidu.com',
    'cpro.baidu.com',
    'hm.baidu.com',
    'hmma.baidu.com',
    'tongji.baidu.com',
    'zz.bdstatic.com',
    'tanx.com',
    'alimama.com',
    'mmstat.com',
    'atm.youku.com',
    'stat.youku.com',
    'e.qq.com',
    'l.qq.com',
    'pingjs.qq.com',
    'tajs.qq.com',
    'hikan.xyz',
    '876869.com',
    'ad.doubanio.com',
    'erebor.douban.com',
    'mobileads.google.com',
    'admob.com',
    'inmobi.com',
    'mobclix.com',
    'millennialmedia.com',
    'scorecardresearch.com',
    'quantserve.com',
    'chartbeat.com',
    'newrelic.com',
    'hotjar.com',
    'fullstory.com',
    'loggly.com',
    'bugsnag.com',
    'sentry.io',

    // playm3u8.cn 解析页当前直接加载的广告脚本。
    'k2n2fzb.com',
    'f3531.top',
  };

  static final String _blockedHostPattern = blockedHosts
      .map((host) => host.replaceAll('.', r'\.'))
      .join('|');

  static List<ContentBlocker> get contentBlockers => [
    ContentBlocker(
      trigger: ContentBlockerTrigger(
        urlFilter:
            '^https?://([^/]+\\.)?($_blockedHostPattern)(:[0-9]+)?(/|\\?|\$)',
      ),
      action: ContentBlockerAction(type: ContentBlockerActionType.BLOCK),
    ),
  ];

  static UnmodifiableListView<UserScript> get initialUserScripts =>
      UnmodifiableListView([
        UserScript(
          groupName: 'zhenhe-ad-blocker',
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
          forMainFrameOnly: false,
          source: _documentStartScript,
        ),
      ]);

  static bool isBlockedUrl(String url) {
    final uri = Uri.tryParse(url);
    final host = uri?.host.toLowerCase();
    if (host == null || host.isEmpty) return false;

    return blockedHosts.any(
      (blockedHost) => host == blockedHost || host.endsWith('.$blockedHost'),
    );
  }

  static String get _documentStartScript =>
      '''
    (function() {
      if (window.__zhenheAdBlockerInstalled) return;
      window.__zhenheAdBlockerInstalled = true;

      const blockedHosts = new Set(${jsonEncode(blockedHosts.toList())});

      function isBlockedUrl(value) {
        if (!value) return false;
        try {
          const host = new URL(value, document.baseURI).hostname.toLowerCase();
          for (const blockedHost of blockedHosts) {
            if (host === blockedHost || host.endsWith('.' + blockedHost)) {
              return true;
            }
          }
        } catch (_) {}
        return false;
      }

      function removeBlockedNode(node) {
        if (!node || node.nodeType !== Node.ELEMENT_NODE) return;
        const element = node;
        const candidates = [element, ...element.querySelectorAll(
          'script[src], iframe[src], img[src], a[href], ins'
        )];
        for (const candidate of candidates) {
          const url = candidate.src || candidate.href || '';
          const adUnionNode = candidate.tagName === 'INS' &&
              candidate.id && window.adbyunion &&
              window.adbyunion.indexOf(candidate.id) >= 0;
          if (isBlockedUrl(url) || adUnionNode) {
            candidate.remove();
          }
        }
      }

      const originalOpen = window.open;
      window.open = function(url) {
        if (isBlockedUrl(url)) return null;
        return originalOpen.apply(window, arguments);
      };

      document.addEventListener('click', function(event) {
        const anchor = event.target && event.target.closest
            ? event.target.closest('a[href]')
            : null;
        if (anchor && isBlockedUrl(anchor.href)) {
          event.preventDefault();
          event.stopImmediatePropagation();
        }
      }, true);

      const startObserver = function() {
        if (!document.documentElement) return;
        removeBlockedNode(document.documentElement);
        new MutationObserver(function(mutations) {
          for (const mutation of mutations) {
            for (const node of mutation.addedNodes) removeBlockedNode(node);
          }
        }).observe(document.documentElement, { childList: true, subtree: true });
      };

      if (document.documentElement) {
        startObserver();
      } else {
        document.addEventListener('DOMContentLoaded', startObserver, {
          once: true
        });
      }
    })();
  ''';
}
