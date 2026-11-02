import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zhenhe/app/data/coin/coin_admin_models.dart';
import 'package:zhenhe/app/data/coin/coin_models.dart';
import 'package:zhenhe/app_session.dart';

import 'coin_api.dart';

abstract class CoinAdminApi {
  Future<AdminUserWallet> getUserWallet(String email);
  Future<AdminRechargeResult> recharge(
    String email,
    String packageId,
    String? note,
  );
  Future<AdminAdjustResult> adjustCoins(String email, int delta, String note);
  Future<List<AdminLedgerEntry>> listLedger({
    String? email,
    DateTime? before,
    int limit = 50,
  });
  Future<List<AdminRechargeRecord>> listRecharges({
    String? email,
    int limit = 50,
  });
  Future<List<CoinPackage>> listAllPackages();
  Future<void> savePackage(CoinPackage package);
  Future<void> deletePackage(String id);
  Future<List<VipPlan>> listAllPlans();
  Future<void> savePlan(VipPlan plan);
  Future<void> deletePlan(String id);
  Future<MembershipSettings> getSettings();
  Future<void> updateSettings(double rate, int cap);
}

class SupabaseCoinAdminApi implements CoinAdminApi {
  SupabaseClient get _client => app.supabase.client;

  Future<T> _request<T>(Future<T> Function() action) async {
    try {
      if (_client.auth.currentUser == null) {
        throw CoinException.fromCode('not_authenticated');
      }
      // 写操作不自动重试，也不设置会提前结束等待的本地超时。
      return await action();
    } catch (error) {
      throw SupabaseCoinApi.mapError(error);
    }
  }

  Map<String, dynamic> _row(dynamic response) {
    final dynamic row = response is List && response.length == 1
        ? response.single
        : response;
    if (row is! Map) throw const FormatException('管理接口返回格式错误');
    return Map<String, dynamic>.from(row);
  }

  @override
  Future<AdminUserWallet> getUserWallet(String email) => _request(
    () async => AdminUserWallet.fromJson(
      _row(
        await _client.rpc('admin_get_user_wallet', params: {'p_email': email}),
      ),
    ),
  );

  @override
  Future<AdminRechargeResult> recharge(
    String email,
    String packageId,
    String? note,
  ) => _request(
    () async => AdminRechargeResult.fromJson(
      _row(
        await _client.rpc(
          'admin_recharge',
          params: {'p_email': email, 'p_package_id': packageId, 'p_note': note},
        ),
      ),
    ),
  );

  @override
  Future<AdminAdjustResult> adjustCoins(String email, int delta, String note) =>
      _request(
        () async => AdminAdjustResult.fromJson(
          _row(
            await _client.rpc(
              'admin_adjust_coins',
              params: {'p_email': email, 'p_delta': delta, 'p_note': note},
            ),
          ),
        ),
      );

  @override
  Future<List<AdminLedgerEntry>> listLedger({
    String? email,
    DateTime? before,
    int limit = 50,
  }) => _request(() async {
    final rows = await _client.rpc(
      'admin_list_ledger',
      params: {
        'p_email': email,
        'p_before': before?.toUtc().toIso8601String(),
        'p_limit': limit,
      },
    );
    return (rows as List)
        .map((row) => AdminLedgerEntry.fromJson(_row(row)))
        .toList();
  });

  @override
  Future<List<AdminRechargeRecord>> listRecharges({
    String? email,
    int limit = 50,
  }) => _request(() async {
    final rows = await _client.rpc(
      'admin_list_recharges',
      params: {'p_email': email, 'p_limit': limit},
    );
    return (rows as List)
        .map((row) => AdminRechargeRecord.fromJson(_row(row)))
        .toList();
  });

  @override
  Future<List<CoinPackage>> listAllPackages() => _request(() async {
    final rows = await _client
        .from('coin_packages')
        .select()
        .order('sort')
        .order('id');
    return rows.map(CoinPackage.fromJson).toList();
  });

  @override
  Future<List<VipPlan>> listAllPlans() => _request(() async {
    final rows = await _client
        .from('vip_plans')
        .select()
        .order('sort')
        .order('id');
    return rows.map(VipPlan.fromJson).toList();
  });

  Future<void> _save(String table, Map<String, dynamic> data) =>
      _request(() async {
        final id = data.remove('id') as String;
        if (id.isEmpty) {
          await _client.from(table).insert(data).select('id').single();
        } else {
          // 要求返回实际写入的行，避免 RLS 过滤后误报保存成功。
          await _client
              .from(table)
              .update(data)
              .eq('id', id)
              .select('id')
              .single();
        }
      });

  Future<void> _delete(String table, String id) => _request(() async {
    await _client.from(table).delete().eq('id', id).select('id').single();
  });

  @override
  Future<void> savePackage(CoinPackage package) =>
      _save('coin_packages', package.toJson());
  @override
  Future<void> deletePackage(String id) => _delete('coin_packages', id);
  @override
  Future<void> savePlan(VipPlan plan) => _save('vip_plans', plan.toJson());
  @override
  Future<void> deletePlan(String id) => _delete('vip_plans', id);

  @override
  Future<MembershipSettings> getSettings() => _request(
    () async => MembershipSettings.fromJson(
      await _client.from('membership_settings').select().eq('id', 1).single(),
    ),
  );

  @override
  Future<void> updateSettings(double rate, int cap) => _request(() async {
    await _client
        .from('membership_settings')
        .update({'invite_reward_rate': rate, 'invite_reward_cap': cap})
        .eq('id', 1)
        .select('id')
        .single();
  });
}
