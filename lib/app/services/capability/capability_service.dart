import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import '../../../app_session.dart';
import 'app_capability.dart';
import 'capability_preset.dart';
import 'capability_resolver.dart';

typedef CapabilityLoader = Future<Map<String, dynamic>> Function();

/// 能力开关服务：后台配置的唯一读取者与可见性的唯一真相。
///
/// 设计要点：
/// - 不依赖登录态，游客首启也能读取；
/// - 有本地快照时同步生效，首帧即正确；
/// - 首次安装无快照时有界等待一次查询，失败按审核面兜底；
/// - 前台周期刷新 + 回前台立即刷新，`generation` 丢弃过期响应。
class CapabilityService extends GetxService {
  CapabilityService({
    CapabilityLoader? loader,
    Duration queryTimeout = const Duration(seconds: 3),
    Duration firstLaunchTimeout = const Duration(milliseconds: 1200),
    Duration refreshInterval = const Duration(minutes: 10),
    GetStorage? storage,
  }) : _loader = loader,
       _queryTimeout = queryTimeout,
       _firstLaunchTimeout = firstLaunchTimeout,
       _refreshInterval = refreshInterval,
       _storageOverride = storage;

  /// 最近一次成功解析结果的缓存键。
  static const cacheKey = 'capability_snapshot_v1';

  /// 编译期兜底预设，仅 Debug 生效，用于本地开发完整面。
  static const debugPresetOverride = String.fromEnvironment(
    'CAPABILITY_PRESET',
  );

  final CapabilityLoader? _loader;
  final Duration _queryTimeout;
  final Duration _firstLaunchTimeout;
  final Duration _refreshInterval;
  final GetStorage? _storageOverride;
  GetStorage? _storageInstance;

  /// 延迟创建：不读写的调用方（例如仅做路由判定）不需要初始化存储。
  GetStorage get _storage =>
      _storageInstance ??= _storageOverride ?? GetStorage();

  final Rx<CapabilitySnapshot> snapshot =
      const CapabilitySnapshot.safeFallback().obs;

  Timer? _refreshTimer;
  bool _isForeground = true;
  bool _hasCachedSnapshot = false;
  int _generation = 0;

  bool allows(AppCapability capability) => snapshot.value.allows(capability);

  bool get isReviewSurface => snapshot.value.isReviewSurface;

  CapabilityPreset get preset => snapshot.value.preset;

  /// 注册并在需要时完成首次读取；返回时快照已可用于首帧。
  static Future<CapabilityService> register() async {
    final service = Get.isRegistered<CapabilityService>()
        ? Get.find<CapabilityService>()
        : Get.put(CapabilityService());
    service._restoreCache();
    if (service._hasCachedSnapshot) {
      unawaited(service.refresh());
    } else {
      await service.refresh(timeout: service._firstLaunchTimeout);
    }
    service._startPeriodicRefresh();
    return service;
  }

  /// 控制前台轮询：进入后台立即停止，回到前台恢复并立即刷新一次。
  void setForegroundActive(bool active) {
    if (_isForeground == active) return;
    _isForeground = active;
    if (!active) {
      _refreshTimer?.cancel();
      _refreshTimer = null;
      return;
    }
    _startPeriodicRefresh();
    unawaited(refresh(force: true));
  }

  void _startPeriodicRefresh() {
    if (!_isForeground ||
        !_refreshInterval.isNegative && _refreshInterval == Duration.zero) {
      return;
    }
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(_refreshInterval, (_) {
      if (!_isForeground) return;
      unawaited(refresh(force: true));
    });
  }

  /// 读取后台能力配置。失败时保留当前快照，不修改用户数据。
  Future<void> refresh({bool force = false, Duration? timeout}) async {
    final generation = ++_generation;
    try {
      final payload = await (_loader?.call() ?? _loadRemote()).timeout(
        timeout ?? _queryTimeout,
      );
      if (generation != _generation) return;
      final resolved = resolveCapabilities(
        presetId: payload['capability_preset'],
        overrides: payload['capability_overrides'],
      );
      snapshot.value = _applyDebugOverride(resolved);
      _persist(snapshot.value);
      _hasCachedSnapshot = true;
      if (resolved.warnings.isNotEmpty) {
        logger.w('能力配置存在可忽略问题: ${resolved.warnings.join(",")}');
      }
    } on TimeoutException {
      if (generation == _generation) {
        logger.w('能力配置读取超时，沿用当前结果: ${snapshot.value.preset.id}');
      }
    } catch (error) {
      if (generation == _generation) {
        logger.w('能力配置读取失败，沿用当前结果: ${error.runtimeType}');
      }
    }
  }

  Future<Map<String, dynamic>> _loadRemote() async {
    final response = await app.supabase.client
        .from('config')
        .select('capability_preset, capability_overrides')
        .single();
    return Map<String, dynamic>.from(response);
  }

  CapabilitySnapshot _applyDebugOverride(CapabilitySnapshot resolved) {
    if (!kDebugMode || debugPresetOverride.isEmpty) return resolved;
    final preset = CapabilityPreset.fromId(debugPresetOverride);
    return resolveCapabilities(presetId: preset.id, overrides: null);
  }

  void _restoreCache() {
    final cached = _storage.read(cacheKey);
    if (cached is! Map) return;
    final presetId = cached['preset'];
    if (presetId is! String) return;
    final resolved = resolveCapabilities(
      presetId: presetId,
      overrides: cached['overrides'],
    );
    snapshot.value = _applyDebugOverride(resolved);
    _hasCachedSnapshot = true;
  }

  void _persist(CapabilitySnapshot value) {
    final overrides = <String, bool>{
      for (final entry in value.enabled.entries)
        if (entry.value != value.preset.capabilities.contains(entry.key))
          entry.key.key: entry.value,
    };
    unawaited(
      Future<void>(() async {
        await _storage.write(cacheKey, {
          'preset': value.preset.id,
          'overrides': overrides,
          'resolvedAt': DateTime.now().toIso8601String(),
        });
      }).catchError((Object error) {
        logger.w('能力快照写入失败: ${error.runtimeType}');
      }),
    );
  }

  @visibleForTesting
  bool get hasActiveRefreshTimer => _refreshTimer?.isActive ?? false;

  @visibleForTesting
  Future<void> debugSetSnapshot(CapabilitySnapshot value) async {
    snapshot.value = value;
  }

  @override
  void onClose() {
    _refreshTimer?.cancel();
    _refreshTimer = null;
    super.onClose();
  }
}
