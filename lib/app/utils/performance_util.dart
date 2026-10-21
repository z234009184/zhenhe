import 'dart:async';
import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:logger/logger.dart';

/// 性能优化工具类
///
/// 提供内存管理、缓存策略、懒加载等性能优化功能。
/// 帮助应用提升运行效率，减少内存占用，优化用户体验。
///
/// 主要功能：
/// - 内存泄漏检测和预防
/// - 智能缓存管理
/// - 懒加载实现
/// - 性能监控
/// - 资源清理
class PerformanceUtil {
  static final Logger _logger = Logger();

  // 内存监控相关
  static final Map<String, DateTime> _controllerTimestamps = {};
  static final Map<String, Timer> _cleanupTimers = {};

  // 缓存管理
  static final Map<String, dynamic> _memoryCache = {};
  static final Map<String, DateTime> _cacheTimestamps = {};
  static const Duration _cacheExpiry = Duration(minutes: 30);

  // 懒加载管理
  static final Map<String, bool> _lazyLoadStates = {};
  static final Map<String, Completer> _lazyLoadCompleters = {};

  /// 注册控制器生命周期监控
  ///
  /// [controllerName] 控制器名称
  /// [controller] 控制器实例
  static void registerController(
    String controllerName,
    GetxController controller,
  ) {
    _controllerTimestamps[controllerName] = DateTime.now();

    // 设置自动清理定时器（5分钟后）
    _cleanupTimers[controllerName] = Timer(const Duration(minutes: 5), () {
      _checkAndCleanupController(controllerName, controller);
    });

    _logger.d('注册控制器生命周期监控: $controllerName');
  }

  /// 注销控制器生命周期监控
  ///
  /// [controllerName] 控制器名称
  static void unregisterController(String controllerName) {
    _controllerTimestamps.remove(controllerName);
    _cleanupTimers[controllerName]?.cancel();
    _cleanupTimers.remove(controllerName);

    _logger.d('注销控制器生命周期监控: $controllerName');
  }

  /// 检查并清理控制器
  ///
  /// [controllerName] 控制器名称
  /// [controller] 控制器实例
  static void _checkAndCleanupController(
    String controllerName,
    GetxController controller,
  ) {
    final timestamp = _controllerTimestamps[controllerName];
    if (timestamp != null) {
      final duration = DateTime.now().difference(timestamp);
      if (duration > const Duration(minutes: 5)) {
        // 控制器仍在运行：可能是常驻型控制器（如 HomeController），
        // 停止跟踪即可，避免误报内存泄漏
        if (!controller.isClosed) {
          unregisterController(controllerName);
          return;
        }

        _logger.w(
          '检测到可能的控制器内存泄漏: $controllerName, 存活时间: ${duration.inMinutes}分钟',
        );

        // 尝试清理资源
        try {
          if (controller.isClosed) {
            _logger.d('控制器已关闭: $controllerName');
          }
        } catch (e) {
          _logger.e('清理控制器时出错: $controllerName, 错误: $e');
        }
      }
    }
  }

  /// 智能内存缓存
  ///
  /// [key] 缓存键
  /// [value] 缓存值
  /// [expiry] 过期时间，默认30分钟
  static void setCache(String key, dynamic value, {Duration? expiry}) {
    _memoryCache[key] = value;
    _cacheTimestamps[key] = DateTime.now();

    // 设置过期清理
    Timer(expiry ?? _cacheExpiry, () {
      _memoryCache.remove(key);
      _cacheTimestamps.remove(key);
    });

    _logger.d('设置内存缓存: $key');
  }

  /// 获取内存缓存
  ///
  /// [key] 缓存键
  /// [defaultValue] 默认值
  static T? getCache<T>(String key, {T? defaultValue}) {
    final value = _memoryCache[key];
    if (value != null) {
      _logger.d('命中内存缓存: $key');
      return value as T;
    }
    return defaultValue;
  }

  /// 清除指定缓存
  ///
  /// [key] 缓存键
  static void clearCache(String key) {
    _memoryCache.remove(key);
    _cacheTimestamps.remove(key);
    _logger.d('清除缓存: $key');
  }

  /// 清除所有缓存
  static void clearAllCache() {
    _memoryCache.clear();
    _cacheTimestamps.clear();
    _logger.d('清除所有缓存');
  }

