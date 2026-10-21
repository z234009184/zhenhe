import 'package:dartx/dartx.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher_string.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:flutter/services.dart';

import '../../../common/ios26_dialog.dart';
import '../../../design/colors/color_font.dart';
import '../../../utils/toast_util.dart';
import '../../../../app_session.dart';
import '../../../routes/app_pages.dart';
import '../../../services/douban_webview_helper.dart';

class WebpageController extends GetxController with StateMixin<bool> {
  //TODO: Implement WebpageController
  final WebViewController webViewController = WebViewController();

  String webTitle = '';
  bool isLandscape = false;
  String curUrl = Get.arguments;

  @override
  void onInit() {
    super.onInit();
    change(false, status: RxStatus.loading());
    webViewController.setJavaScriptMode(JavaScriptMode.unrestricted);
    webViewController.setUserAgent(DoubanWebViewHelper.desktopUserAgent);

    // macOS 上不支持 setBackgroundColor，会导致 "opaque is not implemented" 报错
    if (!GetPlatform.isMacOS) {
      webViewController.setBackgroundColor(AppColors.background);
    }

    // 禁用页面缩放
    webViewController.enableZoom(false);

    // 添加JavaScript通道处理豆瓣电影点击
    webViewController.addJavaScriptChannel(
      'DoubanMovieHandler',
      onMessageReceived: (JavaScriptMessage message) {
        _handleDoubanMovieClick(message.message);
      },
    );
    webViewController.setNavigationDelegate(
      NavigationDelegate(
        onProgress: (int progress) {},
        onPageStarted: (String url) {
          logger.i('WebView 页面开始加载: $url');
        },
        onPageFinished: (String url) async {
          logger.i('WebView 页面加载完成: $url');
          // 注入禁用缩放的 JavaScript
          await webViewController.runJavaScript('''
        document.querySelector('meta[name="viewport"]').setAttribute('content',
          'width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no');
      ''');

          // 如果是豆瓣页面，注入电影点击拦截脚本
          if (url.contains('douban.com')) {
            await _injectDoubanMovieScript();
            // 延迟再次注入，处理动态加载的内容
            Future.delayed(const Duration(seconds: 3), () async {
              await _injectDoubanMovieScript();
            });
          }

          webTitle = (await webViewController.getTitle()) ?? '';
          curUrl = url;
          change(true, status: RxStatus.success());
          update();
        },
        onWebResourceError: (WebResourceError error) {
          change(true, status: RxStatus.success());
        },
        onNavigationRequest: (NavigationRequest request) {
          String url = request.url;

          // 打印要访问的新页面地址
          logger.i('WebView 导航请求: $url');
          logger.i('当前页面: $curUrl');
          logger.i('请求类型: ${request.isMainFrame ? "主框架" : "子框架"}');

          // 判断是否允许跳转
          if (url.contains('hikan.xyz') ||
              url.contains('876869.com') ||
              url.contains('pos.baidu.com')) {
            logger.w('WebView 导航被阻止: $url (包含禁止域名)');
            return NavigationDecision.prevent;
          }

          logger.i('WebView 导航允许: $url');
          curUrl = url;
          return NavigationDecision.navigate;
        },
      ),
    );
    reload();
  }

  @override
  void onClose() {
    // 停止 WebView 中的所有媒体播放
    _cleanupWebView();

    // 页面关闭时恢复竖屏
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    super.onClose();
  }

  /// 清理 WebView 资源，停止视频/音频播放
  Future<void> _cleanupWebView() async {
    try {
      // 方法1: 注入 JavaScript 暂停所有媒体元素
      await webViewController.runJavaScript('''
        // 暂停所有 video 元素
        document.querySelectorAll('video').forEach(function(video) {
          video.pause();
          video.src = '';
          video.load();
        });
        // 暂停所有 audio 元素
        document.querySelectorAll('audio').forEach(function(audio) {
          audio.pause();
          audio.src = '';
          audio.load();
        });
        // 停止所有 iframe 中的内容
        document.querySelectorAll('iframe').forEach(function(iframe) {
          iframe.src = '';
        });
      ''');

      // 方法2: 加载空白页面，确保释放所有资源
      await webViewController.loadRequest(Uri.parse('about:blank'));

      // 移除 JavaScript 通道
      webViewController.removeJavaScriptChannel('DoubanMovieHandler');

      logger.i('WebView 资源清理完成');
    } catch (e) {
      logger.w('WebView 清理时出错: $e');
    }
  }

  void reload() {
    String url = Get.arguments ?? '';
    loadRequest(url);
  }

