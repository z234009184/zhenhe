// 金币接口模型独立维护，不依赖生成映射。
int _integer(Object? value) =>
    value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? 0;
double _decimal(Object? value) => value is num
    ? value.toDouble()
    : double.tryParse(value?.toString() ?? '') ?? 0;
bool _boolean(Object? value) => value == true || value == 'true' || value == 1;
DateTime? _date(Object? value) => DateTime.tryParse(value?.toString() ?? '');
String _trimDecimal(String value) => value.contains('.')
    ? value.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '')
    : value;

enum CoinLedgerKind {
  recharge('recharge', '充值'),
  inviteReward('invite_reward', '邀请奖励'),
  vipExchange('vip_exchange', '兑换会员'),
  adminAdjust('admin_adjust', '系统调整'),
  unknown('unknown', '其他');

  const CoinLedgerKind(this.code, this.label);
  final String code;
  final String label;
  static CoinLedgerKind fromCode(Object? code) =>
      values.firstWhere((kind) => kind.code == code, orElse: () => unknown);
}

class CoinWallet {
  const CoinWallet({
    required this.coinBalance,
    required this.inviteCode,
    required this.vipExpireAt,
    required this.isVip,
    required this.hasInviter,
    required this.inviteeCount,
    required this.inviteRewardTotal,
  });

  final int coinBalance;
  final String inviteCode;
  final DateTime? vipExpireAt;
  final bool isVip;
  final bool hasInviter;
  final int inviteeCount;
  final int inviteRewardTotal;

  factory CoinWallet.fromJson(Map<String, dynamic> json) => CoinWallet(
    coinBalance: _integer(json['coin_balance']),
    inviteCode: json['invite_code']?.toString() ?? '',
    vipExpireAt: _date(json['vip_expire_at']),
    isVip: _boolean(json['is_vip']),
    hasInviter: _boolean(json['has_inviter']),
    inviteeCount: _integer(json['invitee_count']),
    inviteRewardTotal: _integer(json['invite_reward_total']),
  );

  Map<String, dynamic> toJson() => {
    'coin_balance': coinBalance,
    'invite_code': inviteCode,
    'vip_expire_at': vipExpireAt?.toUtc().toIso8601String(),
    'is_vip': isVip,
    'has_inviter': hasInviter,
    'invitee_count': inviteeCount,
    'invite_reward_total': inviteRewardTotal,
  };
}

class CoinPackage {
  const CoinPackage({
    required this.id,
    required this.name,
    required this.priceCents,
    required this.coins,
    required this.enabled,
    required this.sort,
  });

  final String id;
  final String name;
  final int priceCents;
  final int coins;
  final bool enabled;
  final int sort;

  factory CoinPackage.fromJson(Map<String, dynamic> json) => CoinPackage(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    priceCents: _integer(json['price_cents']),
    coins: _integer(json['coins']),
    enabled: _boolean(json['enabled']),
    sort: _integer(json['sort']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'price_cents': priceCents,
    'coins': coins,
    'enabled': enabled,
    'sort': sort,
  };

  String get priceText =>
      '¥${_trimDecimal((priceCents / 100).toStringAsFixed(2))}';
}

class VipPlan {
  const VipPlan({
    required this.id,
    required this.name,
    required this.days,
    required this.coinCost,
    required this.enabled,
    required this.sort,
  });

  final String id;
  final String name;
  final int days;
  final int coinCost;
  final bool enabled;
  final int sort;

  factory VipPlan.fromJson(Map<String, dynamic> json) => VipPlan(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    days: _integer(json['days']),
    coinCost: _integer(json['coin_cost']),
    enabled: _boolean(json['enabled']),
    sort: _integer(json['sort']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'days': days,
    'coin_cost': coinCost,
    'enabled': enabled,
    'sort': sort,
  };
}

class CoinLedgerEntry {
  const CoinLedgerEntry({
    required this.id,
    required this.delta,
    required this.balanceAfter,
    required this.kind,
    required this.note,
    required this.createdAt,
  });

  final String id;
  final int delta;
  final int balanceAfter;
  final CoinLedgerKind kind;
  final String note;
  final DateTime? createdAt;

  factory CoinLedgerEntry.fromJson(Map<String, dynamic> json) =>
      CoinLedgerEntry(
        id: json['id']?.toString() ?? '',
        delta: _integer(json['delta']),
        balanceAfter: _integer(json['balance_after']),
        kind: CoinLedgerKind.fromCode(json['kind']),
        note: json['note']?.toString() ?? '',
        createdAt: _date(json['created_at']),
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'delta': delta,
    'balance_after': balanceAfter,
    'kind': kind.code,
    'note': note,
    'created_at': createdAt?.toUtc().toIso8601String(),
  };
}

class InviteeRecord {
  const InviteeRecord({
    required this.maskedEmail,
    required this.registeredAt,
    required this.hasRecharged,
    required this.rewardCoins,
  });

  final String maskedEmail;
  final DateTime? registeredAt;
  final bool hasRecharged;
  final int rewardCoins;

  factory InviteeRecord.fromJson(Map<String, dynamic> json) => InviteeRecord(
    maskedEmail: json['masked_email']?.toString() ?? '',
    registeredAt: _date(json['registered_at']),
    hasRecharged: _boolean(json['has_recharged']),
    rewardCoins: _integer(json['reward_coins']),
  );

  Map<String, dynamic> toJson() => {
    'masked_email': maskedEmail,
    'registered_at': registeredAt?.toUtc().toIso8601String(),
    'has_recharged': hasRecharged,
    'reward_coins': rewardCoins,
  };
}

class MembershipSettings {
  const MembershipSettings({
    required this.inviteRewardRate,
    required this.inviteRewardCap,
  });

  final double inviteRewardRate;
  final int inviteRewardCap;

  factory MembershipSettings.fromJson(Map<String, dynamic> json) =>
      MembershipSettings(
        inviteRewardRate: _decimal(json['invite_reward_rate']),
        inviteRewardCap: _integer(json['invite_reward_cap']),
      );

  Map<String, dynamic> toJson() => {
    'invite_reward_rate': inviteRewardRate,
    'invite_reward_cap': inviteRewardCap,
  };

  String get ratePercentText =>
      '${_trimDecimal((inviteRewardRate * 100).toStringAsFixed(2))}%';
}

class VipExchangeResult {
  const VipExchangeResult({
    required this.coinBalance,
    required this.vipExpireAt,
  });

  final int coinBalance;
  final DateTime? vipExpireAt;

  factory VipExchangeResult.fromJson(Map<String, dynamic> json) =>
      VipExchangeResult(
        coinBalance: _integer(json['coin_balance']),
        vipExpireAt: _date(json['vip_expire_at']),
      );

  Map<String, dynamic> toJson() => {
    'coin_balance': coinBalance,
    'vip_expire_at': vipExpireAt?.toUtc().toIso8601String(),
  };
}

class CoinException implements Exception {
  const CoinException(this.code, this.message);

  final String code;
  final String message;

  factory CoinException.fromCode(String code) =>
      CoinException(code, switch (code) {
        'insufficient_balance' => '金币不足',
        'invalid_plan' => '该套餐已下架',
        'invalid_package' => '该充值套餐已下架',
        'not_authenticated' => '请先登录',
        'permission_denied' => '没有操作权限',
        'user_not_found' => '用户不存在',
        'note_required' => '请填写备注',
        'invalid_amount' => '数量无效',
        'network_error' => '网络异常，请稍后重试',
        _ => '操作失败，请稍后重试',
      });

  @override
  String toString() => message;
}
