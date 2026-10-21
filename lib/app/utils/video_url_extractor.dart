import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:logger/logger.dart';
import 'video_extractor_widget.dart';

/// 视频地址提取器工具类
class VideoUrlExtractor {
  static final Logger _logger = Logger();
  
  /// 提取视频地址
  static Future<String?> extractVideoUrl(String url) async {
    try {
      _logger.i('开始提取视频地址: $url');
      
      final completer = Completer<String?>();
      
      // 创建一个Overlay来显示隐藏的WebView
      final overlay = Overlay.of(Get.overlayContext!);
      late OverlayEntry overlayEntry;
      
      overlayEntry = OverlayEntry(
        builder: (context) => Positioned(
          left: -10000, // 将WebView移出屏幕
          top: -10000,
          child: VideoExtractorWidget(
            url: url,
            onExtracted: (videoUrl) {
              _logger.i('提取完成，结果: $videoUrl');
              if (!completer.isCompleted) {
                completer.complete(videoUrl);
              }
              overlayEntry.remove();
            },
            onError: (error) {
              _logger.e('提取错误: $error');
              if (!completer.isCompleted) {
                completer.complete(null);
              }
              overlayEntry.remove();
            },
          ),
        ),
      );
      
      overlay.insert(overlayEntry);
      
      try {
        // 等待提取完成，设置超时时间
        final result = await completer.future.timeout(
          const Duration(seconds: 30),
          onTimeout: () {
            _logger.e('提取超时');
            overlayEntry.remove();
            return null;
          },
        );
        
        return result;
      } catch (e) {
        _logger.e('等待提取结果时出错: $e');
        overlayEntry.remove();
        return null;
      }
    } catch (e) {
      _logger.e('视频地址提取失败: $e');
      return null;
    }
  }
} 