import 'dart:async';
import 'dart:convert';

import 'package:zhenhe/app/services/douban_content_cache.dart';
import 'package:zhenhe/app/services/douban_background_parser.dart';
import 'package:zhenhe/app/services/douban_load_models.dart';
import 'package:zhenhe/app/services/douban_page_client.dart';
import 'package:zhenhe/app/services/douban_proxy_service.dart';
import 'package:zhenhe/app/services/douban_webview_helper.dart';
import 'package:zhenhe/app/data/douban_review_entity.dart';
import 'package:get_storage/get_storage.dart';
import 'package:logger/logger.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// 豆瓣短评服务
class DoubanReviewService {
  static final DoubanReviewService _instance = DoubanReviewService._internal();
  factory DoubanReviewService() => _instance;
  DoubanReviewService._internal();

  final Logger _logger = Logger();
  final GetStorage _storage = GetStorage();
  final DoubanContentCache _contentCache = DoubanContentCache();

  // 缓存键前缀
  static const String _cacheKeyPrefix = 'douban_id_';
  static const String _reviewCacheKeyPrefix = 'short_reviews_v1_';
  static const Duration _reviewFreshFor = Duration(hours: 6);
  static const Duration _reviewStaleFor = Duration(days: 7);

  /// 获取真实豆瓣短评，失败时只返回明确错误或有效缓存。
  Future<DoubanLoadResult<DoubanReviewPage>> fetchReviews(
    String doubanId, {
    int start = 0,
    int limit = 20,
    bool forceRefresh = false,
  }) async {
    final cacheKey = '$_reviewCacheKeyPrefix${doubanId}_${start}_$limit';
    final cached = _contentCache.read<DoubanReviewPage>(
      key: cacheKey,
      freshFor: _reviewFreshFor,
      staleFor: _reviewStaleFor,
      decode: _decodeReviewPage,
    );
    if (!forceRefresh && cached != null && !cached.isStale) {
      return DoubanLoadResult.success(
        cached.data,
        fromCache: true,
        updatedAt: cached.updatedAt,
      );
    }

    final reviewUrl =
        'https://movie.douban.com/subject/$doubanId/comments'
        '?start=$start&limit=$limit&status=P&sort=new_score';
    final pageResult = await DoubanPageClient.instance.fetchParsed(
      key: 'reviews:$doubanId:$start:$limit',
      url: reviewUrl,
      urlMustContain: '/subject/$doubanId/comments',
      selectors: const ['#comments', '.comment-item', '.comment-list'],
      parser: (html) => DoubanBackgroundParser.reviews(html, doubanId),
      parseFailureMessage: '豆瓣短评解析失败',
      interactive: true,
    );
    final page = pageResult.data;
    if (page != null) {
      await _contentCache.write(cacheKey, {
        'reviews': page.reviews.map((review) => review.toJson()).toList(),
        'nextStart': page.nextStart,
      });
      return DoubanLoadResult.success(page, updatedAt: DateTime.now());
    }
    return _reviewFallback(
      cached,
      pageResult.failure ??
          const DoubanFailure(DoubanFailureType.network, '豆瓣短评加载失败'),
    );
  }

