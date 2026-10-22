import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:get/get.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher_string.dart';
import 'package:dio/dio.dart';

import '../../../utils/toast_util.dart';
import '../../../design/colors/app_colors.dart';
import '../../../../app_session.dart';
import '../../../routes/app_pages.dart';
import '../utils/webview_ad_blocker.dart';

/// 超级强大的WebView控制器
/// 功能包括：广告拦截、图片保存、完整日志、豆瓣拦截、长按菜单等
class SuperWebviewController extends GetxController with StateMixin<bool> {
  // WebView控制器
  InAppWebViewController? webViewController;

  // 页面状态
  final RxString webTitle = ''.obs;
  final RxString currentUrl = ''.obs;
  final RxBool isLoading = false.obs;
  final RxBool canGoBack = false.obs;
  final RxBool canGoForward = false.obs;
  final RxInt loadProgress = 0.obs;
  final RxBool isLandscape = false.obs;
  final RxBool isSecure = false.obs;

  // 统计信息
  final RxInt blockedAdsCount = 0.obs;
  final RxInt totalRequests = 0.obs;
  final RxList<String> requestHistory = <String>[].obs;

  // 初始URL
  String get initialUrl => Get.arguments ?? '';

  // 恶意网站拦截列表
  final List<String> maliciousSites = [
    'phishing-site.com',
    'malware-site.com',
    'spam-site.com',
  ];

  @override
  void onInit() {
    super.onInit();
    change(false, status: RxStatus.loading());
    _initializeWebView();
  }

  @override
  void onClose() {
    // 恢复竖屏
    if (isLandscape.value) {
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    }
    super.onClose();
  }

  /// 初始化WebView设置
  void _initializeWebView() {
    logger.i('SuperWebView: 初始化WebView控制器');
    change(true, status: RxStatus.success());
  }

  /// WebView创建完成回调
  Future<void> onWebViewCreated(InAppWebViewController controller) async {
    webViewController = controller;
    logger.i('SuperWebView: WebView创建完成');

    // 添加JavaScript处理器
    _addJavaScriptHandlers();

    // 统一由 Controller 在处理器注册完成后加载一次，避免依赖各平台不同的
    // initialUrlRequest 时序，也不会重复执行页面脚本。
    if (initialUrl.isNotEmpty) {
      await loadUrl(initialUrl);
    } else {
      isLoading.value = false;
      webTitle.value = '网页地址为空';
    }
  }

  /// 添加JavaScript处理器
  void _addJavaScriptHandlers() {
    // 豆瓣电影点击处理器
    webViewController?.addJavaScriptHandler(
      handlerName: 'DoubanMovieHandler',
      callback: (args) {
        if (args.isNotEmpty) {
          _handleDoubanMovieClick(args[0].toString());
        }
      },
    );

    // 图片长按处理器
    webViewController?.addJavaScriptHandler(
      handlerName: 'ImageLongPressHandler',
      callback: (args) {
        if (args.isNotEmpty) {
          _handleImageLongPress(args[0].toString());
        }
      },
    );

    // 页面信息处理器
    webViewController?.addJavaScriptHandler(
      handlerName: 'PageInfoHandler',
      callback: (args) {
        if (args.isNotEmpty) {
          logger.i('SuperWebView: 页面信息 - ${args[0]}');
        }
      },
    );

    // 控制台日志处理器
    webViewController?.addJavaScriptHandler(
      handlerName: 'ConsoleLogHandler',
      callback: (args) {
        if (args.isNotEmpty) {
          logger.d('SuperWebView: JS控制台 - ${args[0]}');
        }
      },
    );
  }

  /// 页面开始加载
  void onLoadStart(InAppWebViewController controller, WebUri? url) {
    if (url != null) {
      currentUrl.value = url.toString();
      isLoading.value = true;
      logger.i('SuperWebView: 页面开始加载 - ${url.toString()}');

      // 记录请求历史
      if (!requestHistory.contains(url.toString())) {
        requestHistory.add(url.toString());
        totalRequests.value++;
      }

      // 检查是否为HTTPS
      isSecure.value = url.toString().startsWith('https://');
    }
  }

  /// 页面加载完成
  void onLoadStop(InAppWebViewController controller, WebUri? url) async {
    if (url != null) {
      currentUrl.value = url.toString();
      isLoading.value = false;

      // 获取页面标题
      final title = (await controller.getTitle())?.trim();
      webTitle.value = title?.isNotEmpty == true
          ? title!
          : _fallbackTitle(url.toString());

      // 更新导航状态
      canGoBack.value = await controller.canGoBack();
      canGoForward.value = await controller.canGoForward();

      logger.i('SuperWebView: 页面加载完成 - ${url.toString()}');
      logger.i('SuperWebView: 页面标题 - ${webTitle.value}');

      // 注入增强脚本
      await _injectEnhancementScripts(url.toString());
    }
  }

