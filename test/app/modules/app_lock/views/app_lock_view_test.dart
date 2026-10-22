import 'package:zhenhe/app/modules/app_lock/controllers/app_lock_controller.dart';
import 'package:zhenhe/app/modules/app_lock/views/app_lock_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  testWidgets('密码页退出后错误事件不再驱动已销毁的动画', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Get.testMode = true;
    final controller = Get.put(AppLockController());
    controller.mode = AppLockMode.set;
    controller.step.value = 'enter_new';
    await tester.pumpWidget(const GetMaterialApp(home: AppLockView()));
    controller.errorTick.value++;
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    controller.errorTick.value++;
    await tester.pump();
    expect(tester.takeException(), isNull);
    Get.reset();
  });
}
