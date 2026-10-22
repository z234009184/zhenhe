import 'package:zhenhe/app/services/screen_awake_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('多个页面持有常亮时，仅在最后一个释放后关闭', () async {
    final toggles = <bool>[];
    var platformEnabled = false;
    final service = ScreenAwakeService(
      toggle: (enabled) async {
        toggles.add(enabled);
        platformEnabled = enabled;
      },
      isEnabled: () async => platformEnabled,
    );

    await service.setOwner('video', enabled: true);
    await service.setOwner('short-drama', enabled: true);
    await service.setOwner('video', enabled: false);

    expect(toggles, <bool>[true]);
    expect(service.ownerCount, 1);

    await service.setOwner('short-drama', enabled: false);

    expect(toggles, <bool>[true, false]);
    expect(service.ownerCount, 0);
  });

  test('系统丢失常亮后，协调时重新申请', () async {
    final toggles = <bool>[];
    var platformEnabled = false;
    final service = ScreenAwakeService(
      toggle: (enabled) async {
        toggles.add(enabled);
        platformEnabled = enabled;
      },
      isEnabled: () async => platformEnabled,
    );

    await service.setOwner('video', enabled: true);
    platformEnabled = false;
    await service.reconcile();

    expect(toggles, <bool>[true, true]);
    expect(service.ownerCount, 1);
  });

  test('并发变更按最终持有状态串行写入平台', () async {
    final toggles = <bool>[];
    var platformEnabled = false;
    final service = ScreenAwakeService(
      toggle: (enabled) async {
        toggles.add(enabled);
        platformEnabled = enabled;
      },
      isEnabled: () async => platformEnabled,
    );

    await Future.wait([
      service.setOwner('video', enabled: true),
      service.setOwner('video', enabled: false),
    ]);

    expect(service.ownerCount, 0);
    expect(toggles, isEmpty);
  });
}
