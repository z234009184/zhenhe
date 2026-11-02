import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/data/coin/coin_admin_models.dart';
import 'package:zhenhe/app/data/coin/coin_models.dart';
import 'package:zhenhe/app/modules/vip_admin/controllers/vip_admin_controller.dart';
import 'package:zhenhe/app/services/coin_admin_api.dart';

/// 任务 6.1、6.2 验收：管理后台改为金币入账、调整、流水与参数 / 套餐管理。
class _FakeAdminApi implements CoinAdminApi {
  final calls = <String>[];
  Object? nextError;
  AdminRechargeResult rechargeResult = const AdminRechargeResult(
    userId: 'u-bob',
    coinBalance: 330,
    isFirst: true,
    inviterReward: 66,
  );
  int balance = 330;
  CoinPackage? savedPackage;
  VipPlan? savedPlan;
  (double, int)? savedSettings;

  void _maybeThrow() {
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
  }

  @override
  Future<AdminUserWallet> getUserWallet(String email) async {
    calls.add('wallet:$email');
    _maybeThrow();
    return AdminUserWallet(
      userId: 'u-bob',
      email: email,
      username: 'bob',
      coinBalance: balance,
      inviteCode: 'AB23CD',
      vipExpireAt: null,
      isVip: false,
      inviterEmail: 'alice@test.local',
      inviteeCount: 0,
      rechargeCount: 1,
      rechargeTotalCents: 3000,
    );
  }

  @override
  Future<AdminRechargeResult> recharge(
    String email,
    String packageId,
    String? note,
  ) async {
    calls.add('recharge:$email:$packageId:${note ?? ''}');
    _maybeThrow();
    return rechargeResult;
  }

  @override
  Future<AdminAdjustResult> adjustCoins(
    String email,
    int delta,
    String note,
  ) async {
    calls.add('adjust:$email:$delta:$note');
    _maybeThrow();
    balance += delta;
    return AdminAdjustResult(userId: 'u-bob', coinBalance: balance);
  }

  @override
  Future<List<AdminLedgerEntry>> listLedger({
    String? email,
    DateTime? before,
    int limit = 50,
  }) async {
    calls.add('ledger:${email ?? '*'}');
    return const [];
  }

  @override
  Future<List<AdminRechargeRecord>> listRecharges({
    String? email,
    int limit = 50,
  }) async {
    calls.add('recharges:${email ?? '*'}');
    return const [];
  }

  @override
  Future<List<CoinPackage>> listAllPackages() async => const [];

  @override
  Future<void> savePackage(CoinPackage package) async {
    calls.add('savePackage');
    savedPackage = package;
  }

  @override
  Future<void> deletePackage(String id) async => calls.add('deletePackage:$id');

  @override
  Future<List<VipPlan>> listAllPlans() async => const [];

  @override
  Future<void> savePlan(VipPlan plan) async {
    calls.add('savePlan');
    savedPlan = plan;
  }

  @override
  Future<void> deletePlan(String id) async => calls.add('deletePlan:$id');

  @override
  Future<MembershipSettings> getSettings() async =>
      const MembershipSettings(inviteRewardRate: 0.2, inviteRewardCap: 500);

  @override
  Future<void> updateSettings(double rate, int cap) async {
    calls.add('settings');
    savedSettings = (rate, cap);
  }
}

