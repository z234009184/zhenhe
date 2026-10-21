import 'dart:async';

import 'package:get/get.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../app_session.dart';

typedef ScreenAwakeToggle = Future<void> Function(bool enabled);
typedef ScreenAwakeStateReader = Future<bool> Function();

/// 统一协调应用的屏幕常亮状态。
///
/// `wakelock_plus` 的开关是进程级状态，不能由单个页面直接关闭；
/// 多个页面同时持有时，仅在最后一个持有者释放后才关闭常亮。
class ScreenAwakeService extends GetxService {
  ScreenAwakeService({
    ScreenAwakeToggle? toggle,
    ScreenAwakeStateReader? isEnabled,
  }) : _toggle = toggle ?? ((enabled) => WakelockPlus.toggle(enable: enabled)),
       _isEnabled = isEnabled ?? (() => WakelockPlus.enabled);

  final ScreenAwakeToggle _toggle;
  final ScreenAwakeStateReader _isEnabled;
  final Set<String> _owners = <String>{};
  Future<void> _pendingOperation = Future<void>.value();
  // 应用启动时默认不持有常亮，避免申请与立即释放并发时多写一次平台状态。
  bool? _lastAppliedState = false;

  int get ownerCount => _owners.length;

  bool get isRequested => _owners.isNotEmpty;

  /// 设置一个页面是否需要保持屏幕常亮。
  Future<void> setOwner(String ownerId, {required bool enabled}) {
    if (ownerId.isEmpty) {
      throw ArgumentError.value(ownerId, 'ownerId', '常亮持有者不能为空');
    }

    final changed = enabled ? _owners.add(ownerId) : _owners.remove(ownerId);
    if (!changed) return _pendingOperation;
    return _enqueueSync();
  }

  /// 在应用恢复前台或播放持续期间确认系统常亮状态仍有效。
  Future<void> reconcile() => _enqueueSync(checkPlatformState: true);

  Future<void> _enqueueSync({bool checkPlatformState = false}) {
    final operation = _pendingOperation.then((_) async {
      final desiredState = isRequested;
      if (checkPlatformState) {
        try {
          final platformState = await _isEnabled();
          _lastAppliedState = platformState;
        } catch (error) {
          // 读取失败时继续写入目标状态，避免漏掉被系统清除的常亮申请。
          _lastAppliedState = null;
          logger.w('读取屏幕常亮状态失败: $error');
        }
      }

      if (_lastAppliedState == desiredState) return;

      try {
        await _toggle(desiredState);
        _lastAppliedState = desiredState;
      } catch (error) {
        _lastAppliedState = null;
        logger.w('更新屏幕常亮状态失败: $error');
      }
    });
    _pendingOperation = operation;
    return operation;
  }

  @override
  void onClose() {
    _owners.clear();
    unawaited(_enqueueSync());
    super.onClose();
  }
}