  void openExternal() {
    String url = curUrl;
    Clipboard.setData(ClipboardData(text: url)).then((_) async {
      url = url.removePrefix('http://');
      url = url.removePrefix('https://');
      final openUrl = 'quark://$url';
      if (await canLaunchUrlString(openUrl)) {
        showIOS26Dialog(
          context: Get.context!,
          title: '夸克',
          content: '已拷贝地址,即将打开夸克(体验更佳), 如果不自动跳转请手动粘贴',
          actions: [
            iOS26DialogAction(label: '取消', onPressed: () => Get.back()),
            iOS26DialogAction(
              label: '确定',
              isPrimary: true,
              onPressed: () async {
                Get.back();
                launchUrlString(openUrl);
              },
            ),
          ],
        );
      } else {
        ToastUtil.show('已拷贝地址,即将打开外部浏览器, 建议安装夸克, 超好用');
        await Future.delayed(Duration(seconds: 5));

        showIOS26Dialog(
          context: Get.context!,
          title: '系统浏览器',
          content: '已拷贝地址,即将打开系统浏览器, 建议安装夸克, 播放器好用',
          actions: [
            iOS26DialogAction(label: '取消', onPressed: () => Get.back()),
            iOS26DialogAction(
              label: '确定',
              isPrimary: true,
              onPressed: () async {
                Get.back();
                launchUrlString(url);
              },
            ),
          ],
        );
      }
    });
  }

  void loadRequest(String url) {
    if (url.isNotEmpty) {
      logger.i('WebView 手动加载请求: $url');
      final uri = Uri.parse(url);
      final isDouban = uri.host.contains('douban.com');
      webViewController.loadRequest(
        uri,
        headers: isDouban
            ? DoubanWebViewHelper.browserLikeHeaders(url)
            : const <String, String>{},
      );
    }
  }

  void rotate() {
    if (GetPlatform.isMobile == false) return;
    isLandscape = !isLandscape;
    if (isLandscape) {
      // 切换到横屏
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      // 切换到竖屏
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    }
    update();
  }

  /// 处理豆瓣电影点击事件
  void _handleDoubanMovieClick(String movieData) {
    try {
      logger.i('豆瓣电影点击数据: $movieData');

      // 解析电影数据（JSON格式）
      Map<String, dynamic> data = {};
      if (movieData.contains('|')) {
        // 简单格式：title|year|rating
        List<String> parts = movieData.split('|');
        data['title'] = parts[0].trim();
        if (parts.length > 1) data['year'] = parts[1].trim();
        if (parts.length > 2) data['rating'] = parts[2].trim();
      } else {
        // 直接使用电影标题
        data['title'] = movieData.trim();
      }

      String movieTitle = data['title'] ?? '';
      if (movieTitle.isNotEmpty) {
        logger.i('准备搜索电影: $movieTitle');
        Get.toNamed(Routes.SEARCH, arguments: movieTitle);
      }
    } catch (e) {
      logger.e('处理豆瓣电影点击失败: $e');
    }
  }

