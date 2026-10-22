import 'dart:async';
import 'package:zhenhe/app/services/douban_webview_helper.dart';
import 'package:zhenhe/app/utils/network/http_manager.dart';
import 'package:zhenhe/app/data/movie_suggest_entity.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'dart:convert';

class DoubanService {
  final Dio _dio = Http.dio;

  Future<List<MovieSuggestEntity>> searchByTitle(String query) async {
    try {
      final res = await _dio.get(
        'https://movie.douban.com/j/subject_suggest',
        queryParameters: {'q': query},
        options: Options(
          headers: {
            'Accept': 'application/json',
            'X-Requested-With': 'XMLHttpRequest',
            'Cookie': 'bid=${_randomBid()}',
            'Accept-Language': 'zh-CN,zh;q=0.9',
            'Referer': 'https://movie.douban.com/',
          },
          receiveTimeout: const Duration(seconds: 10),
        ),
      );
      final data = res.data;
      if (data is List) {
        return data.map<MovieSuggestEntity>((e) {
          final m = MovieSuggestEntity();
          m.title = (e['title'] ?? '').toString();
          m.year = (e['year'] ?? '').toString();
          m.type = (e['type'] ?? '').toString();
          m.img = (e['img'] ?? '').toString();
          m.id = (e['id'] ?? '').toString();
          return m;
        }).toList();
      }
      // 如果接口返回空或非预期，走 WebView 兜底
      return await _searchByWebView(query);
    } catch (_) {}
    // HTTP 失败时走 WebView 兜底
    return await _searchByWebView(query);
  }

  Future<List<MovieSuggestEntity>> searchSmart(
    String title, {
    String? year,
    String? altTitle,
  }) async {
    // 尝试原始标题
    var list = await searchByTitle(title);
    if (list.isNotEmpty) return list;
    // 尝试 标题+年份
    if (year != null && year.isNotEmpty) {
      list = await searchByTitle('$title $year');
      if (list.isNotEmpty) return list;
    }
    // 尝试备选标题
    if (altTitle != null && altTitle.isNotEmpty) {
      list = await searchByTitle(altTitle);
      if (list.isNotEmpty) return list;
    }
    // WebView 兜底
    list = await _searchByWebView(title);
    if (list.isNotEmpty) return list;
    if (year != null && year.isNotEmpty) {
      list = await _searchByWebView('$title $year');
    }
    return list;
  }

  String _randomBid() {
    const chars =
        'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    String id = '';
    for (int i = 0; i < 11; i++) {
      id +=
          chars[(DateTime.now().microsecondsSinceEpoch + i * 31) %
              chars.length];
    }
    return id;
  }

  Future<List<MovieSuggestEntity>> _searchByWebView(String query) async {
    try {
      final completer = Completer<List<MovieSuggestEntity>>();
      late final WebViewController controller;
      controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setUserAgent(
          'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
        )
        ..addJavaScriptChannel(
          'DoubanSuggestExtractor',
          onMessageReceived: (JavaScriptMessage message) {
            try {
              final data = json.decode(message.message);
              if (data['success'] == true) {
                final results = (data['results'] as List?) ?? [];
                final list = results.map<MovieSuggestEntity>((e) {
                  final m = MovieSuggestEntity();
                  m.title = (e['title'] ?? '').toString();
                  m.year = (e['year'] ?? '').toString();
                  m.type = (e['type'] ?? '').toString();
                  m.img = (e['img'] ?? '').toString();
                  m.id = (e['id'] ?? '').toString();
                  return m;
                }).toList();
                if (!completer.isCompleted) completer.complete(list);
              } else {
                if (!completer.isCompleted) completer.complete([]);
              }
            } catch (_) {
              if (!completer.isCompleted) completer.complete([]);
            }
          },
        )
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (String url) async {
              if (completer.isCompleted) return;
              await Future.delayed(const Duration(milliseconds: 400));
              try {
                await controller.runJavaScript(_getSuggestExtractionScript());
              } catch (_) {
                if (!completer.isCompleted) completer.complete([]);
              }
            },
          ),
        );

      final url =
          'https://movie.douban.com/j/subject_suggest?q=${Uri.encodeComponent(query)}';
      await DoubanWebViewHelper.loadBrowserLikeRequest(controller, url);

      return await completer.future.timeout(
        const Duration(seconds: 8),
        onTimeout: () => [],
      );
    } catch (_) {
      return [];
    }
  }

  String _getSuggestExtractionScript() {
    return '''
      (function() {
        try {
          const bodyText = document.body.textContent || document.body.innerText;
          let results = [];
          if (bodyText) {
            try {
              const jsonData = JSON.parse(bodyText);
              if (Array.isArray(jsonData)) {
                results = jsonData;
              }
            } catch (e) {}
          }
          DoubanSuggestExtractor.postMessage(JSON.stringify({ success: true, results }));
        } catch (error) {
          DoubanSuggestExtractor.postMessage(JSON.stringify({ success: false, error: error.toString() }));
        }
      })();
    ''';
  }
}