  DoubanReviewPage _decodeReviewPage(dynamic data) {
    final map = Map<String, dynamic>.from(data as Map);
    final reviews = (map['reviews'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (item) =>
              DoubanReviewEntity.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
    return DoubanReviewPage(
      reviews: reviews,
      nextStart: map['nextStart'] as int?,
    );
  }

  DoubanLoadResult<DoubanReviewPage> _reviewFallback(
    DoubanCacheHit<DoubanReviewPage>? cached,
    DoubanFailure failure,
  ) {
    if (cached != null) {
      return DoubanLoadResult.success(
        cached.data,
        fromCache: true,
        isStale: true,
        updatedAt: cached.updatedAt,
        warning: failure,
      );
    }
    return DoubanLoadResult.failure(failure);
  }

  /// 通过影片名称搜索豆瓣ID
  /// [movieName] 影片名称
  /// [vodId] 影片ID（用于缓存）
  /// [year] 年份（可选，用于更精确匹配）
  /// [movieType] 类型（可选，movie/tv）
  Future<String?> searchDoubanId({
    required String movieName,
    required int vodId,
    String? year,
    String? movieType,
  }) async {
    try {
      final cacheKey = '$_cacheKeyPrefix$vodId';
      final cachedId = _storage.read<String>(cacheKey);
      if (cachedId != null && cachedId.isNotEmpty) {
        _logger.i('从缓存获取豆瓣ID: $cachedId (影片: $movieName)');
        return cachedId;
      }

      _logger.i('开始搜索豆瓣ID: $movieName (年份: $year)');

      final directResult = await _searchDoubanIdByHttp(
        movieName: movieName,
        year: year,
        movieType: movieType,
      );
      if (directResult != null && directResult.isNotEmpty) {
        _storage.write(cacheKey, directResult);
        return directResult;
      }

      _logger.w('HTTP 搜索豆瓣ID未命中，降级到 WebView: $movieName');
      final webViewResult = await _searchDoubanIdByWebView(
        movieName: movieName,
        year: year,
        movieType: movieType,
      );
      if (webViewResult != null && webViewResult.isNotEmpty) {
        _storage.write(cacheKey, webViewResult);
      }
      return webViewResult;
    } catch (e) {
      _logger.e('搜索豆瓣ID失败: $e');
      return null;
    }
  }

  Future<String?> _searchDoubanIdByHttp({
    required String movieName,
    String? year,
    String? movieType,
  }) async {
    final queries = <String>{
      movieName.trim(),
      if (year != null && year.isNotEmpty) '$movieName $year'.trim(),
    }.where((query) => query.isNotEmpty);

    for (final query in queries) {
      try {
        _logger.i('尝试 HTTP 搜索豆瓣ID: $query');
        final response = await DoubanProxyService.request(
          '/j/subject_suggest',
          'https://movie.douban.com/j/subject_suggest',
          {'q': query},
        );

        final results = _normalizeSuggestResults(response);
        if (results.isEmpty) {
          _logger.w('HTTP 搜索无结果: $query');
          continue;
        }

        final bestMatch = _findBestMatch(results, movieName, year, movieType);
        final doubanId = bestMatch?['id']?.toString();
        if (doubanId != null && doubanId.isNotEmpty) {
          _logger.i('HTTP 搜索命中豆瓣ID: $doubanId (标题: ${bestMatch?['title']})');
          return doubanId;
        }
      } catch (e) {
        _logger.w('HTTP 搜索豆瓣ID失败: $query, error=$e');
      }
    }

    return null;
  }

  Future<String?> _searchDoubanIdByWebView({
    required String movieName,
    String? year,
    String? movieType,
  }) async {
    final completer = Completer<String?>();
    final searchUrl =
        'https://movie.douban.com/j/subject_suggest?q=${Uri.encodeComponent(movieName)}';

    late final WebViewController controller;

    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      // 设置桌面版User-Agent
      ..setUserAgent(DoubanWebViewHelper.desktopUserAgent)
      ..addJavaScriptChannel(
        'DoubanSearchExtractor',
        onMessageReceived: (JavaScriptMessage message) {
          // 检查completer是否已经完成，避免重复complete
          if (completer.isCompleted) {
            _logger.w('Completer已完成，忽略搜索结果');
            return;
          }

          try {
            _logger.i('收到搜索结果数据');
            final data = json.decode(message.message);

            if (data['success'] == true && data['results'] != null) {
              final results = data['results'] as List;
              if (results.isNotEmpty) {
                // 智能匹配最佳结果
                final bestMatch = _findBestMatch(
                  results,
                  movieName,
                  year,
                  movieType,
                );

                if (bestMatch != null) {
                  final doubanId = bestMatch['id']?.toString();
                  if (doubanId != null && doubanId.isNotEmpty) {
                    _logger.i('找到豆瓣ID: $doubanId (标题: ${bestMatch['title']})');

                    completer.complete(doubanId);
                    return;
                  }
                }
              }
            }

            _logger.w('未找到匹配的豆瓣ID');
            completer.complete(null);
          } catch (e) {
            _logger.e('解析搜索结果失败: $e');
            if (!completer.isCompleted) {
              completer.complete(null);
            }
          }
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (String url) async {
            _logger.i('搜索页面加载完成');

            // 检查completer是否已经完成
            if (completer.isCompleted) {
              _logger.w('Completer已完成，忽略页面加载');
              return;
            }

            // 等待页面加载
            await Future.delayed(const Duration(milliseconds: 500));

            // 提取搜索结果
            try {
              if (!completer.isCompleted) {
                await controller.runJavaScript(_getSearchExtractionScript());
              }
            } catch (e) {
              _logger.e('JavaScript执行失败: $e');
              if (!completer.isCompleted) {
                completer.complete(null);
              }
            }
          },
          onWebResourceError: (WebResourceError error) {
            // 忽略资源加载错误（如CSS、JS、图片等）
            // 只要主页面HTML加载成功就可以提取数据
            // ERR_CONTENT_DECODING_FAILED 通常是某些资源的压缩编码问题
            _logger.w('搜索页面资源加载错误: ${error.description} (忽略)');
            // 不要因为资源错误就中断整个流程
          },
        ),
      );

    // 加载搜索API
    await DoubanWebViewHelper.loadBrowserLikeRequest(controller, searchUrl);

    // 设置超时
    final result = await completer.future.timeout(
      const Duration(seconds: 10),
      onTimeout: () {
        _logger.w('搜索豆瓣ID超时');
        return null;
      },
    );

    return result;
  }

  List<Map<String, dynamic>> _normalizeSuggestResults(dynamic response) {
    dynamic data = response;
    if (data is String) {
      try {
        data = json.decode(data);
      } catch (_) {
        return const [];
      }
    }

    if (data is! List) {
      return const [];
    }

    return data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  /// 获取搜索结果提取脚本
  String _getSearchExtractionScript() {
    return '''
      (function() {
        try {
          // 尝试直接从页面获取JSON数据
          const bodyText = document.body.textContent || document.body.innerText;
          
          if (bodyText) {
            try {
              const jsonData = JSON.parse(bodyText);
              if (Array.isArray(jsonData)) {
                DoubanSearchExtractor.postMessage(JSON.stringify({
                  success: true,
                  results: jsonData
                }));
                return;
              }
            } catch (e) {
              console.error('解析JSON失败:', e);
            }
          }
          
          // 如果无法解析，返回空结果
          DoubanSearchExtractor.postMessage(JSON.stringify({
            success: true,
            results: []
          }));
        } catch (error) {
          DoubanSearchExtractor.postMessage(JSON.stringify({
            success: false,
            error: error.toString()
          }));
        }
      })();
    ''';
  }

  /// 智能匹配最佳结果
  Map<String, dynamic>? _findBestMatch(
    List<dynamic> results,
    String targetName,
    String? targetYear,
    String? targetType,
  ) {
    if (results.isEmpty) return null;

    // 评分函数
    int calculateScore(Map<String, dynamic> item) {
      int score = 0;
      final title = item['title']?.toString() ?? '';
      final year = item['year']?.toString() ?? '';
      final type = item['type']?.toString() ?? '';

      // 标题完全匹配：100分
      if (title == targetName) {
        score += 100;
      } else if (title.contains(targetName) || targetName.contains(title)) {
        // 标题包含关系：50分
        score += 50;
      } else {
        // 计算字符串相似度（简单版本）
        final similarity = _calculateSimilarity(title, targetName);
        score += (similarity * 40).toInt();
      }

      // 年份匹配：30分
      if (targetYear != null && targetYear.isNotEmpty && year == targetYear) {
        score += 30;
      }

      // 类型匹配：20分
      if (targetType != null && targetType.isNotEmpty) {
        if (type == targetType) {
          score += 20;
        } else if ((targetType.contains('电视') || targetType.contains('剧')) &&
            type == 'tv') {
          score += 20;
        } else if ((targetType.contains('电影')) && type == 'movie') {
          score += 20;
        }
      }

      return score;
    }

    // 对所有结果评分并排序
    final scoredResults = results.map((item) {
      return {
        'item': item,
        'score': calculateScore(item as Map<String, dynamic>),
      };
    }).toList();

    scoredResults.sort(
      (a, b) => (b['score'] as int).compareTo(a['score'] as int),
    );

    _logger.i('匹配结果排序:');
    for (var i = 0; i < scoredResults.length && i < 3; i++) {
      final result = scoredResults[i];
      final item = result['item'] as Map<String, dynamic>;
      _logger.i(
        '  ${i + 1}. ${item['title']} (${item['year']}) - 得分: ${result['score']}',
      );
    }

    // 返回得分最高的结果（如果得分大于阈值）
    final best = scoredResults.first;
    if ((best['score'] as int) >= 40) {
      return best['item'] as Map<String, dynamic>;
    }

    return null;
  }

  /// 计算字符串相似度（简单版本）
  double _calculateSimilarity(String s1, String s2) {
    if (s1 == s2) return 1.0;
    if (s1.isEmpty || s2.isEmpty) return 0.0;

    // 统计相同字符数量
    int commonChars = 0;
    final s1Chars = s1.split('');
    final s2Chars = s2.split('');

    for (var char in s1Chars) {
      if (s2Chars.contains(char)) {
        commonChars++;
      }
    }

    return commonChars / s1.length.clamp(1, double.infinity);
  }
}
