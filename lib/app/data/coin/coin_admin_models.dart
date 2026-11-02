import 'coin_models.dart';

int _integer(Object? value) =>
    value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? 0;
bool _boolean(Object? value) => value == true || value == 'true' || value == 1;
String _text(Object? value) => value?.toString() ?? '';
DateTime? _date(Object? value) => DateTime.tryParse(_text(value));

class AdminUserWallet {
  const AdminUserWallet({
    required this.userId,
    required this.email,
    required this.username,
    required this.coinBalance,
    required this.inviteCode,
    required this.vipExpireAt,
    required this.isVip,
    required this.inviterEmail,
    required this.inviteeCount,
    required this.rechargeCount,
    required this.rechargeTotalCents,
  });

  final String userId;
  final String email;
  final String username;
  final int coinBalance;
  final String inviteCode;
  final DateTime? vipExpireAt;
  final bool isVip;
  final String? inviterEmail;
  final int inviteeCount;
  final int rechargeCount;
  final int rechargeTotalCents;

  factory AdminUserWallet.fromJson(Map<String, dynamic> json) =>
      AdminUserWallet(
        userId: _text(json['user_id']),
        email: _text(json['email']),
        username: _text(json['username']),
        coinBalance: _integer(json['coin_balance']),
        inviteCode: _text(json['invite_code']),
        vipExpireAt: _date(json['vip_expire_at']),
        isVip: _boolean(json['is_vip']),
        inviterEmail: json['inviter_email']?.toString(),
        inviteeCount: _integer(json['invitee_count']),
        rechargeCount: _integer(json['recharge_count']),
        rechargeTotalCents: _integer(json['recharge_total_cents']),
      );
}

class AdminRechargeResult {
  const AdminRechargeResult({
    required this.userId,
    required this.coinBalance,
    required this.isFirst,
    required this.inviterReward,
  });
  final String userId;
  final int coinBalance;
  final bool isFirst;
  final int inviterReward;

  factory AdminRechargeResult.fromJson(Map<String, dynamic> json) =>
      AdminRechargeResult(
        userId: _text(json['user_id']),
        coinBalance: _integer(json['coin_balance']),
        isFirst: _boolean(json['is_first']),
        inviterReward: _integer(json['inviter_reward']),
      );
}

class AdminAdjustResult {
  const AdminAdjustResult({required this.userId, required this.coinBalance});
  final String userId;
  final int coinBalance;

  factory AdminAdjustResult.fromJson(Map<String, dynamic> json) =>
      AdminAdjustResult(
        userId: _text(json['user_id']),
        coinBalance: _integer(json['coin_balance']),
      );
}

class AdminLedgerEntry {
  const AdminLedgerEntry({
    required this.id,
    required this.userId,
    required this.email,
    required this.delta,
    required this.balanceAfter,
    required this.kind,
    required this.note,
    required this.operatorEmail,
    required this.createdAt,
  });
  final String id;
  final String userId;
  final String email;
  final int delta;
  final int balanceAfter;
  final CoinLedgerKind kind;
  final String note;
  final String? operatorEmail;
  final DateTime? createdAt;

  factory AdminLedgerEntry.fromJson(Map<String, dynamic> json) =>
      AdminLedgerEntry(
        id: _text(json['id']),
        userId: _text(json['user_id']),
        email: _text(json['email']),
        delta: _integer(json['delta']),
        balanceAfter: _integer(json['balance_after']),
        kind: CoinLedgerKind.fromCode(json['kind']),
        note: _text(json['note']),
        operatorEmail: json['operator_email']?.toString(),
        createdAt: _date(json['created_at']),
      );
}

class AdminRechargeRecord {
  const AdminRechargeRecord({
    required this.id,
    required this.userId,
    required this.email,
    required this.packageName,
    required this.priceCents,
    required this.coins,
    required this.isFirst,
    required this.operatorEmail,
    required this.note,
    required this.createdAt,
  });
  final String id;
  final String userId;
  final String email;
  final String packageName;
  final int priceCents;
  final int coins;
  final bool isFirst;
  final String? operatorEmail;
  final String note;
  final DateTime? createdAt;

  factory AdminRechargeRecord.fromJson(Map<String, dynamic> json) =>
      AdminRechargeRecord(
        id: _text(json['id']),
        userId: _text(json['user_id']),
        email: _text(json['email']),
        packageName: _text(json['package_name']),
        priceCents: _integer(json['price_cents']),
        coins: _integer(json['coins']),
        isFirst: _boolean(json['is_first']),
        operatorEmail: json['operator_email']?.toString(),
        note: _text(json['note']),
        createdAt: _date(json['created_at']),
      );
}
