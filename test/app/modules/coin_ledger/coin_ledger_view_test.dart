import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/data/coin/coin_models.dart';
import 'package:zhenhe/app/design/components/zh_empty_state.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/modules/coin_ledger/controllers/coin_ledger_controller.dart';
import 'package:zhenhe/app/modules/coin_ledger/views/coin_ledger_view.dart';
import 'package:zhenhe/app/services/coin_service.dart';

import '../../../support/fake_coin_api.dart';

/// 任务 4.2 验收：金币明细分页、空状态与失败重试。
CoinLedgerEntry _entry(int i, int delta, CoinLedgerKind kind) =>
    CoinLedgerEntry(
      id: 'l$i',
      delta: delta,
      balanceAfter: 1000 - i,
      kind: kind,
      note: '',
      createdAt: DateTime.utc(2026, 11, 1).subtract(Duration(minutes: i)),
    );

void main() {
  late FakeCoinApi api;

  setUp(() {
    Get.testMode = true;
    Get.reset();
    api = FakeCoinApi();
    Get.put(CoinService(api: api, onVipChanged: () async {}));
  });

  tearDown(Get.reset);

  Future<void> pumpLedger(WidgetTester tester) async {
    Get.put(CoinLedgerController());
    await tester.pumpWidget(
      GetMaterialApp(
        theme: ThemeData(extensions: const [ZhColors.dark]),
        home: const CoinLedgerView(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('显示类型、增减与变动后余额', (tester) async {
    api.ledger = [
      _entry(0, 330, CoinLedgerKind.recharge),
      _entry(1, -150, CoinLedgerKind.vipExchange),
    ];
    await pumpLedger(tester);
    expect(find.text('金币明细'), findsOneWidget);
    expect(find.text('充值'), findsOneWidget);
    expect(find.text('+330'), findsOneWidget);
    expect(find.text('兑换会员'), findsOneWidget);
    expect(find.text('-150'), findsOneWidget);
    expect(find.text('余额 1000'), findsOneWidget);
  });

  testWidgets('无记录显示空状态', (tester) async {
    await pumpLedger(tester);
    expect(find.byType(ZhEmptyState), findsOneWidget);
    expect(find.text('还没有金币记录'), findsOneWidget);
  });

  testWidgets('加载失败可重试', (tester) async {
    api.nextLedgerError = Exception('网络错误');
    api.ledger = [_entry(0, 100, CoinLedgerKind.inviteReward)];
    await pumpLedger(tester);
    expect(find.text('重试'), findsOneWidget);
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('邀请奖励'), findsOneWidget);
  });

  testWidgets('滚动到底加载下一页，以最后一条时间为游标', (tester) async {
    api.ledger = [
      for (var i = 0; i < 45; i++) _entry(i, 10, CoinLedgerKind.recharge),
    ];
    await pumpLedger(tester);
    expect(api.ledgerBefores, [null]);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -20000));
    await tester.pumpAndSettle();
    expect(api.ledgerBefores.length, greaterThanOrEqualTo(2));
    expect(api.ledgerBefores[1], api.ledger[19].createdAt);
    expect(tester.takeException(), isNull);
  });
}
