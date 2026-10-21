import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:logger/logger.dart';

/// 视频提取WebView Widget
class VideoExtractorWidget extends StatefulWidget {
  final String url;
  final Function(String?) onExtracted;
  final Function(String) onError;

  const VideoExtractorWidget({
    super.key,
    required this.url,
    required this.onExtracted,
    required this.onError,
  });

  @override
  State<VideoExtractorWidget> createState() => _VideoExtractorWidgetState();
}

class _VideoExtractorWidgetState extends State<VideoExtractorWidget> {
  final Logger _logger = Logger();
  InAppWebViewController? _controller;
  late final Future<void> _webViewInitialization;
  bool _isExtracting = false;
  int retryCount = 1;

  @override
  void initState() {
    super.initState();
    _webViewInitialization = _clearWebViewCache();
  }

  Future<void> _clearWebViewCache() async {
    if (!InAppWebViewController.isMethodSupported(
      PlatformInAppWebViewControllerMethod.clearAllCache,
    )) {
      return;
    }

    try {
      await InAppWebViewController.clearAllCache();
    } catch (error) {
      _logger.w('清理 WebView 缓存失败，将继续加载: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 1,
      height: 1,
      child: FutureBuilder<void>(
        future: _webViewInitialization,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const SizedBox.shrink();
          }

          return InAppWebView(
            initialUrlRequest: URLRequest(url: WebUri(widget.url)),
            initialSettings: InAppWebViewSettings(
              javaScriptEnabled: true,
              cacheEnabled: false,
            ),
            onWebViewCreated: (controller) {
              _controller = controller;
              _logger.i('WebView已创建');
            },
            onLoadStart: (controller, url) {
              _logger.i('WebView开始加载: $url');
            },
            onLoadStop: (controller, url) async {
              _logger.i('WebView加载完成: $url');
              if (!_isExtracting) {
                _isExtracting = true;
                await _extractVideoUrl();
              }
            },
            onReceivedError: (controller, request, error) {
              if (request.isForMainFrame != true) {
                return;
              }
              final errorCode = error.type.toNativeValue() ?? -1;
              _logger.e('WebView加载错误: $errorCode - ${error.description}');
              widget.onError('WebView加载错误: $errorCode - ${error.description}');
            },
            onReceivedHttpError: (controller, request, errorResponse) {
              if (request.isForMainFrame != true) {
                return;
              }
              final statusCode = errorResponse.statusCode ?? -1;
              final description = errorResponse.reasonPhrase ?? '';
              _logger.e('WebView HTTP错误: $statusCode - $description');
              widget.onError('WebView HTTP错误: $statusCode - $description');
            },
          );
        },
      ),
    );
  }

  Future<void> _extractVideoUrl() async {
    try {
      await Future.delayed(const Duration(seconds: 1));

      if (_controller == null) {
        widget.onError('WebView控制器为空');
        return;
      }

      final result = await _controller!.evaluateJavascript(
        source: '''
        (function() {
          const videos = document.querySelectorAll('video');
          for (let video of videos) {
            if (video.src) return video.src;
          }
          
          const sources = document.querySelectorAll('source');
          for (let source of sources) {
            if (source.src) return source.src;
          }
          
          const iframes = document.querySelectorAll('iframe');
          for (let iframe of iframes) {
            if (iframe.src && iframe.src.includes('video')) {
              return iframe.src;
            }
          }
          
          return null;
        })();
      ''',
      );

      if (result != null &&
          result.toString().isNotEmpty &&
          result.toString() != 'null') {
        final videoUrl = result.toString();
        _logger.i('成功提取到视频地址: $videoUrl');
        widget.onExtracted(videoUrl);
      } else {
        if (retryCount <= 20) {
          _logger.w('第$retryCount次重试提取视频地址');
          retryCount++;
          await _extractVideoUrl();
        } else {
          _logger.w('未能提取到视频地址');
          widget.onExtracted(null);
        }
      }
    } catch (e) {
      _logger.e('提取视频地址时出错: $e');
      widget.onError('提取视频地址时出错: $e');
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }
}
