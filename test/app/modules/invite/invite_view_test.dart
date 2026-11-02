import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/data/coin/coin_models.dart';
import 'package:zhenhe/app/design/components/zh_empty_state.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/modules/invite/controllers/invite_controller.dart';
import 'package:zhenhe/app/modules/invite/views/invite_view.dart';
import 'package:zhenhe/app/services/coin_service.dart';

import '../../../support/fake_coin_api.dart';

/// 任务 5.1 验收：邀请好友页（邀请码复制、规则说明、统计与邀请记录）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeCoinApi api;
  String? clipboard;

  setUp(() async {
    Get.testMode = true;
    Get.reset();
    api = FakeCoinApi();
    clipboard = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboard = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
    final coins = Get.put(CoinService(api: api, onVipChanged: () async {}));
    await coins.refresh();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    Get.reset();
  });

  Future<void> pumpInvite(WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Get.put(InviteController());
    await tester.pumpWidget(
      GetMaterialApp(
        theme: ThemeData(extensions: const [ZhColors.dark]),
        navigatorObservers: [FlutterSmartDialog.observer],
        builder: FlutterSmartDialog.init(),
        home: const InviteView(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('显示邀请码并可复制', (tester) async {
    await pumpInvite(tester);
    expect(find.text('邀请好友'), findsOneWidget);
    expect(find.text('AB23CD'), findsOneWidget);
    await tester.tap(find.text('复制邀请码'));
    await tester.pump();
    expect(clipboard, 'AB23CD');
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('按全局参数显示规则与统计', (tester) async {
    await pumpInvite(tester);
    expect(
      find.text('好友注册时填写你的邀请码，首次充值后你可获得其充值金币的 20%，单次最多 500 金币'),
      findsOneWidget,
    );
    expect(find.text('已邀请 2 人'), findsOneWidget);
    expect(find.text('累计奖励 66 金币'), findsOneWidget);
  });

  testWidgets('奖励比例为 0 时提示暂未开启', (tester) async {
    api.settings = const MembershipSettings(
      inviteRewardRate: 0,
      inviteRewardCap: 500,
    );
    await pumpInvite(tester);
    expect(find.text('邀请奖励暂未开启'), findsOneWidget);
  });

  testWidgets('邀请记录：打码邮箱与首充状态', (tester) async {
    api.invitees = [
      InviteeRecord(
        maskedEmail: 'b***@qq.com',
        registeredAt: DateTime.utc(2026, 11, 1),
        hasRecharged: true,
        rewardCoins: 66,
      ),
      InviteeRecord(
        maskedEmail: 'c***@163.com',
        registeredAt: DateTime.utc(2026, 11, 2),
        hasRecharged: false,
        rewardCoins: 0,
      ),
    ];
    await pumpInvite(tester);
    expect(find.text('b***@qq.com'), findsOneWidget);
    expect(find.text('已首充 · +66 金币'), findsOneWidget);
    expect(find.text('c***@163.com'), findsOneWidget);
    expect(find.text('未充值'), findsOneWidget);
  });

  testWidgets('无邀请记录显示空状态', (tester) async {
    await pumpInvite(tester);
    expect(find.byType(ZhEmptyState), findsOneWidget);
    expect(find.text('还没有邀请记录'), findsOneWidget);
  });

  testWidgets('邀请记录加载失败可重试', (tester) async {
    api.nextInviteesError = Exception('网络错误');
    api.invitees = [
      InviteeRecord(
        maskedEmail: 'b***@qq.com',
        registeredAt: DateTime.utc(2026, 11, 1),
        hasRecharged: false,
        rewardCoins: 0,
      ),
    ];
    await pumpInvite(tester);
    expect(find.text('重试'), findsOneWidget);
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('b***@qq.com'), findsOneWidget);
  });
}
