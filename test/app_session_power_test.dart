import 'package:zhenhe/app/services/vip_service.dart';
import 'package:zhenhe/app_session.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    Get.reset();
  });

  testWidgets('网络刷新使用 30 秒缓存且不会自行周期探测', (tester) async {
    final session = AppSession();
    var probeCount = 0;
    Future<bool> probe() async {
      probeCount++;
      return true;
    }

    expect(
      await session.refreshConnectivity(force: true, probe: probe),
      isTrue,
    );
    expect(await session.refreshConnectivity(probe: probe), isTrue);
    expect(probeCount, 1);

    await tester.pump(const Duration(hours: 1));
    expect(probeCount, 1);

    expect(
      await session.refreshConnectivity(force: true, probe: probe),
      isTrue,
    );
    expect(probeCount, 2);
  });

  test('VIP 周期刷新仅在前台存在', () {
    final service = VipService();

    service.setForegroundActive(true);
    expect(service.hasActivePeriodicRefresh, isTrue);

    service.setForegroundActive(false);
    expect(service.hasActivePeriodicRefresh, isFalse);

    service.setForegroundActive(true);
    expect(service.hasActivePeriodicRefresh, isTrue);

    service.onClose();
    expect(service.hasActivePeriodicRefresh, isFalse);
  });

  test('设备会话轮询进入后台后立即取消', () {
    final session = AppSession();

    session.startDeviceSessionChecksForTesting();
    expect(session.hasActiveDeviceSessionChecks, isTrue);

    session.didChangeAppLifecycleState(AppLifecycleState.paused);
    expect(session.hasActiveDeviceSessionChecks, isFalse);
  });
}