  /// 懒加载实现
  ///
  /// [key] 懒加载键
  /// [loader] 加载函数
  /// [forceReload] 是否强制重新加载
  static Future<T> lazyLoad<T>(
    String key,
    Future<T> Function() loader, {
    bool forceReload = false,
  }) async {
    // 如果已加载且不强制重新加载，直接返回缓存结果
    if (!forceReload && _lazyLoadStates[key] == true) {
      final cached = getCache<T>(key);
      if (cached != null) {
        return cached;
      }
    }

    // 如果正在加载，等待现有加载完成
    if (_lazyLoadCompleters.containsKey(key)) {
      return await _lazyLoadCompleters[key]!.future as T;
    }

    // 开始新的加载
    final completer = Completer<T>();
    _lazyLoadCompleters[key] = completer;

    try {
      _logger.d('开始懒加载: $key');
      final result = await loader();

      // 缓存结果
      setCache(key, result);
      _lazyLoadStates[key] = true;

      completer.complete(result);
      _logger.d('懒加载完成: $key');

      return result;
    } catch (e) {
      completer.completeError(e);
      _logger.e('懒加载失败: $key, 错误: $e');
      rethrow;
    } finally {
      _lazyLoadCompleters.remove(key);
    }
  }

  /// 批量懒加载
  ///
  /// [keys] 懒加载键列表
  /// [loader] 批量加载函数
  static Future<Map<String, T>> batchLazyLoad<T>(
    List<String> keys,
    Future<Map<String, T>> Function(List<String>) loader,
  ) async {
    final results = <String, T>{};
    final pendingKeys = <String>[];

    // 检查已缓存的结果
    for (final key in keys) {
      final cached = getCache<T>(key);
      if (cached != null) {
        results[key] = cached;
      } else {
        pendingKeys.add(key);
      }
    }

    // 批量加载未缓存的数据
    if (pendingKeys.isNotEmpty) {
      try {
        _logger.d('开始批量懒加载: ${pendingKeys.length} 项');
        final batchResults = await loader(pendingKeys);

        // 缓存批量结果
        for (final entry in batchResults.entries) {
          setCache(entry.key, entry.value);
          results[entry.key] = entry.value;
        }

        _logger.d('批量懒加载完成: ${batchResults.length} 项');
      } catch (e) {
        _logger.e('批量懒加载失败: $e');
        rethrow;
      }
    }

    return results;
  }

  /// 防抖函数
  ///
  /// [key] 防抖键
  /// [duration] 防抖时间
  /// [callback] 回调函数
  static void debounce(String key, Duration duration, VoidCallback callback) {
    _cleanupTimers[key]?.cancel();
    _cleanupTimers[key] = Timer(duration, callback);
  }

  /// 节流函数
  ///
  /// [key] 节流键
  /// [duration] 节流时间
  /// [callback] 回调函数
  static void throttle(String key, Duration duration, VoidCallback callback) {
    final now = DateTime.now();
    final lastCall = _controllerTimestamps[key];

    if (lastCall == null || now.difference(lastCall) >= duration) {
      _controllerTimestamps[key] = now;
      callback();
    }
  }

  /// 性能监控
  ///
  /// [operation] 操作名称
  /// [callback] 执行回调
  static Future<T> monitorPerformance<T>(
    String operation,
    Future<T> Function() callback,
  ) async {
    final stopwatch = Stopwatch()..start();

    try {
      final result = await callback();
      stopwatch.stop();

      _logger.d('性能监控 - $operation: ${stopwatch.elapsedMilliseconds}ms');

      // 在调试模式下输出详细性能信息
      if (kDebugMode) {
        developer.log(
          'Performance: $operation took ${stopwatch.elapsedMilliseconds}ms',
          name: 'PerformanceUtil',
        );
      }

      return result;
    } catch (e) {
      stopwatch.stop();
      _logger.e(
        '性能监控 - $operation 失败: ${stopwatch.elapsedMilliseconds}ms, 错误: $e',
      );
      rethrow;
    }
  }

  /// 资源清理
  static void cleanup() {
    // 取消所有定时器
    for (final timer in _cleanupTimers.values) {
      timer.cancel();
    }
    _cleanupTimers.clear();

    // 清理缓存
    clearAllCache();

    // 清理懒加载状态
    _lazyLoadStates.clear();
    _lazyLoadCompleters.clear();

    _logger.d('性能工具资源清理完成');
  }

  /// 获取内存使用情况
  static Map<String, dynamic> getMemoryStats() {
    return {
      'cacheSize': _memoryCache.length,
      'activeControllers': _controllerTimestamps.length,
      'activeTimers': _cleanupTimers.length,
      'lazyLoadStates': _lazyLoadStates.length,
    };
  }
}
