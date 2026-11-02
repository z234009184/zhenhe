import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/data/coin/coin_models.dart';

/// 任务 2.1 验收：金币相关模型按服务端函数返回的 snake_case 字段解析。
void main() {
  test('CoinWallet 解析 get_my_wallet 返回行', () {
    final wallet = CoinWallet.fromJson({
      'coin_balance': 660,
      'invite_code': 'AB23CD',
      'vip_expire_at': '2026-12-01T08:00:00+00:00',
      'is_vip': true,
      'has_inviter': true,
      'invitee_count': 4,
      'invite_reward_total': 96,
    });
    expect(wallet.coinBalance, 660);
    expect(wallet.inviteCode, 'AB23CD');
    expect(wallet.vipExpireAt, DateTime.utc(2026, 12, 1, 8));
    expect(wallet.isVip, isTrue);
    expect(wallet.hasInviter, isTrue);
    expect(wallet.inviteeCount, 4);
    expect(wallet.inviteRewardTotal, 96);
  });

  test('CoinWallet 容忍空值与字符串数字', () {
    final wallet = CoinWallet.fromJson({
      'coin_balance': '0',
      'invite_code': 'AB23CD',
      'vip_expire_at': null,
      'is_vip': false,
      'has_inviter': false,
      'invitee_count': null,
      'invite_reward_total': null,
    });
    expect(wallet.coinBalance, 0);
    expect(wallet.vipExpireAt, isNull);
    expect(wallet.inviteeCount, 0);
    expect(wallet.inviteRewardTotal, 0);
  });

  test('CoinPackage 往返与价格文案', () {
    final json = {
      'id': 'p1',
      'name': '330 金币',
      'price_cents': 3000,
      'coins': 330,
      'enabled': true,
      'sort': 20,
    };
    final pkg = CoinPackage.fromJson(json);
    expect(pkg.priceCents, 3000);
    expect(pkg.coins, 330);
    expect(pkg.priceText, '¥30');
    expect(
      CoinPackage.fromJson({...json, 'price_cents': 680}).priceText,
      '¥6.8',
    );
    expect(pkg.toJson(), json);
  });

  test('VipPlan 往返', () {
    final json = {
      'id': 'v1',
      'name': '30 天会员',
      'days': 30,
      'coin_cost': 150,
      'enabled': true,
      'sort': 20,
    };
    final plan = VipPlan.fromJson(json);
    expect(plan.days, 30);
    expect(plan.coinCost, 150);
    expect(plan.toJson(), json);
  });

  test('CoinLedgerEntry 解析类型与未知类型', () {
    final entry = CoinLedgerEntry.fromJson({
      'id': 'l1',
      'delta': -150,
      'balance_after': 510,
      'kind': 'vip_exchange',
      'note': '30 天会员',
      'created_at': '2026-11-02T08:00:00+00:00',
    });
    expect(entry.kind, CoinLedgerKind.vipExchange);
    expect(entry.kind.label, '兑换会员');
    expect(entry.delta, -150);
    expect(entry.balanceAfter, 510);
    expect(entry.createdAt, DateTime.utc(2026, 11, 2, 8));
    expect(
      CoinLedgerEntry.fromJson({
        'id': 'l2',
        'delta': 1,
        'balance_after': 1,
        'kind': 'something_new',
        'created_at': '2026-11-02T08:00:00+00:00',
      }).kind,
      CoinLedgerKind.unknown,
    );
    expect(CoinLedgerKind.recharge.label, '充值');
    expect(CoinLedgerKind.inviteReward.label, '邀请奖励');
    expect(CoinLedgerKind.adminAdjust.label, '系统调整');
  });

  test('InviteeRecord 与 MembershipSettings', () {
    final invitee = InviteeRecord.fromJson({
      'masked_email': 'b***@qq.com',
      'registered_at': '2026-11-01T00:00:00+00:00',
      'has_recharged': true,
      'reward_coins': 66,
    });
    expect(invitee.maskedEmail, 'b***@qq.com');
    expect(invitee.hasRecharged, isTrue);
    expect(invitee.rewardCoins, 66);

    final settings = MembershipSettings.fromJson({
      'invite_reward_rate': '0.2000',
      'invite_reward_cap': 500,
    });
    expect(settings.inviteRewardRate, closeTo(0.2, 1e-9));
    expect(settings.inviteRewardCap, 500);
    expect(settings.ratePercentText, '20%');
    expect(
      MembershipSettings.fromJson({
        'invite_reward_rate': 0.125,
        'invite_reward_cap': 0,
      }).ratePercentText,
      '12.5%',
    );
  });

  test('CoinException 按服务端错误码给出中文提示', () {
    expect(CoinException.fromCode('insufficient_balance').message, '金币不足');
    expect(CoinException.fromCode('invalid_plan').message, '该套餐已下架');
    expect(CoinException.fromCode('invalid_package').message, '该充值套餐已下架');
    expect(CoinException.fromCode('not_authenticated').message, '请先登录');
    expect(CoinException.fromCode('permission_denied').message, '没有操作权限');
    expect(CoinException.fromCode('user_not_found').message, '用户不存在');
    expect(CoinException.fromCode('note_required').message, '请填写备注');
    expect(CoinException.fromCode('invalid_amount').message, '数量无效');
    final unknown = CoinException.fromCode('boom');
    expect(unknown.code, 'boom');
    expect(unknown.message, '操作失败，请稍后重试');
  });
}