void main() {
  late _FakeAdminApi api;
  late List<String> messages;
  late VipAdminController c;

  const pkg330 = CoinPackage(
    id: 'p330',
    name: '330 金币',
    priceCents: 3000,
    coins: 330,
    enabled: true,
    sort: 20,
  );

  setUp(() {
    api = _FakeAdminApi();
    messages = [];
    c = VipAdminController(
      allowedAdminOverride: true,
      messagePresenter: messages.add,
      rpcCaller: (_, __) async => null,
      coinAdminApi: api,
    );
  });

  tearDown(() => c.onClose());

  test('查询用户：从备注中提取邮箱', () async {
    c.emailController.text = '微信备注 bob@test.local 已付款';
    await c.queryUser();
    expect(api.calls.first, 'wallet:bob@test.local');
    expect(c.userWallet.value?.coinBalance, 330);
    expect(c.userWallet.value?.inviterEmail, 'alice@test.local');
  });

  test('查询不存在的用户：提示且清空结果', () async {
    c.emailController.text = 'nobody@test.local';
    api.nextError = CoinException.fromCode('user_not_found');
    await c.queryUser();
    expect(c.userWallet.value, isNull);
    expect(messages.last, '用户不存在');
  });

  test('首充入账：提示金币与邀请奖励，并刷新用户', () async {
    c.emailController.text = 'bob@test.local';
    await c.queryUser();
    final ok = await c.recharge(pkg330, '微信 30 元');
    expect(ok, isTrue);
    expect(api.calls, contains('recharge:bob@test.local:p330:微信 30 元'));
    expect(messages.last, '入账成功：+330 金币（首充），邀请人获得 66 金币');
    expect(api.calls.where((e) => e.startsWith('wallet:')).length, 2);
  });

  test('非首充入账提示', () async {
    api.rechargeResult = const AdminRechargeResult(
      userId: 'u-bob',
      coinBalance: 660,
      isFirst: false,
      inviterReward: 0,
    );
    c.emailController.text = 'bob@test.local';
    await c.queryUser();
    await c.recharge(pkg330, '');
    expect(messages.last, '入账成功：+330 金币');
  });

  test('未查询用户时不能入账或调整', () async {
    expect(await c.recharge(pkg330, ''), isFalse);
    expect(await c.adjustCoins('100', '补偿'), isFalse);
    expect(messages.last, '请先查询用户');
    expect(api.calls, isEmpty);
  });

  test('调整金币：校验备注与数量', () async {
    c.emailController.text = 'bob@test.local';
    await c.queryUser();
    api.calls.clear();

    expect(await c.adjustCoins('50', '  '), isFalse);
    expect(messages.last, '请填写备注');
    expect(await c.adjustCoins('0', '补偿'), isFalse);
    expect(messages.last, '请输入非 0 的整数');
    expect(await c.adjustCoins('abc', '补偿'), isFalse);
    expect(messages.last, '请输入非 0 的整数');
    expect(api.calls, isEmpty);

    expect(await c.adjustCoins('-50', '退款'), isTrue);
    expect(api.calls.first, 'adjust:bob@test.local:-50:退款');
    expect(messages.last, '已调整 -50 金币，当前余额 280');
  });

  test('调整失败时显示服务端提示', () async {
    c.emailController.text = 'bob@test.local';
    await c.queryUser();
    api.nextError = CoinException.fromCode('insufficient_balance');
    expect(await c.adjustCoins('-99999', '扣减'), isFalse);
    expect(messages.last, '金币不足');
  });

  test('邀请参数：校验范围后按小数保存', () async {
    expect(await c.saveSettings('150', '500'), isFalse);
    expect(messages.last, '奖励比例需在 0–100 之间');
    expect(await c.saveSettings('20', '-1'), isFalse);
    expect(messages.last, '奖励上限需为不小于 0 的整数');
    expect(await c.saveSettings('', '500'), isFalse);
    expect(api.savedSettings, isNull);

    expect(await c.saveSettings('25', '300'), isTrue);
    expect(api.savedSettings!.$1, closeTo(0.25, 1e-9));
    expect(api.savedSettings!.$2, 300);
    expect(messages.last, '已保存邀请参数');
  });

  test('充值套餐：价格以元录入、以分保存，并校验', () async {
    expect(
      await c.savePackage(
        name: '330 金币',
        priceYuanText: '0',
        coinsText: '330',
        enabled: true,
        sortText: '20',
      ),
      isFalse,
    );
    expect(messages.last, '价格需大于 0');
    expect(
      await c.savePackage(
        name: ' ',
        priceYuanText: '30',
        coinsText: '330',
        enabled: true,
        sortText: '20',
      ),
      isFalse,
    );
    expect(messages.last, '请填写名称');
    expect(
      await c.savePackage(
        name: '330 金币',
        priceYuanText: '30',
        coinsText: '0',
        enabled: true,
        sortText: '20',
      ),
      isFalse,
    );
    expect(messages.last, '金币数需大于 0');

    expect(
      await c.savePackage(
        name: '330 金币',
        priceYuanText: '6.8',
        coinsText: '80',
        enabled: false,
        sortText: '',
      ),
      isTrue,
    );
    expect(api.savedPackage!.priceCents, 680);
    expect(api.savedPackage!.coins, 80);
    expect(api.savedPackage!.enabled, isFalse);
    expect(api.savedPackage!.sort, 0);
    expect(api.savedPackage!.id, isEmpty);
  });

  test('会员套餐：校验天数与金币', () async {
    expect(
      await c.savePlan(
        name: '30 天会员',
        daysText: '0',
        costText: '150',
        enabled: true,
        sortText: '20',
      ),
      isFalse,
    );
    expect(messages.last, '天数需大于 0');
    expect(
      await c.savePlan(
        name: '30 天会员',
        daysText: '30',
        costText: '-1',
        enabled: true,
        sortText: '20',
      ),
      isFalse,
    );
    expect(messages.last, '所需金币需大于 0');
    expect(
      await c.savePlan(
        id: 'v30',
        name: '30 天会员',
        daysText: '30',
        costText: '150',
        enabled: true,
        sortText: '20',
      ),
      isTrue,
    );
    expect(api.savedPlan!.id, 'v30');
    expect(api.savedPlan!.days, 30);
    expect(api.savedPlan!.coinCost, 150);
  });

  test('管理后台不再引用旧的加减会员时长接口与操作日志', () {
    final files = Directory('lib/app/modules/vip_admin')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    for (final file in files) {
      final source = file.readAsStringSync();
      for (final token in [
        'admin_extend_',
        'admin_reduce_',
        'admin_cancel_vip',
        'admin_get_vip_user_by_email',
        'admin_list_vip_logs',
        'VipAdminLogEntry',
      ]) {
        expect(
          source.contains(token),
          isFalse,
          reason: '${file.path} 仍包含 $token',
        );
      }
    }
  });
}
