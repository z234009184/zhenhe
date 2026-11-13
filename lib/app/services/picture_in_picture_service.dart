import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:logger/logger.dart';

/// 画中画服务
class PictureInPictureService {
  static const MethodChannel _channel = MethodChannel('zhenhe/pip');

  // 单例模式
  static final PictureInPictureService _instance =
      PictureInPictureService._internal();
  factory PictureInPictureService() => _instance;
  PictureInPictureService._internal();

  final Logger logger = Logger();

  // 画中画状态流
  final StreamController<PictureInPictureState> _stateController =
      StreamController<PictureInPictureState>.broadcast();

  Stream<PictureInPictureState> get stateStream => _stateController.stream;

  // 播放状态流
  final StreamController<PictureInPicturePlaybackState> _playbackController =
      StreamController<PictureInPicturePlaybackState>.broadcast();

  Stream<PictureInPicturePlaybackState> get playbackStream =>
      _playbackController.stream;

  // PiP UI模式流（用于通知Flutter端是否在PiP模式）
  final StreamController<bool> _pipModeController =
      StreamController<bool>.broadcast();

  Stream<bool> get pipModeStream => _pipModeController.stream;

  // 当前是否在PiP模式
  bool _isInPipMode = false;
  bool get isInPipMode => _isInPipMode;

  /// 初始化服务
  Future<void> initialize() async {
    _channel.setMethodCallHandler(_handleMethodCall);
  }

  /// 处理来自原生的方法调用
  Future<dynamic> _handleMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'onPictureInPictureStateChanged':
        final state = PictureInPictureStateExtension.fromString(
          call.arguments['state'],
        );
        if (!_stateController.isClosed) {
          _stateController.add(state);
        }

        // 处理 isInPipMode 参数（Android特有）
        if (call.arguments['isInPipMode'] != null) {
          final isInPipMode = call.arguments['isInPipMode'] as bool;
          _updatePipMode(isInPipMode);
        }
        break;
      case 'onPictureInPictureModeChanged':
        // Android PiP模式变化回调
        if (call.arguments['isInPipMode'] != null) {
          final isInPipMode = call.arguments['isInPipMode'] as bool;
          _updatePipMode(isInPipMode);
        }
        break;
      case 'onPlaybackStateChanged':
        try {
          // 确保参数是Map<String, dynamic>类型
          final Map<String, dynamic> arguments = Map<String, dynamic>.from(
            call.arguments,
          );
          final playbackState = PictureInPicturePlaybackState.fromMap(
            arguments,
          );
          if (!_playbackController.isClosed) {
            _playbackController.add(playbackState);
          }
        } catch (e) {
          logger.e('解析播放状态失败: $e');
        }
        break;
    }
  }

  /// 更新PiP模式状态
  void _updatePipMode(bool isInPipMode) {
    if (_isInPipMode != isInPipMode) {
      _isInPipMode = isInPipMode;

      _pipModeController.add(isInPipMode);

      logger.i('PiP UI模式变化: $isInPipMode');
    }
  }

  /// 检查是否支持画中画（仅移动端支持）
  Future<bool> isSupported() async {
    // 仅iOS和Android支持画中画
    if (!_isMobilePlatform()) {
      return false;
    }

    try {
      final result = await _channel.invokeMethod('isPictureInPictureSupported');
      return result as bool;
    } catch (e) {
      logger.e('检查画中画支持失败: $e');
      return false;
    }
  }

  /// 检查是否为移动平台
  bool _isMobilePlatform() {
    if (kIsWeb) {
      return false;
    }
    return Platform.isIOS || Platform.isAndroid;
  }

  /// 检查画中画是否正在运行
  Future<bool> isRunning() async {
    if (!_isMobilePlatform()) {
      return false;
    }

    try {
      final result = await _channel.invokeMethod('isPictureInPictureRunning');
      return result as bool;
    } catch (e) {
      logger.e('检查画中画运行状态失败: $e');
      return false;
    }
  }

  /// 启动画中画
  Future<bool> startPictureInPicture(PictureInPictureData data) async {
    try {
      logger.i('启动画中画，位置: ${data.currentTime}s，播放: ${data.isPlaying}');

      // iOS 原生层为整个准备/启动过程设置 15 秒期限。
      // 通道兜底必须更晚，且返回失败前取消原生任务，避免迟到启动。
      final result = await _channel
          .invokeMethod('startPictureInPicture', data.toMap())
          .timeout(
            const Duration(seconds: 20),
            onTimeout: () async {
              logger.e('画中画启动超时');
              await cleanupPictureInPicture().timeout(
                const Duration(seconds: 3),
                onTimeout: () => false,
              );
              return false;
            },
          );

      logger.i('原生返回结果: $result');
      return result as bool;
    } catch (e) {
      logger.e('启动画中画失败: $e');
      logger.e('错误类型: ${e.runtimeType}');
      return false;
    }
  }

  /// 停止画中画
  Future<bool> stopPictureInPicture() async {
    try {
      logger.i('停止画中画');
      final result = await _channel.invokeMethod('stopPictureInPicture');
      return result as bool;
    } catch (e) {
      logger.e('停止画中画失败: $e');
      return false;
    }
  }

  /// 清理画中画资源
  Future<bool> cleanupPictureInPicture() async {
    try {
      logger.i('清理画中画资源');
      final result = await _channel.invokeMethod('cleanupPictureInPicture');
      return result as bool;
    } catch (e) {
      logger.e('清理画中画资源异常: $e');
      return false;
    }
  }

  /// 清理画中画资源（重试模式，保留容器视图）
  Future<bool> cleanupForRetry() async {
    try {
      logger.i('清理画中画资源（重试模式）');
      final result = await _channel.invokeMethod('cleanupForRetry');
      return result as bool;
    } catch (e) {
      logger.e('清理画中画资源（重试模式）异常: $e');
      return false;
    }
  }

  /// 释放资源
  void dispose() {
    _stateController.close();
    _playbackController.close();
    _pipModeController.close();
  }
}

