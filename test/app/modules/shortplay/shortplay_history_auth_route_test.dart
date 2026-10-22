import 'package:zhenhe/app/modules/shortplay/bindings/shortplay_history_binding.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_history_controller.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_library_service.dart';
import 'package:zhenhe/app/routes/app_pages.dart';
import 'package:zhenhe/app_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'shortplay_storage_fixture.dart';

void main() {
  testWidgets('真实记录绑定在旧锁页退出后为新身份重新验证，不卡验证状态', (tester) async {
    final f = ShortplayStorageFixture();
    await tester.runAsync(f.open);
    app = AppSession()..storage = f.box;
    app.isPrivacyLockEnabled.value = true;
    app.isRequireLockOnHistory.value = true;
    Get.put<ShortplayLibraryService>(f.library, permanent: true);
    addTearDown(() async {
      Get.reset();
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(f.close);
    });
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: Routes.SHORTPLAY_HISTORY,
        getPages: [
          GetPage(
            name: Routes.SHORTPLAY_HISTORY,
            binding: ShortplayHistoryBinding(),
            page: () => GetBuilder<ShortplayHistoryController>(
              builder: (_) => const Scaffold(body: Text('记录内容区域')),
            ),
          ),
          GetPage(
            name: Routes.APP_LOCK,
            page: () => Scaffold(
              body: TextButton(
                onPressed: () => Get.back(result: true),
                child: const Text('通过验证'),
              ),
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    final c = Get.find<ShortplayHistoryController>();
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.APP_LOCK);
    expect(c.locked, true);
    f.user = 'new-account';
    f.library.refreshIdentity();
    await tester.pumpAndSettle();
    await tester.tap(find.text('通过验证'));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.APP_LOCK);
    expect(c.locked, true);
    await tester.tap(find.text('通过验证'));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.SHORTPLAY_HISTORY);
    expect(c.locked, false);
    expect(c.records, isEmpty);
  });
}
