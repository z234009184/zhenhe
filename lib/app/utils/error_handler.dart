import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';
import 'package:dio/dio.dart';
import 'toast_util.dart';
import 'network/http_exceptions.dart';
import 'app_constants.dart';

/// 统一异常处理工具类
///
/// 提供统一的异常处理机制，包括：
/// - 异常分类和转换
/// - 用户友好的错误提示
/// - 日志记录
/// - 重试机制
class ErrorHandler {
  static final Logger _logger = Logger();

  /// 处理网络异常
  ///
  /// [exception] 网络异常对象
  /// [showToast] 是否显示Toast提示，默认为true
  /// [context] 错误上下文，用于日志记录
  static void handleNetworkError(
    dynamic exception, {
    bool showToast = true,
    String? context,
  }) {
    FTException appException;

    if (exception is FTException) {
      appException = exception;
    } else if (exception is DioException) {
      appException = FTException.create(exception);
    } else {
      appException = FTException(-1, AppConstants.networkError);
    }

    // 记录错误日志
    _logger.e('${context ?? '网络请求'}失败: ${appException.getMessage()}');

    // 显示用户友好的错误提示
    if (showToast && !kDebugMode) {
      ToastUtil.show(appException.getMessage());
    } else if (showToast && kDebugMode) {
      ToastUtil.show('${appException.getMessage()} (调试模式)');
    }
  }

  /// 处理业务异常
  ///
  /// [message] 错误消息
  /// [showToast] 是否显示Toast提示，默认为true
  /// [context] 错误上下文，用于日志记录
  static void handleBusinessError(
    String message, {
    bool showToast = true,
    String? context,
  }) {
    // 记录错误日志
    _logger.e('${context ?? '业务逻辑'}错误: $message');

    // 显示用户友好的错误提示
    if (showToast) {
      ToastUtil.show(message);
    }
  }

  /// 处理播放器异常
  ///
  /// [exception] 播放器异常对象
  /// [showToast] 是否显示Toast提示，默认为false（播放器有自己的错误显示）
  /// [context] 错误上下文，用于日志记录
  static void handlePlayerError(
    dynamic exception, {
    bool showToast = false,
    String? context,
  }) {
    String errorMessage = AppConstants.playerLoadFailed;

    if (exception is String) {
      errorMessage = exception;
    } else if (exception is Exception) {
      errorMessage = exception.toString();
    }

    // 记录错误日志
    _logger.e('${context ?? '播放器'}错误: $errorMessage');

    // 播放器通常有自己的错误显示机制，所以默认不显示Toast
    if (showToast) {
      ToastUtil.show(errorMessage);
    }
  }

  /// 处理认证异常
  ///
  /// [exception] 认证异常对象
  /// [showToast] 是否显示Toast提示，默认为true
  /// [context] 错误上下文，用于日志记录
  static void handleAuthError(
    dynamic exception, {
    bool showToast = true,
    String? context,
  }) {
    String errorMessage = AppConstants.authExpired;

    if (exception is FTException) {
      errorMessage = exception.getMessage();
    } else if (exception is String) {
      errorMessage = exception;
    } else if (exception is Exception) {
      errorMessage = exception.toString();
    }

    // 记录错误日志
    _logger.e('${context ?? '认证'}错误: $errorMessage');

    // 显示用户友好的错误提示
    if (showToast) {
      ToastUtil.show(errorMessage);
    }
  }

  /// 处理文件操作异常
  ///
  /// [exception] 文件操作异常对象
  /// [showToast] 是否显示Toast提示，默认为true
  /// [context] 错误上下文，用于日志记录
  static void handleFileError(
    dynamic exception, {
    bool showToast = true,
    String? context,
  }) {
    String errorMessage = AppConstants.filePermissionDenied;

    if (exception is String) {
      errorMessage = exception;
    } else if (exception is Exception) {
      errorMessage = exception.toString();
    }

    // 记录错误日志
    _logger.e('${context ?? '文件操作'}错误: $errorMessage');

    // 显示用户友好的错误提示
    if (showToast) {
      ToastUtil.show(errorMessage);
    }
  }

  /// 处理数据库异常
  ///
  /// [exception] 数据库异常对象
  /// [showToast] 是否显示Toast提示，默认为true
  /// [context] 错误上下文，用于日志记录
  static void handleDatabaseError(
    dynamic exception, {
    bool showToast = true,
    String? context,
  }) {
    String errorMessage = AppConstants.databaseError;

    if (exception is String) {
      errorMessage = exception;
    } else if (exception is Exception) {
      errorMessage = exception.toString();
    }

    // 记录错误日志
    _logger.e('${context ?? '数据库'}错误: $errorMessage');

    // 显示用户友好的错误提示
    if (showToast) {
      ToastUtil.show(errorMessage);
    }
  }

  /// 通用异常处理
  ///
  /// [exception] 异常对象
  /// [showToast] 是否显示Toast提示，默认为true
  /// [context] 错误上下文，用于日志记录
  /// [fallbackMessage] 当无法确定具体错误时的默认消息
  static void handleGenericError(
    dynamic exception, {
    bool showToast = true,
    String? context,
    String fallbackMessage = AppConstants.operationFailed,
  }) {
    String errorMessage = fallbackMessage;

    if (exception is FTException) {
      errorMessage = exception.getMessage();
    } else if (exception is String) {
      errorMessage = exception;
    } else if (exception is Exception) {
      errorMessage = exception.toString();
    }

    // 记录错误日志
    _logger.e('${context ?? '操作'}错误: $errorMessage');

    // 显示用户友好的错误提示
    if (showToast) {
      ToastUtil.show(errorMessage);
    }
  }

  /// 安全执行异步操作
  ///
  /// [operation] 要执行的异步操作
  /// [onError] 错误处理回调
  /// [context] 错误上下文，用于日志记录
  /// [showToast] 是否显示Toast提示，默认为true
  static Future<T?> safeExecute<T>(
    Future<T> Function() operation, {
    Function(dynamic error)? onError,
    String? context,
    bool showToast = true,
  }) async {
    try {
      return await operation();
    } catch (e) {
      handleGenericError(e, context: context, showToast: showToast);
      onError?.call(e);
      return null;
    }
  }

  /// 安全执行同步操作
  ///
  /// [operation] 要执行的同步操作
  /// [onError] 错误处理回调
  /// [context] 错误上下文，用于日志记录
  /// [showToast] 是否显示Toast提示，默认为true
  static T? safeExecuteSync<T>(
    T Function() operation, {
    Function(dynamic error)? onError,
    String? context,
    bool showToast = true,
  }) {
    try {
      return operation();
    } catch (e) {
      handleGenericError(e, context: context, showToast: showToast);
      onError?.call(e);
      return null;
    }
  }
}
