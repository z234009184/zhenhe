import 'package:zhenhe/app/modules/vip_admin/controllers/vip_admin_controller.dart';
import 'package:zhenhe/app/modules/vip_admin/views/vip_admin_settings_view.dart';
import 'package:zhenhe/app/modules/vip_admin/views/vip_admin_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.put(
      VipAdminController(
        allowedAdminOverride: true,
        messagePresenter: (_) {},
        rpcCaller: (_, __) async => {
          'vip_public_enabled': false,
          'vip_public_updated_at': '2026-08-18T08:00:00Z',
          'vip_public_updated_by': 'admin-1',
        },
      ),
    );
  });

  tearDown(Get.reset);

  testWidgets('一级页通过设置入口访问二级开关页面', (tester) async {
    await tester.pumpWidget(const GetMaterialApp(home: VipAdminView()));

    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    final actions = appBar.actions!;
    expect((actions.first as IconButton).tooltip, 'VIP 管理设置');
    expect((actions.last as IconButton).tooltip, '查看全部 VIP 操作记录');
    expect(find.text('VIP 对外开放'), findsNothing);
  });

  testWidgets('设置二级页展示 VIP 对外开放开关', (tester) async {
    await tester.pumpWidget(const GetMaterialApp(home: VipAdminSettingsView()));
    await tester.pump();

    expect(find.text('VIP 对外开放'), findsOneWidget);
    expect(find.text('通过邮箱查找用户'), findsNothing);
  });
}