  /// 注入豆瓣电影点击拦截脚本
  Future<void> _injectDoubanMovieScript() async {
    try {
      await webViewController.runJavaScript('''
        (function() {
          console.log('豆瓣电影拦截脚本已注入');
          
          // 移除之前的监听器（如果存在）
          if (window.doubanMovieHandlerAdded) {
            return;
          }
          window.doubanMovieHandlerAdded = true;
          
          // 等待页面完全加载
          setTimeout(function() {
            console.log('开始添加豆瓣电影点击监听器');
            
            // 调试：打印页面结构
            console.log('页面标题:', document.title);
            console.log('页面URL:', window.location.href);
            
            // 查找所有可能的电影元素
            var possibleMovieElements = document.querySelectorAll('a[href*="/subject/"], img[alt], [data-subject-id], .item, .movie, .subject');
            console.log('找到可能的电影元素数量:', possibleMovieElements.length);
            
            for (var i = 0; i < Math.min(5, possibleMovieElements.length); i++) {
              var elem = possibleMovieElements[i];
              console.log('电影元素 ' + i + ':', elem.tagName, elem.className, elem.textContent ? elem.textContent.substring(0, 50) : '');
            }
            
            // 添加点击事件监听器
            document.addEventListener('click', function(event) {
              var target = event.target;
              var movieTitle = '';
              var movieYear = '';
              var movieRating = '';
              
              console.log('点击事件触发，目标元素:', target.tagName, target.className);
              
              // 查找最近的包含电影信息的父元素
              var element = target;
              var maxDepth = 15;
              var depth = 0;
              
              while (element && depth < maxDepth) {
                console.log('检查元素 depth=' + depth + ':', element.tagName, element.className);
                
                // 豆瓣2024年度榜单的实际选择器（更全面）
                if (element.classList && (
                  // 年度榜单特有的类名
                  element.classList.contains('cover-wp') ||
                  element.classList.contains('title-wrapper') ||
                  element.classList.contains('item-root') ||
                  element.classList.contains('title-link') ||
                  element.classList.contains('movie-item-info') ||
                  element.classList.contains('annual-movie-item') ||
                  element.classList.contains('annual-item') ||
                  // 通用豆瓣电影项目类名
                  element.classList.contains('subject-item') ||
                  element.classList.contains('item') ||
                  element.classList.contains('pic') ||
                  element.classList.contains('info') ||
                  element.classList.contains('hd') ||
                  element.classList.contains('bd') ||
                  // 新版豆瓣可能的类名
                  element.classList.contains('movie-card') ||
                  element.classList.contains('subject-card') ||
                  element.classList.contains('card-item') ||
                  element.classList.contains('list-item') ||
                  element.classList.contains('grid-item') ||
                  // React/Vue组件可能的类名
                  element.getAttribute('data-testid') === 'movie-item' ||
                  element.getAttribute('data-type') === 'movie' ||
                  element.getAttribute('data-subject-id')
                )) {
                  console.log('找到匹配的容器元素:', element.className);
                  
                  // 尝试多种方式提取电影标题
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
                        console.log('从选择器 "' + titleSelectors[i] + '" 提取到标题:', movieTitle);
                        break;
                      }
                    }
                  }
                  
                  // 如果还没找到标题，尝试从当前元素获取
                  if (!movieTitle && element.textContent) {
                    movieTitle = element.textContent.trim();
                  }
                  
                  // 尝试提取年份
                  var yearSelectors = ['.year', '.pub', '.pubdate', '.meta'];
                  for (var i = 0; i < yearSelectors.length; i++) {
                    var yearElement = element.querySelector(yearSelectors[i]);
                    if (yearElement) {
                      movieYear = yearElement.textContent.trim();
                      break;
                    }
                  }
                  
                  // 尝试提取评分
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
                if (element.tagName === 'A') {
                  if (element.href && (element.href.includes('/subject/') || element.href.includes('/movie/'))) {
                    movieTitle = element.textContent || element.title || element.getAttribute('title') || '';
                    movieTitle = movieTitle.trim();
                    console.log('从链接元素提取标题:', movieTitle);
                    break;
                  }
                }
                
                // 检查是否是图片元素
                if (element.tagName === 'IMG' && element.alt) {
                  movieTitle = element.alt.trim();
                  console.log('从图片alt提取标题:', movieTitle);
                  break;
                }
                
                element = element.parentElement;
                depth++;
              }
              
              // 清理电影标题
              if (movieTitle) {
                console.log('原始标题:', movieTitle);
                
                // 移除多余的空白字符
                movieTitle = movieTitle.replace(/\\s+/g, ' ').trim();
                
                // 移除年份信息（如果在标题中）
                movieTitle = movieTitle.replace(/\\s*\\(\\d{4}\\)\\s*/, '');
                movieTitle = movieTitle.replace(/\\s*\\d{4}\\s*/, '');
                
                // 移除评分信息
                movieTitle = movieTitle.replace(/\\s*\\d+\\.\\d+\\s*/, '');
                
                // 移除其他可能的干扰信息
                movieTitle = movieTitle.replace(/^\\d+\\.\\s*/, ''); // 移除序号
                movieTitle = movieTitle.replace(/\\s*(豆瓣|电影|电视剧|观看|播放|详情).*/, ''); // 移除后缀
                movieTitle = movieTitle.replace(/\\s*(\\d+分钟|\\d+集).*/, ''); // 移除时长信息
                movieTitle = movieTitle.replace(/\\s*导演:.*/, ''); // 移除导演信息
                movieTitle = movieTitle.replace(/\\s*主演:.*/, ''); // 移除主演信息
                
                movieTitle = movieTitle.trim();
                
                console.log('清理后标题:', movieTitle);
                
                if (movieTitle.length > 0 && movieTitle.length < 100) {
                  console.log('检测到有效电影点击:', movieTitle);
                  
                  // 阻止默认行为
                  event.preventDefault();
                  event.stopPropagation();
                  
                  // 构建数据
                  var movieData = movieTitle;
                  if (movieYear) movieData += '|' + movieYear;
                  if (movieRating) movieData += '|' + movieRating;
                  
                  console.log('发送电影数据:', movieData);
                  
                  // 发送到Flutter
                  if (window.DoubanMovieHandler) {
                    window.DoubanMovieHandler.postMessage(movieData);
                  } else {
                    console.log('DoubanMovieHandler 不可用');
                  }
                  
                  return false;
                } else {
                  console.log('标题无效或过长:', movieTitle.length);
                }
              } else {
                console.log('未找到电影标题');
              }
            }, true);
            
            console.log('豆瓣电影点击监听器已添加');
          }, 1000);
        })();
      ''');

      logger.i('豆瓣电影拦截脚本注入成功');
    } catch (e) {
      logger.e('注入豆瓣电影拦截脚本失败: $e');
    }
  }
}
