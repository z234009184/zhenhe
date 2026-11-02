import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/modules/profile/widgets/profile_coin_card.dart';

/// 任务 4.3 验收：我的页金币卡片与邀请入口。
void main() {
  Future<void> pump(
    WidgetTester tester, {
    int? balance,
    String? vipText,
    required void Function(String) record,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: const [ZhColors.dark]),
        home: Scaffold(
          body: ProfileCoinCard(
            balance: balance,
            vipStatusText: vipText,
            onOpen: () => record('open'),
            onRecharge: () => record('recharge'),
            onExchange: () => record('exchange'),
          ),
        ),
      ),
    );
  }

  testWidgets('显示余额与会员状态，按钮回调', (tester) async {
    final taps = <String>[];
    await pump(
      tester,
      balance: 660,
      vipText: '会员有效期至 2026-12-31',
      record: taps.add,
    );
    expect(find.text('我的金币'), findsOneWidget);
    expect(find.text('660'), findsOneWidget);
    expect(find.text('会员有效期至 2026-12-31'), findsOneWidget);
    await tester.tap(find.text('充值'));
    await tester.tap(find.text('兑换会员'));
    await tester.tap(find.text('660'));
    expect(taps, ['recharge', 'exchange', 'open']);
  });

  testWidgets('钱包未加载时显示占位', (tester) async {
    await pump(tester, balance: null, vipText: null, record: (_) {});
    expect(find.text('--'), findsOneWidget);
    expect(find.text('未开通会员'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('我的页接入金币卡片与邀请好友入口', () {
    final source = File(
      'lib/app/modules/profile/views/profile_view.dart',
    ).readAsStringSync();
    expect(source.contains('ProfileCoinCard('), isTrue);
    expect(source.contains("title: '邀请好友'"), isTrue);
    expect(source.contains('Routes.INVITE'), isTrue);
  });
}
