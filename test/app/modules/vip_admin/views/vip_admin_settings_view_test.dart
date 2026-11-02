import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/data/coin/coin_admin_models.dart';
import 'package:zhenhe/app/data/coin/coin_models.dart';
import 'package:zhenhe/app/design/components/zh_navigation_bar.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/modules/vip_admin/controllers/vip_admin_controller.dart';
import 'package:zhenhe/app/modules/vip_admin/views/vip_admin_settings_view.dart';
import 'package:zhenhe/app/modules/vip_admin/views/vip_admin_view.dart';
import 'package:zhenhe/app/services/coin_admin_api.dart';

/// 任务 6.1、6.2 验收：管理后台页面结构。
class _ViewAdminApi implements CoinAdminApi {
  @override
  Future<List<CoinPackage>> listAllPackages() async => const [
    CoinPackage(
      id: 'p1',
      name: '100 金币',
      priceCents: 1000,
      coins: 100,
      enabled: true,
      sort: 10,
    ),
  ];

  @override
  Future<List<VipPlan>> listAllPlans() async => const [
    VipPlan(
      id: 'v1',
      name: '30 天会员',
      days: 30,
      coinCost: 150,
      enabled: false,
      sort: 20,
    ),
  ];

  @override
  Future<MembershipSettings> getSettings() async =>
      const MembershipSettings(inviteRewardRate: 0.2, inviteRewardCap: 500);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.put(
      VipAdminController(
        allowedAdminOverride: true,
        messagePresenter: (_) {},
        coinAdminApi: _ViewAdminApi(),
        rpcCaller: (_, __) async => {
          'vip_public_enabled': false,
          'vip_public_updated_at': '2026-08-18T08:00:00Z',
          'vip_public_updated_by': 'admin-1',
        },
      ),
    );
  });

  tearDown(Get.reset);

  Widget app(Widget home) => GetMaterialApp(
    theme: ThemeData(extensions: const [ZhColors.dark]),
    home: home,
  );

  testWidgets('一级页：用户查询与设置、流水入口，无加减时长按钮', (tester) async {
    await tester.pumpWidget(app(const VipAdminView()));
    await tester.pump();
    expect(find.byType(ZhNavigationBar), findsOneWidget);
    expect(find.text('会员管理'), findsOneWidget);
    expect(find.byTooltip('会员管理设置'), findsOneWidget);
    expect(find.byTooltip('金币流水'), findsOneWidget);
    expect(find.text('查询'), findsOneWidget);
    expect(find.textContaining('增加 7 天'), findsNothing);
    expect(find.textContaining('取消 VIP'), findsNothing);
  });

  testWidgets('设置页：开放开关、邀请参数、充值套餐与会员套餐', (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(const VipAdminSettingsView()));
    await tester.pumpAndSettle();
    expect(find.text('VIP 对外开放'), findsOneWidget);
    expect(find.text('邀请奖励'), findsOneWidget);
    expect(find.text('充值套餐'), findsOneWidget);
    expect(find.text('会员套餐'), findsOneWidget);
    expect(find.text('100 金币'), findsOneWidget);
    expect(find.text('30 天会员'), findsOneWidget);
    expect(find.text('已停用'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
