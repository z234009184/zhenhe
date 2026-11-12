import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/modules/profile/controllers/profile_controller.dart';
import 'package:zhenhe/app/routes/app_pages.dart';
import 'package:zhenhe/app/services/capability/capability_service.dart';
import 'package:zhenhe/app/services/capability/capability_resolver.dart';
import 'package:zhenhe/app_session.dart';

class _ProfileForShare extends ProfileController {
  @override
  // 此测试只验证分享入口，不读取真实用户存储。
  // ignore: must_call_super
  void onInit() {}
}

void main() {
  tearDown(Get.reset);
  testWidgets('分享好友统一进入带邀请码的分享页面', (tester) async {
    Get.testMode = true;
    app = AppSession();
    Get.put(CapabilityService()).snapshot.value = resolveCapabilities(
      presetId: 'full',
      overrides: null,
    );
    final controller = Get.put(_ProfileForShare());
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: '/',
        getPages: [
          GetPage(
            name: '/',
            page: () => const Scaffold(body: Text('我的')),
          ),
          GetPage(
            name: Routes.INVITE,
            page: () => const Scaffold(body: Text('邀请链接分享')),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    unawaited(controller.onTapShare());
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.INVITE);
    expect(find.text('邀请链接分享'), findsOneWidget);
    Get.back();
    await tester.pumpAndSettle();
  });
}
