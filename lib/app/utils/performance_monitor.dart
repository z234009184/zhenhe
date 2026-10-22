import 'package:flutter/material.dart';
import 'package:zhenhe/app_session.dart';

/// 性能监控工具
///
/// 提供Widget重建监控、内存使用监控等功能
class PerformanceMonitor {
  static final Map<String, int> _rebuildCounts = {};
  static final Map<String, DateTime> _lastRebuild = {};
  static bool _isEnabled = false;

  /// 启用性能监控
  static void enable() {
    _isEnabled = true;
    logger.i('性能监控已启用');
  }

  /// 禁用性能监控
  static void disable() {
    _isEnabled = false;
    logger.i('性能监控已禁用');
  }

  /// 记录Widget重建
  static void recordRebuild(String widgetName) {
    if (!_isEnabled) return;

    _rebuildCounts[widgetName] = (_rebuildCounts[widgetName] ?? 0) + 1;
    _lastRebuild[widgetName] = DateTime.now();
  }

  /// 获取重建统计
  static Map<String, dynamic> getRebuildStats() {
    return {
      'totalWidgets': _rebuildCounts.length,
      'rebuildCounts': Map.from(_rebuildCounts),
      'lastRebuild': Map.from(_lastRebuild),
    };
  }

  /// 重置统计
  static void resetStats() {
    _rebuildCounts.clear();
    _lastRebuild.clear();
    logger.i('性能统计已重置');
  }

  /// 打印性能报告
  static void printPerformanceReport() {
    if (!_isEnabled) return;

    logger.i('=== 性能监控报告 ===');
    logger.i('总Widget数量: ${_rebuildCounts.length}');

    final sortedWidgets =
        _rebuildCounts.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));

    for (final entry in sortedWidgets.take(10)) {
      final lastRebuild = _lastRebuild[entry.key];
      final timeAgo =
          lastRebuild != null
              ? DateTime.now().difference(lastRebuild).inSeconds
              : 0;

      logger.i('${entry.key}: ${entry.value}次重建 (${timeAgo}s前)');
    }
    logger.i('=== 报告结束 ===');
  }
}

/// 性能监控Mixin
mixin PerformanceMonitorMixin<T extends StatefulWidget> on State<T> {
  String get _widgetName => widget.runtimeType.toString();

  @override
  void initState() {
    super.initState();
    PerformanceMonitor.recordRebuild('${_widgetName}_init');
  }

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    PerformanceMonitor.recordRebuild('${_widgetName}_update');
  }

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    PerformanceMonitor.recordRebuild('${_widgetName}_setState');
  }
}