  /// 加载进度更新
  void onProgressChanged(InAppWebViewController controller, int progress) {
    loadProgress.value = progress;
    logger.d('SuperWebView: 加载进度 - $progress%');
  }

  /// 页面加载错误
  void onLoadError(
    InAppWebViewController controller,
    Uri? url,
    int code,
    String message,
  ) {
    isLoading.value = false;

    // 检查是否为帧加载中断（下载或外部链接触发的正常行为）
    // macOS 上 code=-1，message 中包含 "code=102, Frame load interrupted"
    // iOS/Android 上可能是 code=102 或 code=-999
    if (code == 102 ||
        code == -999 ||
        (code == -1 && message.contains('code=102')) ||
        message.contains('Frame load interrupted') ||
        message.contains('cancelled')) {
      logger.d('SuperWebView: 帧加载中断（正常行为）- URL: $url, Code: $code');
      return;
    }

    logger.e(
      'SuperWebView: 页面加载错误 - URL: $url, Code: $code, Message: $message',
    );
    ToastUtil.show('页面加载失败: $message');
  }

  /// HTTP错误
  void onLoadHttpError(
    InAppWebViewController controller,
    Uri? url,
    int statusCode,
    String description,
  ) {
    logger.e(
      'SuperWebView: HTTP错误 - URL: $url, Status: $statusCode, Description: $description',
    );
    if (statusCode >= 400) {
      ToastUtil.show('HTTP错误: $statusCode');
    }
  }

  /// 下载请求处理
  void onDownloadStartRequest(
    InAppWebViewController controller,
    DownloadStartRequest downloadStartRequest,
  ) {
    final url = downloadStartRequest.url.toString();
    final mimeType = downloadStartRequest.mimeType ?? '';
    final suggestedFilename = downloadStartRequest.suggestedFilename ?? '';

    logger.i('SuperWebView: 检测到下载请求');
    logger.i('SuperWebView: 下载URL - $url');
    logger.i('SuperWebView: MIME类型 - $mimeType');
    logger.i('SuperWebView: 建议文件名 - $suggestedFilename');

    // 使用外部浏览器打开下载链接
    ToastUtil.show('正在跳转到外部浏览器下载...');
    launchUrlString(url, mode: LaunchMode.externalApplication);
  }

  /// 资源请求拦截 - 广告拦截和日志记录
  Future<WebResourceResponse?> shouldInterceptRequest(
    InAppWebViewController controller,
    WebResourceRequest request,
  ) async {
    final url = request.url.toString();

    // 记录所有请求
    logger.d('SuperWebView: 资源请求 - $url');

    // 检查是否为广告
    if (_isAdRequest(url)) {
      blockedAdsCount.value++;
      logger.w('SuperWebView: 拦截广告 - $url');

      // 返回空响应拦截广告
      return WebResourceResponse(
        contentType: 'text/plain',
        data: Uint8List.fromList([]),
        statusCode: 204,
      );
    }

    // 检查恶意网站
    if (_isMaliciousRequest(url)) {
      logger.e('SuperWebView: 拦截恶意网站 - $url');
      ToastUtil.show('已拦截恶意网站访问');
      return WebResourceResponse(
        contentType: 'text/html',
        data: Uint8List.fromList(
          '<!DOCTYPE html><html><body><h1>恶意网站已被拦截</h1></body></html>'
              .codeUnits,
        ),
        statusCode: 403,
      );
    }

    return null; // 允许请求继续
  }

  /// 导航请求处理
  Future<NavigationActionPolicy?> shouldOverrideUrlLoading(
    InAppWebViewController controller,
    NavigationAction navigationAction,
  ) async {
    final url = navigationAction.request.url.toString();

    logger.i('SuperWebView: 导航请求 - $url');
    logger.i('SuperWebView: 请求类型 - ${navigationAction.navigationType}');
    logger.i('SuperWebView: 是否主框架 - ${navigationAction.isForMainFrame}');

    // 检查特殊协议
    if (url.startsWith('tel:') ||
        url.startsWith('mailto:') ||
        url.startsWith('sms:')) {
      logger.i('SuperWebView: 打开外部应用 - $url');
      launchUrlString(url);
      return NavigationActionPolicy.CANCEL;
    }

    // 检查是否为视频/音频下载请求
    if (_isDownloadableMedia(url)) {
      logger.i('SuperWebView: 检测到媒体下载请求，使用外部浏览器打开 - $url');
      ToastUtil.show('正在跳转到外部浏览器下载...');
      launchUrlString(url, mode: LaunchMode.externalApplication);
      return NavigationActionPolicy.CANCEL;
    }

    // 检查是否需要拦截
    if (_shouldBlockNavigation(url)) {
      logger.w('SuperWebView: 导航被拦截 - $url');
      ToastUtil.show('该链接已被拦截');
      return NavigationActionPolicy.CANCEL;
    }

    return NavigationActionPolicy.ALLOW;
  }

