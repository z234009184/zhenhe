import 'package:zhenhe/app/data/coin/coin_models.dart';
import 'package:zhenhe/app/services/coin_api.dart';

/// 金币相关页面测试共用的接口替身：内存状态，可注入失败。
class FakeCoinApi implements CoinApi {
  CoinWallet wallet = const CoinWallet(
    coinBalance: 200,
    inviteCode: 'AB23CD',
    vipExpireAt: null,
    isVip: false,
    hasInviter: false,
    inviteeCount: 2,
    inviteRewardTotal: 66,
  );

  List<CoinPackage> packages = const [
    CoinPackage(
      id: 'p100',
      name: '100 金币',
      priceCents: 1000,
      coins: 100,
      enabled: true,
      sort: 10,
    ),
    CoinPackage(
      id: 'p330',
      name: '330 金币',
      priceCents: 3000,
      coins: 330,
      enabled: true,
      sort: 20,
    ),
  ];

  List<VipPlan> plans = const [
    VipPlan(
      id: 'v30',
      name: '30 天会员',
      days: 30,
      coinCost: 150,
      enabled: true,
      sort: 20,
    ),
    VipPlan(
      id: 'v365',
      name: '365 天会员',
      days: 365,
      coinCost: 1400,
      enabled: true,
      sort: 40,
    ),
  ];

  MembershipSettings settings = const MembershipSettings(
    inviteRewardRate: 0.2,
    inviteRewardCap: 500,
  );

  List<CoinLedgerEntry> ledger = [];
  List<InviteeRecord> invitees = [];

  /// 设置后，对应调用抛出该异常一次。
  Object? nextLedgerError;
  Object? nextInviteesError;
  Object? nextCatalogError;

  final List<String> exchangedPlanIds = [];
  final List<DateTime?> ledgerBefores = [];

  @override
  Future<CoinWallet> getMyWallet() async => wallet;

  @override
  Future<List<CoinPackage>> listPackages() async {
    _throwOnce(() => nextCatalogError, () => nextCatalogError = null);
    return packages;
  }

  @override
  Future<List<VipPlan>> listPlans() async => plans;

  @override
  Future<MembershipSettings> getSettings() async => settings;

  @override
  Future<List<CoinLedgerEntry>> listMyLedger({
    DateTime? before,
    int limit = 20,
  }) async {
    ledgerBefores.add(before);
    _throwOnce(() => nextLedgerError, () => nextLedgerError = null);
    return ledger
        .where(
          (e) => before == null || (e.createdAt?.isBefore(before) ?? false),
        )
        .take(limit)
        .toList();
  }

  @override
  Future<List<InviteeRecord>> listMyInvitees({
    int limit = 20,
    int offset = 0,
  }) async {
    _throwOnce(() => nextInviteesError, () => nextInviteesError = null);
    return invitees.skip(offset).take(limit).toList();
  }

  @override
  Future<VipExchangeResult> exchangeVip(String planId) async {
    exchangedPlanIds.add(planId);
    final plan = plans.firstWhere((p) => p.id == planId);
    if (wallet.coinBalance < plan.coinCost) {
      throw CoinException.fromCode('insufficient_balance');
    }
    final expire = DateTime.utc(2026, 12, 31);
    wallet = CoinWallet(
      coinBalance: wallet.coinBalance - plan.coinCost,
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
  Future<bool> checkInviteCode(String code) async => code == wallet.inviteCode;

  void _throwOnce(Object? Function() read, void Function() reset) {
    final error = read();
    if (error != null) {
      reset();
      throw error;
    }
  }
}
