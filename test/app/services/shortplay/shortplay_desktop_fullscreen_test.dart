import 'dart:async';
import 'package:zhenhe/app/services/shortplay/shortplay_desktop_fullscreen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('进入时读取全屏，系统按钮变化同步但不覆盖原始状态', () async {
    var current = true;
    final owner = ShortplayDesktopFullscreen(
      read: () async => current,
      write: (value) async => current = value,
    );
    await owner.synchronize();
    expect(owner.fullscreen, isTrue);
    current = false;
    await owner.synchronize();
    expect(owner.fullscreen, isFalse);
    await owner.restore();
    expect(current, isTrue);
  });
  test('退出等待迟到的全屏写入并恢复进入前窗口状态', () async {
    var current = false;
    final gate = Completer<void>();
    final writes = <bool>[];
    final owner = ShortplayDesktopFullscreen(
      read: () async => current,
      write: (value) async {
        writes.add(value);
        if (value) await gate.future;
        current = value;
      },
    );
    final entering = owner.set(true);
    await Future<void>.delayed(Duration.zero);
    final leaving = owner.restore();
    gate.complete();
    await entering;
    await leaving;
    expect(current, isFalse);
    expect(writes, [true, false]);
    await owner.set(true);
    expect(writes, [true, false]);
  });
  test('原本全屏的窗口离开后仍全屏，恢复失败允许重试', () async {
    var current = true, fail = true;
    final owner = ShortplayDesktopFullscreen(
      read: () async => current,
      write: (value) async {
        if (value && fail) throw StateError('failed');
        current = value;
      },
    );
    await owner.set(false);
    await expectLater(owner.restore(), throwsStateError);
    fail = false;
    await owner.restore();
    expect(current, isTrue);
  });
}
