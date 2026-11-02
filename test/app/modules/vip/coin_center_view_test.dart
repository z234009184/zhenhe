import 'package:flutter/material.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/data/app_config_entity.dart';
import 'package:zhenhe/app/design/components/zh_empty_state.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/modules/vip/controllers/vip_controller.dart';
import 'package:zhenhe/app/modules/vip/views/vip_view.dart';
import 'package:zhenhe/app/routes/app_pages.dart';
import 'package:zhenhe/app/services/coin_service.dart';
import 'package:zhenhe/app/services/vip_service.dart';
import 'package:zhenhe/app_session.dart';

import '../../../support/fake_coin_api.dart';

/// 任务 4.1 验收：VIP 页改为金币中心（兑换会员、充值套餐与收款码、明细入口）。
void main() {
  late FakeCoinApi api;
  late CoinService coins;
  late VipService vip;

  setUp(() async {
    Get.testMode = true;
    Get.reset();
    app = AppSession();
    app.config = AppConfigEntity()..vipQrcodeWx = 'https://example.com/wx.png';
    api = FakeCoinApi();
    vip = Get.put(VipService());
    vip.publicAccessState.value = VipPublicAccessState.enabled;
    coins = Get.put(CoinService(api: api, onVipChanged: () async {}));
    await coins.refresh();
  });

  tearDown(Get.reset);

  Future<void> pumpCenter(WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Get.put(
      VipController(
        emailProvider: () => 'bob@test.local',
        userIdProvider: () => 'user-1234',
      ),
    );
    await tester.pumpWidget(
      GetMaterialApp(
        theme: ThemeData(extensions: const [ZhColors.dark]),
        navigatorObservers: [FlutterSmartDialog.observer],
        builder: FlutterSmartDialog.init(),
        getPages: [
          GetPage(
            name: Routes.COIN_LEDGER,
            page: () => const Scaffold(body: Text('明细页')),
          ),
        ],
        home: const VipView(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('显示余额、兑换套餐与充值套餐', (tester) async {
    await pumpCenter(tester);
    expect(find.text('金币中心'), findsOneWidget);
    expect(find.text('我的金币'), findsOneWidget);
    expect(find.text('200'), findsOneWidget);
    expect(find.text('兑换会员'), findsOneWidget);
    expect(find.text('30 天会员'), findsOneWidget);
    expect(find.text('150 金币'), findsOneWidget);
    expect(find.text('充值金币'), findsOneWidget);
    expect(find.text('100 金币'), findsOneWidget);
    expect(find.text('¥10'), findsOneWidget);
    expect(find.text('¥30'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('余额足够：确认后兑换并刷新余额', (tester) async {
    await pumpCenter(tester);
    final card = find.ancestor(
      of: find.text('30 天会员'),
      matching: find.byType(InkWell),
    );
    await tester.tap(
      find.descendant(of: card.first, matching: find.text('兑换')).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('兑换「30 天会员」'), findsOneWidget);
    expect(find.text('将消耗 150 金币，兑换后余额 50 金币'), findsOneWidget);
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(api.exchangedPlanIds, ['v30']);
    expect(find.text('50'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('取消确认不兑换', (tester) async {
    await pumpCenter(tester);
    await tester.tap(find.text('兑换').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(api.exchangedPlanIds, isEmpty);
  });

  testWidgets('余额不足：按钮显示金币不足且不发起兑换', (tester) async {
    await pumpCenter(tester);
    expect(find.text('金币不足'), findsOneWidget);
    await tester.tap(find.text('金币不足'));
    await tester.pumpAndSettle();
    expect(api.exchangedPlanIds, isEmpty);
    expect(find.text('兑换「365 天会员」'), findsNothing);
  });

  testWidgets('点击充值套餐显示收款码与入账说明', (tester) async {
    await pumpCenter(tester);
    await tester.tap(find.text('¥30'));
    await tester.pumpAndSettle();
    expect(find.text('扫码付款'), findsOneWidget);
    expect(find.text('330 金币 · ¥30'), findsOneWidget);
    expect(find.textContaining('付款后请联系管理员入账'), findsOneWidget);
    expect(find.textContaining('bob@test.local'), findsWidgets);
    expect(find.textContaining('user-1234'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('金币明细入口跳转明细页', (tester) async {
    await pumpCenter(tester);
    await tester.tap(find.text('金币明细'));
    await tester.pumpAndSettle();
    expect(find.text('明细页'), findsOneWidget);
  });

  testWidgets('对外开放关闭且非会员：显示暂未开放', (tester) async {
    vip.publicAccessState.value = VipPublicAccessState.hidden;
    await pumpCenter(tester);
    expect(find.byType(ZhEmptyState), findsOneWidget);
    expect(find.text('会员功能暂未开放'), findsOneWidget);
    expect(find.text('兑换会员'), findsNothing);
  });

  testWidgets('套餐加载失败可重试', (tester) async {
    api.nextCatalogError = Exception('网络错误');
    await pumpCenter(tester);
    expect(find.text('重试'), findsOneWidget);
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('30 天会员'), findsOneWidget);
  });
}
