import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zhenhe/app/data/coin/coin_models.dart';
import 'package:zhenhe/app/services/coin_api.dart';
import 'package:zhenhe/app/services/coin_service.dart';

/// 任务 2.1 验收：CoinService 是钱包状态唯一来源，兑换后联动会员刷新。
class _FakeCoinApi implements CoinApi {
  CoinWallet wallet = const CoinWallet(
    coinBalance: 200,
    inviteCode: 'AB23CD',
    vipExpireAt: null,
    isVip: false,
    hasInviter: false,
    inviteeCount: 0,
    inviteRewardTotal: 0,
  );
  int walletCalls = 0;
  Completer<void>? holdWallet;
  Object? exchangeError;
  String? exchangedPlanId;

  @override
  Future<CoinWallet> getMyWallet() async {
    walletCalls++;
    final hold = holdWallet;
    if (hold != null) await hold.future;
    return wallet;
  }

  @override
  Future<VipExchangeResult> exchangeVip(String planId) async {
    exchangedPlanId = planId;
    final error = exchangeError;
    if (error != null) throw error;
    final expire = DateTime.utc(2026, 12, 1);
    wallet = CoinWallet(
      coinBalance: wallet.coinBalance - 150,
      inviteCode: wallet.inviteCode,
      vipExpireAt: expire,
      isVip: true,
      hasInviter: wallet.hasInviter,
      inviteeCount: wallet.inviteeCount,
      inviteRewardTotal: wallet.inviteRewardTotal,
    );
    return VipExchangeResult(
      coinBalance: wallet.coinBalance,
      vipExpireAt: expire,
    );
  }

  @override
  Future<bool> checkInviteCode(String code) async =>
      code.trim().toUpperCase() == 'AB23CD';

  @override
  Future<List<CoinPackage>> listPackages() async => const [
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
  Future<List<VipPlan>> listPlans() async => const [
    VipPlan(
      id: 'v30',
      name: '30 天会员',
      days: 30,
      coinCost: 150,
      enabled: true,
      sort: 20,
    ),
  ];

  @override
  Future<MembershipSettings> getSettings() async =>
      const MembershipSettings(inviteRewardRate: 0.2, inviteRewardCap: 500);

  @override
  Future<List<CoinLedgerEntry>> listMyLedger({
    DateTime? before,
    int limit = 20,
  }) async => const [];

  @override
  Future<List<InviteeRecord>> listMyInvitees({
    int limit = 20,
    int offset = 0,
  }) async => const [];
}

void main() {
  late _FakeCoinApi api;
  late int vipRefreshCount;
  late CoinService service;

  setUp(() {
    Get.testMode = true;
    Get.reset();
    api = _FakeCoinApi();
    vipRefreshCount = 0;
    service = CoinService(
      api: api,
      onVipChanged: () async => vipRefreshCount++,
    );
  });

  tearDown(Get.reset);

  test('refresh 后持有钱包', () async {
    expect(service.wallet.value, isNull);
    await service.refresh();
    expect(service.wallet.value?.coinBalance, 200);
    expect(service.wallet.value?.inviteCode, 'AB23CD');
  });

  test('并发 refresh 只发一次请求', () async {
    api.holdWallet = Completer<void>();
    final first = service.refresh();
    final second = service.refresh();
    expect(service.isLoading.value, isTrue);
    api.holdWallet!.complete();
    await Future.wait([first, second]);
    expect(api.walletCalls, 1);
    expect(service.isLoading.value, isFalse);
  });

  test('兑换成功：更新余额并联动会员刷新', () async {
    await service.refresh();
    final result = await service.exchangeVip(
      const VipPlan(
        id: 'v30',
        name: '30 天会员',
        days: 30,
        coinCost: 150,
        enabled: true,
        sort: 20,
      ),
    );
    expect(api.exchangedPlanId, 'v30');
    expect(result.coinBalance, 50);
    expect(service.wallet.value?.coinBalance, 50);
    expect(service.wallet.value?.isVip, isTrue);
    expect(vipRefreshCount, 1);
  });

  test('余额不足：抛出中文提示，钱包不变，不刷新会员', () async {
    await service.refresh();
    api.exchangeError = CoinException.fromCode('insufficient_balance');
    await expectLater(
      service.exchangeVip(
        const VipPlan(
          id: 'v365',
          name: '365 天会员',
          days: 365,
          coinCost: 1400,
          enabled: true,
          sort: 40,
        ),
      ),
      throwsA(isA<CoinException>().having((e) => e.message, 'message', '金币不足')),
    );
    expect(service.wallet.value?.coinBalance, 200);
    expect(vipRefreshCount, 0);
  });

  test('clear 清空钱包（退出登录）', () async {
    await service.refresh();
    service.clear();
    expect(service.wallet.value, isNull);
  });

  test('clear 之后迟到的 refresh 结果不再写回', () async {
    api.holdWallet = Completer<void>();
    final pending = service.refresh();
    service.clear();
    api.holdWallet!.complete();
    await pending;
    expect(service.wallet.value, isNull);
  });

  test('SupabaseCoinApi 把服务端错误码映射为 CoinException', () {
    final mapped = SupabaseCoinApi.mapError(
      const PostgrestException(message: 'insufficient_balance', code: 'P0001'),
    );
    expect(mapped, isA<CoinException>());
    expect((mapped as CoinException).code, 'insufficient_balance');
    expect(mapped.message, '金币不足');

    final network = SupabaseCoinApi.mapError(TimeoutException('超时'));
    expect((network as CoinException).message, '网络异常，请稍后重试');
  });
}