  /// 检查是否为可下载的媒体文件
  bool _isDownloadableMedia(String url) {
    final lowerUrl = url.toLowerCase();

    // 检查常见的视频/音频扩展名
    final mediaExtensions = [
      '.mp4',
      '.mkv',
      '.avi',
      '.mov',
      '.wmv',
      '.flv',
      '.webm',
      '.m4v',
      '.mp3',
      '.wav',
      '.flac',
      '.aac',
      '.ogg',
      '.m4a',
    ];

    // 检查是否包含视频扩展名
    for (final ext in mediaExtensions) {
      if (lowerUrl.contains(ext)) {
        return true;
      }
    }

    // 解码 URL 以便检测编码后的参数
    String decodedUrl = lowerUrl;
    try {
      decodedUrl = Uri.decodeComponent(lowerUrl);
    } catch (_) {}

    // 检查常见的视频代理/下载服务 URL 特征
    if (lowerUrl.contains('mime_type=video') ||
        lowerUrl.contains('mime_type=audio') ||
        lowerUrl.contains('mime_type%3dvideo') || // URL 编码形式
        lowerUrl.contains('mime_type%3daudio') ||
        decodedUrl.contains('mime_type=video') ||
        decodedUrl.contains('mime_type=audio') ||
        (lowerUrl.contains('proxyurl=') &&
            (lowerUrl.contains('video') || decodedUrl.contains('video')))) {
      return true;
    }

    // 检查已知的视频代理服务域名
    final videoProxyDomains = [
      'svproxy.',
      'proxy.168299',
      'douyinvod.com',
      'douyin.com/video',
    ];

    for (final domain in videoProxyDomains) {
      if (lowerUrl.contains(domain)) {
        return true;
      }
    }

    return false;
  }

  /// 长按上下文菜单
  void onCreateContextMenu(
    InAppWebViewController controller,
    ContextMenu contextMenu,
    InAppWebViewHitTestResult hitTestResult,
  ) {
    logger.i('SuperWebView: 创建上下文菜单 - ${hitTestResult.type}');

    // 清空默认菜单项
    contextMenu.menuItems.clear();

    // 如果是图片，添加保存图片选项
    if (hitTestResult.type ==
            InAppWebViewHitTestResultType.SRC_IMAGE_ANCHOR_TYPE ||
        hitTestResult.type == InAppWebViewHitTestResultType.IMAGE_TYPE) {
      final imageUrl = hitTestResult.extra;
      if (imageUrl != null && imageUrl.isNotEmpty) {
        contextMenu.menuItems.add(
          ContextMenuItem(
            id: 1,
            title: "保存图片",
            action: () async {
              await _saveImageFromUrl(imageUrl);
            },
          ),
        );

        contextMenu.menuItems.add(
          ContextMenuItem(
            id: 2,
            title: "复制图片链接",
            action: () async {
              await Clipboard.setData(ClipboardData(text: imageUrl));
              ToastUtil.show('图片链接已复制');
            },
          ),
        );
      }
    }

    // 如果是链接，添加链接相关选项
    if (hitTestResult.type == InAppWebViewHitTestResultType.SRC_ANCHOR_TYPE ||
        hitTestResult.type ==
            InAppWebViewHitTestResultType.SRC_IMAGE_ANCHOR_TYPE) {
      final linkUrl = hitTestResult.extra;
      if (linkUrl != null && linkUrl.isNotEmpty) {
        contextMenu.menuItems.add(
          ContextMenuItem(
            id: 3,
            title: "复制链接",
            action: () async {
              await Clipboard.setData(ClipboardData(text: linkUrl));
              ToastUtil.show('链接已复制');
            },
          ),
        );

        contextMenu.menuItems.add(
          ContextMenuItem(
            id: 4,
            title: "在新窗口打开",
            action: () async {
              Get.toNamed(Routes.SUPER_WEBVIEW, arguments: linkUrl);
            },
          ),
        );
      }
    }

    // 通用选项
    contextMenu.menuItems.add(
      ContextMenuItem(
        id: 5,
        title: "刷新页面",
        action: () async {
          await reload();
        },
      ),
    );

    contextMenu.menuItems.add(
      ContextMenuItem(
        id: 6,
        title: "复制页面链接",
        action: () async {
          await Clipboard.setData(ClipboardData(text: currentUrl.value));
          ToastUtil.show('页面链接已复制');
        },
      ),
    );
  }

