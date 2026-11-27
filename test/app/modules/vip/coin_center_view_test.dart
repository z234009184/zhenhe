import 'package:flutter/material.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/data/app_config_entity.dart';
import 'package:zhenhe/app/design/components/zh_empty_state.dart';
import 'package:zhenhe/app/design/components/zh_button.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/modules/vip/controllers/vip_controller.dart';
import 'package:zhenhe/app/modules/vip/views/vip_view.dart';
import 'package:zhenhe/app/routes/app_pages.dart';
import 'package:zhenhe/app/services/coin_service.dart';
import 'package:zhenhe/app/services/vip_service.dart';
import 'package:zhenhe/app_session.dart';

import '../../../support/fake_coin_api.dart';
import '../../../support_style_source.dart';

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

  Future<void> pumpCenter(
    WidgetTester tester, {
    Size size = const Size(430, 1600),
    Brightness brightness = Brightness.dark,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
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
        theme: ThemeData(
          brightness: brightness,
          extensions: [
            brightness == Brightness.dark ? ZhColors.dark : ZhColors.light,
          ],
        ),
        navigatorObservers: [FlutterSmartDialog.observer],
        builder: FlutterSmartDialog.init(),
        getPages: [
          GetPage(
            name: Routes.COIN_LEDGER,
            page: () => const Scaffold(body: Text('明细页')),
          ),
        ],
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: const VipView(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('手机首屏可直接充值，充值位于兑换之前', (tester) async {
    await pumpCenter(tester, size: const Size(390, 844));
    final recharge = find.widgetWithText(ZhButton, '¥10 充值');
    expect(recharge.hitTestable(), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('充值金币')).dy,
      lessThan(tester.getTopLeft(find.text('兑换会员')).dy),
    );
    await tester.tap(recharge);
    await tester.pumpAndSettle();
    expect(find.text('扫码付款'), findsOneWidget);
    expect(find.text('100 金币 · ¥10'), findsOneWidget);
  });

  testWidgets('会员权益保留现有能力且不宣传 TV 支持', (tester) async {
    await pumpCenter(tester);
    await tester.scrollUntilVisible(find.text('会员权益'), 250);
    expect(find.textContaining('智能选源'), findsWidgets);
    expect(find.textContaining('影视工具箱'), findsWidgets);
    expect(find.textContaining('TV'), findsNothing);
    expect(find.text('30 天'), findsNothing);
  });

  for (final brightness in Brightness.values) {
    testWidgets('320 窄屏双倍字体与宽屏布局不溢出：${brightness.name}', (tester) async {
      await pumpCenter(
        tester,
        size: const Size(320, 900),
        brightness: brightness,
        textScale: 2,
      );
      await tester.scrollUntilVisible(find.text('会员权益'), 300);
      expect(tester.takeException(), isNull);
      tester.view.physicalSize = const Size(1200, 900);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  test('金币中心样式使用设计令牌', () {
    expectStyleClean(['lib/app/modules/vip/views']);
  });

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
    expect(find.text('¥10 充值'), findsOneWidget);
    expect(find.text('¥30 充值'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('余额足够：确认后兑换并刷新余额', (tester) async {
    await pumpCenter(tester);
    final card = find.byKey(const ValueKey('exchange-v30'));
    await tester.tap(find.descendant(of: card, matching: find.text('兑换')));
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
    await tester.tap(find.text('¥30 充值'));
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

  testWidgets('余额不足时可以返回充值区且不触发兑换', (tester) async {
    await pumpCenter(tester, size: const Size(390, 600));
    final goRecharge = find.text('金币不足？去充值');
    await tester.ensureVisible(goRecharge);
    await tester.tap(goRecharge);
    await tester.pumpAndSettle();
    expect(find.text('¥10 充值').hitTestable(), findsOneWidget);
    expect(api.exchangedPlanIds, isEmpty);
  });

  testWidgets('余额不可用时不把未知余额当作金币不足', (tester) async {
    await pumpCenter(tester);
    coins.clear();
    await tester.pumpAndSettle();
    expect(find.text('余额暂不可用'), findsOneWidget);
    expect(find.text('余额待刷新'), findsNWidgets(2));
    expect(find.text('金币不足'), findsNothing);
    await tester.tap(find.text('余额待刷新').first);
    await tester.pumpAndSettle();
    expect(api.exchangedPlanIds, isEmpty);
  });

  testWidgets('空套餐目录保留空态且不提供充值跳转', (tester) async {
    api.packages = [];
    api.plans = [];
    await pumpCenter(tester);
    expect(find.text('暂无充值套餐'), findsOneWidget);
    expect(find.text('暂无兑换套餐'), findsOneWidget);
    expect(find.text('金币不足？去充值'), findsNothing);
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
