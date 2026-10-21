import 'package:window_manager/window_manager.dart';

/// 全屏操作串行化；离开页面等待迟到写入，再恢复原始窗口状态。
class ShortplayDesktopFullscreen {
  ShortplayDesktopFullscreen({
    Future<bool> Function()? read,
    Future<void> Function(bool)? write,
  }) : _read = read ?? windowManager.isFullScreen,
       _write = write ?? windowManager.setFullScreen;
  final Future<bool> Function() _read;
  final Future<void> Function(bool) _write;
  Future<void> _pending = Future.value();
  bool? _baseline;
  bool fullscreen = false;
  bool _closing = false;

  /// 进入页面及系统窗口按钮切换后同步；原始状态只保存一次。
  Future<void> synchronize() {
    if (_closing) return Future.value();
    final next = _pending.catchError((Object _) {}).then((_) async {
      final current = await _read();
      _baseline ??= current;
      fullscreen = current;
    });
    _pending = next;
    return next;
  }

  Future<void> set(bool value) {
    if (_closing) return Future.value();
    final next = _pending.catchError((Object _) {}).then((_) async {
      _baseline ??= await _read();
      await _write(value);
      fullscreen = value;
    });
    _pending = next;
    return next;
  }

  Future<void> restore() async {
    _closing = true;
    try {
      await _pending;
    } catch (_) {
      /* 仍需恢复已修改的窗口。 */
    }
    final baseline = _baseline;
    if (baseline != null) {
      await _write(baseline);
      fullscreen = baseline;
      _baseline = null;
    }
  }
}