  /// 权限请求处理
  Future<PermissionResponse?> onPermissionRequest(
    InAppWebViewController controller,
    PermissionRequest permissionRequest,
  ) async {
    logger.i('SuperWebView: 权限请求 - ${permissionRequest.resources}');

    // 显示权限请求对话框
    final result = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('权限请求'),
        content: Text('网站请求以下权限：\n${permissionRequest.resources.join('\n')}'),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('拒绝'),
          ),
          TextButton(
            onPressed: () => Get.back(result: true),
            child: const Text('允许'),
          ),
        ],
      ),
    );

    return PermissionResponse(
      resources: permissionRequest.resources,
      action: result == true
          ? PermissionResponseAction.GRANT
          : PermissionResponseAction.DENY,
    );
  }

  /// 控制台消息处理
  void onConsoleMessage(
    InAppWebViewController controller,
    ConsoleMessage consoleMessage,
  ) {
    final level = consoleMessage.messageLevel;
    final message = consoleMessage.message;

    switch (level) {
      case ConsoleMessageLevel.ERROR:
        logger.e('SuperWebView: JS错误 - $message');
        break;
      case ConsoleMessageLevel.WARNING:
        logger.w('SuperWebView: JS警告 - $message');
        break;
      case ConsoleMessageLevel.DEBUG:
        logger.d('SuperWebView: JS调试 - $message');
        break;
      default:
        logger.i('SuperWebView: JS日志 - $message');
    }
  }

  /// 注入增强脚本
  Future<void> _injectEnhancementScripts(String url) async {
    try {
      // 注入基础增强脚本
      await _injectBaseEnhancementScript();

      // 如果是豆瓣页面，注入豆瓣特定脚本
      if (url.contains('douban.com')) {
        await _injectDoubanScript();
      }

      // 注入图片长按脚本
      await _injectImageLongPressScript();

      // 注入控制台重定向脚本
      await _injectConsoleRedirectScript();

      logger.i('SuperWebView: 增强脚本注入完成');
    } catch (e) {
      logger.e('SuperWebView: 注入增强脚本失败 - $e');
    }
  }

  /// 注入基础增强脚本
  Future<void> _injectBaseEnhancementScript() async {
    const script = '''
      (function() {
        console.log('SuperWebView: 基础增强脚本已加载');
        
        // 禁用页面缩放
        var viewport = document.querySelector('meta[name="viewport"]');
        if (viewport) {
          viewport.setAttribute('content', 'width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no');
        } else {
          var meta = document.createElement('meta');
          meta.name = 'viewport';
          meta.content = 'width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no';
          document.head.appendChild(meta);
        }
        
        // 发送页面信息
        if (window.flutter_inappwebview && window.flutter_inappwebview.callHandler) {
          window.flutter_inappwebview.callHandler('PageInfoHandler', {
            title: document.title,
            url: window.location.href,
            domain: window.location.hostname,
            protocol: window.location.protocol,
            userAgent: navigator.userAgent
          });
        }
        
        // 监听页面变化
        var observer = new MutationObserver(function(mutations) {
          mutations.forEach(function(mutation) {
            if (mutation.type === 'childList' && mutation.addedNodes.length > 0) {
              console.log('SuperWebView: 页面内容发生变化');
            }
          });
        });
        
        observer.observe(document.body, {
          childList: true,
          subtree: true
        });
        
      })();
    ''';

    await webViewController?.evaluateJavascript(source: script);
  }

  /// 注入豆瓣脚本
  Future<void> _injectDoubanScript() async {
    const script = '''
      (function() {
        console.log('SuperWebView: 豆瓣增强脚本已加载');
        
        // 防止重复注入
        if (window.doubanScriptInjected) {
          return;
        }
        window.doubanScriptInjected = true;
        
        // 延迟执行，等待页面完全加载
        setTimeout(function() {
          console.log('SuperWebView: 开始添加豆瓣电影点击监听器');
          
          document.addEventListener('click', function(event) {
            var target = event.target;
            var movieTitle = '';
            var movieYear = '';
            var movieRating = '';
            
            console.log('SuperWebView: 点击事件触发，目标:', target.tagName, target.className);
            
            // 查找包含电影信息的父元素
            var element = target;
            var maxDepth = 15;
            var depth = 0;
            
            while (element && depth < maxDepth) {
              // 检查是否为电影容器元素
              if (element.classList && (
                element.classList.contains('cover-wp') ||
                element.classList.contains('title-wrapper') ||
                element.classList.contains('item-root') ||
                element.classList.contains('title-link') ||
                element.classList.contains('movie-item-info') ||
                element.classList.contains('annual-movie-item') ||
                element.classList.contains('annual-item') ||
                element.classList.contains('subject-item') ||
                element.classList.contains('item') ||
                element.classList.contains('pic') ||
                element.classList.contains('info') ||
                element.classList.contains('hd') ||
                element.classList.contains('bd') ||
                element.classList.contains('movie-card') ||
                element.classList.contains('subject-card') ||
                element.classList.contains('card-item') ||
                element.classList.contains('list-item') ||
                element.classList.contains('grid-item') ||
                element.getAttribute('data-testid') === 'movie-item' ||
                element.getAttribute('data-type') === 'movie' ||
                element.getAttribute('data-subject-id')
              )) {
                console.log('SuperWebView: 找到电影容器元素');
                
                // 提取电影标题
                var titleSelectors = [
                  '.title-link', '.title', '.subject-title', 
                  'h3', 'h4', '.movie-title', '.name', 
                  'a[title]', 'a', '.title-wrapper a'
                ];
                
                for (var i = 0; i < titleSelectors.length; i++) {
                  var titleElement = element.querySelector(titleSelectors[i]);
                  if (titleElement) {
                    movieTitle = titleElement.textContent || titleElement.title || titleElement.getAttribute('title') || '';
                    movieTitle = movieTitle.trim();
                    if (movieTitle) {
                      console.log('SuperWebView: 提取到标题:', movieTitle);
                      break;
                    }
                  }
                }
                
                // 提取年份
                var yearSelectors = ['.year', '.pub', '.pubdate', '.meta'];
                for (var i = 0; i < yearSelectors.length; i++) {
                  var yearElement = element.querySelector(yearSelectors[i]);
                  if (yearElement) {
                    movieYear = yearElement.textContent.trim();
                    break;
                  }
                }
                
                // 提取评分
                var ratingSelectors = ['.rating_num', '.rating', '.score', '.average'];
                for (var i = 0; i < ratingSelectors.length; i++) {
                  var ratingElement = element.querySelector(ratingSelectors[i]);
                  if (ratingElement) {
                    movieRating = ratingElement.textContent.trim();
                    break;
                  }
                }
                
                break;
              }
              
              // 检查链接元素
              if (element.tagName === 'A' && element.href && 
                  (element.href.includes('/subject/') || element.href.includes('/movie/'))) {
                movieTitle = element.textContent || element.title || element.getAttribute('title') || '';
                movieTitle = movieTitle.trim();
                console.log('SuperWebView: 从链接提取标题:', movieTitle);
                break;
              }
              
              // 检查图片元素
              if (element.tagName === 'IMG' && element.alt) {
                movieTitle = element.alt.trim();
                console.log('SuperWebView: 从图片alt提取标题:', movieTitle);
                break;
              }
              
              element = element.parentElement;
              depth++;
            }
            
            // 清理电影标题
            if (movieTitle) {
              console.log('SuperWebView: 原始标题:', movieTitle);
              
              // 清理标题
              movieTitle = movieTitle.replace(/\\s+/g, ' ').trim();
              movieTitle = movieTitle.replace(/\\s*\\(\\d{4}\\)\\s*/, '');
              movieTitle = movieTitle.replace(/\\s*\\d{4}\\s*/, '');
              movieTitle = movieTitle.replace(/\\s*\\d+\\.\\d+\\s*/, '');
              movieTitle = movieTitle.replace(/^\\d+\\.\\s*/, '');
              movieTitle = movieTitle.replace(/\\s*(豆瓣|电影|电视剧|观看|播放|详情).*/, '');
              movieTitle = movieTitle.replace(/\\s*(\\d+分钟|\\d+集).*/, '');
              movieTitle = movieTitle.replace(/\\s*导演:.*/, '');
              movieTitle = movieTitle.replace(/\\s*主演:.*/, '');
              movieTitle = movieTitle.trim();
              
              console.log('SuperWebView: 清理后标题:', movieTitle);
              
              if (movieTitle.length > 0 && movieTitle.length < 100) {
                console.log('SuperWebView: 检测到有效电影点击:', movieTitle);
                
                // 阻止默认行为
                event.preventDefault();
                event.stopPropagation();
                
                // 构建数据
                var movieData = movieTitle;
                if (movieYear) movieData += '|' + movieYear;
                if (movieRating) movieData += '|' + movieRating;
                
                console.log('SuperWebView: 发送电影数据:', movieData);
                
                // 发送到Flutter
                if (window.flutter_inappwebview && window.flutter_inappwebview.callHandler) {
                  window.flutter_inappwebview.callHandler('DoubanMovieHandler', movieData);
                } else {
                  console.log('SuperWebView: DoubanMovieHandler 不可用');
                }
                
                return false;
              }
            }
          }, true);
          
          console.log('SuperWebView: 豆瓣电影点击监听器已添加');
        }, 1000);
        
      })();
    ''';

    await webViewController?.evaluateJavascript(source: script);
  }

  /// 注入图片长按脚本
  Future<void> _injectImageLongPressScript() async {
    const script = '''
      (function() {
        console.log('SuperWebView: 图片长按脚本已加载');
        
        var longPressTimer;
        var longPressThreshold = 500; // 长按阈值500ms
        
        document.addEventListener('touchstart', function(event) {
          if (event.target.tagName === 'IMG') {
            longPressTimer = setTimeout(function() {
              var imgSrc = event.target.src;
              if (imgSrc) {
                console.log('SuperWebView: 检测到图片长按:', imgSrc);
                if (window.flutter_inappwebview && window.flutter_inappwebview.callHandler) {
                  window.flutter_inappwebview.callHandler('ImageLongPressHandler', imgSrc);
                }
              }
            }, longPressThreshold);
          }
        });
        
        document.addEventListener('touchend', function(event) {
          if (longPressTimer) {
            clearTimeout(longPressTimer);
            longPressTimer = null;
          }
        });
        
        document.addEventListener('touchmove', function(event) {
          if (longPressTimer) {
            clearTimeout(longPressTimer);
            longPressTimer = null;
          }
        });
        
      })();
    ''';

    await webViewController?.evaluateJavascript(source: script);
  }

  /// 注入控制台重定向脚本
  Future<void> _injectConsoleRedirectScript() async {
    const script = '''
      (function() {
        var originalLog = console.log;
        var originalError = console.error;
        var originalWarn = console.warn;
        var originalInfo = console.info;
        
        console.log = function() {
          originalLog.apply(console, arguments);
          if (window.flutter_inappwebview && window.flutter_inappwebview.callHandler) {
            window.flutter_inappwebview.callHandler('ConsoleLogHandler', '[LOG] ' + Array.prototype.slice.call(arguments).join(' '));
          }
        };
        
        console.error = function() {
          originalError.apply(console, arguments);
          if (window.flutter_inappwebview && window.flutter_inappwebview.callHandler) {
            window.flutter_inappwebview.callHandler('ConsoleLogHandler', '[ERROR] ' + Array.prototype.slice.call(arguments).join(' '));
          }
        };
        
        console.warn = function() {
          originalWarn.apply(console, arguments);
          if (window.flutter_inappwebview && window.flutter_inappwebview.callHandler) {
            window.flutter_inappwebview.callHandler('ConsoleLogHandler', '[WARN] ' + Array.prototype.slice.call(arguments).join(' '));
          }
        };
        
        console.info = function() {
          originalInfo.apply(console, arguments);
          if (window.flutter_inappwebview && window.flutter_inappwebview.callHandler) {
            window.flutter_inappwebview.callHandler('ConsoleLogHandler', '[INFO] ' + Array.prototype.slice.call(arguments).join(' '));
          }
        };
        
        console.log('SuperWebView: 控制台重定向脚本已加载');
      })();
    ''';

    await webViewController?.evaluateJavascript(source: script);
  }

  /// 处理豆瓣电影点击
  void _handleDoubanMovieClick(String movieData) {
    try {
      logger.i('SuperWebView: 豆瓣电影点击数据 - $movieData');
      HapticFeedback.lightImpact();

      // 解析电影数据
      Map<String, dynamic> data = {};
      if (movieData.contains('|')) {
        List<String> parts = movieData.split('|');
        data['title'] = parts[0].trim();
        if (parts.length > 1) data['year'] = parts[1].trim();
        if (parts.length > 2) data['rating'] = parts[2].trim();
      } else {
        data['title'] = movieData.trim();
      }

      String movieTitle = data['title'] ?? '';
      if (movieTitle.isNotEmpty) {
        logger.i('SuperWebView: 准备搜索电影 - $movieTitle');
        Get.toNamed(Routes.SEARCH, arguments: movieTitle);
      }
    } catch (e) {
      logger.e('SuperWebView: 处理豆瓣电影点击失败 - $e');
    }
  }

  /// 处理图片长按
  void _handleImageLongPress(String imageUrl) {
    try {
      logger.i('SuperWebView: 图片长按 - $imageUrl');
      HapticFeedback.mediumImpact();

      // 显示图片操作菜单
      Get.bottomSheet(
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '图片操作',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              ListTile(
                leading: const Icon(Icons.save_alt),
                title: const Text('保存图片'),
                onTap: () async {
                  Get.back();
                  await _saveImageFromUrl(imageUrl);
                },
              ),
              ListTile(
                leading: const Icon(Icons.copy),
                title: const Text('复制图片链接'),
                onTap: () async {
                  Get.back();
                  await Clipboard.setData(ClipboardData(text: imageUrl));
                  ToastUtil.show('图片链接已复制');
                },
              ),
              ListTile(
                leading: const Icon(Icons.open_in_new),
                title: const Text('在新窗口打开'),
                onTap: () {
                  Get.back();
                  Get.toNamed(Routes.SUPER_WEBVIEW, arguments: imageUrl);
                },
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      logger.e('SuperWebView: 处理图片长按失败 - $e');
    }
  }

  /// 从 URL 保存图片
  Future<void> _saveImageFromUrl(String imageUrl) async {
    try {
      logger.i('SuperWebView: 开始保存图片 - $imageUrl');
      ToastUtil.show('正在保存图片...');

      final dio = Dio();
      final fileName =
          'SuperWebView_${DateTime.now().millisecondsSinceEpoch}.jpg';

      if (GetPlatform.isMobile) {
        // 移动端：使用 gal 保存到相册
        final hasAccess = await Gal.hasAccess();
        if (!hasAccess) {
          await Gal.requestAccess();
          if (!await Gal.hasAccess()) {
            ToastUtil.show('需要相册权限才能保存图片');
            return;
          }
        }

        // 下载图片到临时目录
        final tempDir = await getTemporaryDirectory();
        final filePath = '${tempDir.path}/$fileName';

        await dio.download(imageUrl, filePath);

        // 保存到相册
        await Gal.putImage(filePath);
        logger.i('SuperWebView: 图片保存成功');
        ToastUtil.show('图片已保存到相册');
        HapticFeedback.lightImpact();

        // 清理临时文件
        try {
          final tempFile = File(filePath);
          if (await tempFile.exists()) {
            await tempFile.delete();
          }
        } catch (_) {}
      } else {
        // 桌面端：保存到下载目录
        final directory = await getDownloadsDirectory();
        if (directory == null) {
          ToastUtil.show('无法访问下载目录');
          return;
        }

        // 创建图片保存目录
        final imageDir = Directory('${directory.path}/Zhenhe/Images');
        if (!await imageDir.exists()) {
          await imageDir.create(recursive: true);
        }

        final filePath = '${imageDir.path}/$fileName';

        await dio.download(imageUrl, filePath);

        logger.i('SuperWebView: 图片保存成功');
        ToastUtil.show('图片已保存到: ${imageDir.path}');
        HapticFeedback.lightImpact();
      }
    } on GalException catch (e) {
      logger.e('SuperWebView: 保存图片失败 - ${e.type.message}');
      ToastUtil.show('保存图片失败: ${e.type.message}');
    } catch (e) {
      logger.e('SuperWebView: 保存图片异常 - $e');
      ToastUtil.show('保存图片失败: $e');
    }
  }

  /// 检查是否为广告请求
  bool _isAdRequest(String url) {
    return WebviewAdBlocker.isBlockedUrl(url);
  }

  /// 检查是否为恶意请求
  bool _isMaliciousRequest(String url) {
    return maliciousSites.any((site) => url.contains(site));
  }

  /// 检查是否应该拦截导航
  bool _shouldBlockNavigation(String url) {
    return WebviewAdBlocker.isBlockedUrl(url);
  }

  // ========== 公共方法 ==========

  /// 加载URL
  Future<void> loadUrl(String url) async {
    try {
      logger.i('SuperWebView: 加载URL - $url');
      isLoading.value = true;
      loadProgress.value = 0;
      await webViewController?.loadUrl(
        urlRequest: URLRequest(url: WebUri(url)),
      );
    } catch (e) {
      isLoading.value = false;
      logger.e('SuperWebView: 加载URL失败 - $e');
      ToastUtil.show('加载失败: $e');
    }
  }

  String _fallbackTitle(String url) {
    final uri = Uri.tryParse(url);
    return uri?.host.isNotEmpty == true ? uri!.host : '网页播放';
  }

  /// 重新加载
  Future<void> reload() async {
    try {
      logger.i('SuperWebView: 重新加载页面');
      await webViewController?.reload();
    } catch (e) {
      logger.e('SuperWebView: 重新加载失败 - $e');
    }
  }

  /// 返回上一页
  Future<void> goBack() async {
    try {
      if (await webViewController?.canGoBack() == true) {
        logger.i('SuperWebView: 返回上一页');
        await webViewController?.goBack();
      } else {
        logger.i('SuperWebView: 无法返回，关闭页面');
        Get.back();
      }
    } catch (e) {
      logger.e('SuperWebView: 返回失败 - $e');
    }
  }

  /// 前进到下一页
  Future<void> goForward() async {
    try {
      if (await webViewController?.canGoForward() == true) {
        logger.i('SuperWebView: 前进到下一页');
        await webViewController?.goForward();
      }
    } catch (e) {
      logger.e('SuperWebView: 前进失败 - $e');
    }
  }

  /// 旋转屏幕
  void rotateScreen() {
    if (!GetPlatform.isMobile) return;

    HapticFeedback.lightImpact();
    isLandscape.value = !isLandscape.value;

    if (isLandscape.value) {
      logger.i('SuperWebView: 切换到横屏');
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      logger.i('SuperWebView: 切换到竖屏');
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    }
  }

  /// 在外部浏览器打开
  Future<void> openInExternalBrowser() async {
    try {
      final url = currentUrl.value;
      if (url.isEmpty) return;

      logger.i('SuperWebView: 在外部浏览器打开 - $url');

      // 复制链接到剪贴板
      await Clipboard.setData(ClipboardData(text: url));

      // 尝试打开夸克浏览器
      final quarkUrl = 'quark://${url.replaceAll(RegExp(r'^https?://'), '')}';

      if (await canLaunchUrlString(quarkUrl)) {
        final result = await Get.dialog<bool>(
          AlertDialog(
            title: const Text('夸克浏览器'),
            content: const Text('已复制链接，即将打开夸克浏览器（体验更佳）'),
            actions: [
              TextButton(
                onPressed: () => Get.back(result: false),
                child: const Text('取消'),
              ),
              TextButton(
                onPressed: () => Get.back(result: true),
                child: const Text('确定'),
              ),
            ],
          ),
        );

        if (result == true) {
          await launchUrlString(quarkUrl);
        }
      } else {
        // 打开系统默认浏览器
        final result = await Get.dialog<bool>(
          AlertDialog(
            title: const Text('系统浏览器'),
            content: const Text('已复制链接，即将打开系统浏览器'),
            actions: [
              TextButton(
                onPressed: () => Get.back(result: false),
                child: const Text('取消'),
              ),
              TextButton(
                onPressed: () => Get.back(result: true),
                child: const Text('确定'),
              ),
            ],
          ),
        );

        if (result == true) {
          await launchUrlString(url);
        }
      }

      ToastUtil.show('链接已复制到剪贴板');
    } catch (e) {
      logger.e('SuperWebView: 打开外部浏览器失败 - $e');
      ToastUtil.show('打开失败: $e');
    }
  }

  /// 显示页面信息
  void showPageInfo() {
    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '页面信息',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            _buildInfoRow('标题', webTitle.value),
            _buildInfoRow('URL', currentUrl.value),
            _buildInfoRow('安全连接', isSecure.value ? '是' : '否'),
            _buildInfoRow('总请求数', totalRequests.value.toString()),
            _buildInfoRow('拦截广告数', blockedAdsCount.value.toString()),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Get.back(),
                child: const Text('关闭'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '未知' : value,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  /// 清除缓存
  Future<void> clearCache() async {
    try {
      logger.i('SuperWebView: 清除缓存');
      await webViewController?.clearCache();
      ToastUtil.show('缓存已清除');
    } catch (e) {
      logger.e('SuperWebView: 清除缓存失败 - $e');
      ToastUtil.show('清除缓存失败');
    }
  }

  /// 执行JavaScript
  Future<void> executeJavaScript(String script) async {
    try {
      logger.i('SuperWebView: 执行JavaScript');
      final result = await webViewController?.evaluateJavascript(
        source: script,
      );
      logger.i('SuperWebView: JavaScript执行结果 - $result');
    } catch (e) {
      logger.e('SuperWebView: JavaScript执行失败 - $e');
    }
  }
}
