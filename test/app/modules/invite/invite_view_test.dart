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
import '../../../support_style_source.dart';

/// 任务 5.1 验收：邀请好友页（邀请码复制、规则说明、统计与邀请记录）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeCoinApi api;
  String? clipboard;
  Map<dynamic, dynamic>? shared;
  bool shareUnavailable = false;

  setUp(() async {
    Get.testMode = true;
    Get.reset();
    api = FakeCoinApi();
    clipboard = null;
    shared = null;
    shareUnavailable = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/share'),
          (call) async {
            shared = call.arguments as Map;
            return shareUnavailable
                ? 'dev.fluttercommunity.plus/share/unavailable'
                : 'test-share-target';
          },
        );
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
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/share'),
          null,
        );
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

  testWidgets('复制邀请链接带当前邀请码', (tester) async {
    await pumpInvite(tester);
    await tester.tap(find.text('复制邀请链接'));
    await tester.pump();
    expect(clipboard, 'https://zhenhewenyin.top/invite/?code=AB23CD');
    expect(find.text('邀请链接已复制'), findsOneWidget);
  });

  testWidgets('退出登录后不能复制旧账号邀请链接', (tester) async {
    await pumpInvite(tester);
    Get.find<CoinService>().clear();
    await tester.pump();
    await tester.tap(find.text('复制邀请链接'));
    await tester.pump();
    expect(clipboard, isNull);
  });

  testWidgets('系统分享包含链接及弹出位置', (tester) async {
    await pumpInvite(tester);
    await tester.tap(find.text('分享邀请链接'));
    await tester.pumpAndSettle();
    expect(
      shared?['text'],
      contains('https://zhenhewenyin.top/invite/?code=AB23CD'),
    );
    expect(shared?['originWidth'], greaterThan(0));
  });

  testWidgets('分享不可用时提示复制链接', (tester) async {
    shareUnavailable = true;
    await pumpInvite(tester);
    await tester.tap(find.text('分享邀请链接'));
    await tester.pumpAndSettle();
    expect(find.text('当前系统未提供分享结果，可复制邀请链接发送给好友'), findsOneWidget);
  });

  testWidgets('320 宽度可显示新增按钮且无溢出', (tester) async {
    await pumpInvite(tester);
    tester.view.physicalSize = const Size(320, 1800);
    await tester.pumpAndSettle();
    expect(find.text('复制邀请链接'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('邀请页继续使用统一设计组件', () {
    expectStyleClean(['lib/app/modules/invite/views']);
  });

  testWidgets('按全局参数显示规则与统计', (tester) async {
    await pumpInvite(tester);
    expect(
      find.text('好友通过邀请链接注册并关联，首次充值后你可获得其充值金币的 20%，单次最多 500 金币'),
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