/// 画中画状态枚举
enum PictureInPictureState {
  none, // 未开启
  starting, // 正在开启
  active, // 画中画活跃
  stopping, // 正在关闭
  failed, // 开启失败
}

extension PictureInPictureStateExtension on PictureInPictureState {
  static PictureInPictureState fromString(String state) {
    switch (state) {
      case 'none':
        return PictureInPictureState.none;
      case 'starting':
        return PictureInPictureState.starting;
      case 'active':
        return PictureInPictureState.active;
      case 'stopping':
        return PictureInPictureState.stopping;
      case 'failed':
        return PictureInPictureState.failed;
      default:
        return PictureInPictureState.none;
    }
  }
}

/// 画中画播放状态
class PictureInPicturePlaybackState {
  final double currentTime;
  final bool isPlaying;
  final double playbackRate;

  PictureInPicturePlaybackState({
    required this.currentTime,
    required this.isPlaying,
    required this.playbackRate,
  });

  factory PictureInPicturePlaybackState.fromMap(Map<String, dynamic> map) {
    return PictureInPicturePlaybackState(
      currentTime: (map['currentTime'] as num).toDouble(),
      isPlaying: map['isPlaying'] as bool,
      playbackRate: (map['playbackRate'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'currentTime': currentTime,
      'isPlaying': isPlaying,
      'playbackRate': playbackRate,
    };
  }
}

/// 画中画数据
class PictureInPictureData {
  final String videoUrl;
  final double currentTime;
  final bool isPlaying;
  final double playbackRate;
  final Map<String, dynamic>? additionalData;

  PictureInPictureData({
    required this.videoUrl,
    required this.currentTime,
    required this.isPlaying,
    required this.playbackRate,
    this.additionalData,
  });

  Map<String, dynamic> toMap() {
    return {
      'videoUrl': videoUrl,
      'currentTime': currentTime,
      'isPlaying': isPlaying,
      'playbackRate': playbackRate,
      'additionalData': additionalData,
    };
  }
}
