import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
// 沿用 DioHttpClient 的传递依赖，只识别其包装的网络异常，不新增依赖。
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zhenhe/app/data/coin/coin_models.dart';
import 'package:zhenhe/app_session.dart';

abstract class CoinApi {
  Future<CoinWallet> getMyWallet();
  Future<List<CoinPackage>> listPackages();
  Future<List<VipPlan>> listPlans();
  Future<MembershipSettings> getSettings();
  Future<List<CoinLedgerEntry>> listMyLedger({
    DateTime? before,
    int limit = 20,
  });
  Future<List<InviteeRecord>> listMyInvitees({int limit = 20, int offset = 0});
  Future<VipExchangeResult> exchangeVip(String planId);
  Future<bool> checkInviteCode(String code);
}

class SupabaseCoinApi implements CoinApi {
  static const _requestTimeout = Duration(seconds: 10);

  SupabaseClient get _client => app.supabase.client;

  static Object mapError(Object error) {
    if (error is CoinException) return error;
    if (error is PostgrestException) {
      return CoinException.fromCode(error.message);
    }
    if (error is TimeoutException ||
        error is IOException ||
        error is http.ClientException ||
        error is DioException) {
      return CoinException.fromCode('network_error');
    }
    if (error is AuthException) {
      return CoinException.fromCode('not_authenticated');
    }
    return CoinException.fromCode('unknown');
  }

  Future<T> _request<T>(
    Future<T> Function() action, {
    bool anonymous = false,
  }) async {
    try {
      if (!anonymous && _client.auth.currentUser == null) {
        throw CoinException.fromCode('not_authenticated');
      }
      return await action().timeout(_requestTimeout);
    } catch (error) {
      // 不输出响应、用户资料或异常正文。
      logger.w('金币接口请求失败: ${error.runtimeType}');
      throw mapError(error);
    }
  }

  Map<String, dynamic> _row(dynamic response) {
    final dynamic row = response is List && response.length == 1
        ? response.single
        : response;
    if (row is! Map) throw const FormatException('金币接口返回格式错误');
    return Map<String, dynamic>.from(row);
  }

  @override
  Future<CoinWallet> getMyWallet() => _request(
    () async => CoinWallet.fromJson(_row(await _client.rpc('get_my_wallet'))),
  );

  @override
  Future<List<CoinPackage>> listPackages() => _request(() async {
    final rows = await _client.from('coin_packages').select().order('sort');
    return rows.map(CoinPackage.fromJson).toList();
  });

  @override
  Future<List<VipPlan>> listPlans() => _request(() async {
    final rows = await _client.from('vip_plans').select().order('sort');
    return rows.map(VipPlan.fromJson).toList();
  });

  @override
  Future<MembershipSettings> getSettings() => _request(
    () async => MembershipSettings.fromJson(
      await _client.from('membership_settings').select().eq('id', 1).single(),
    ),
  );

  @override
  Future<List<CoinLedgerEntry>> listMyLedger({
    DateTime? before,
    int limit = 20,
  }) => _request(() async {
    final rows = await _client.rpc(
      'list_my_coin_ledger',
      params: {'p_before': before?.toUtc().toIso8601String(), 'p_limit': limit},
    );
    return (rows as List)
        .map((row) => CoinLedgerEntry.fromJson(_row(row)))
        .toList();
  });

  @override
  Future<List<InviteeRecord>> listMyInvitees({
    int limit = 20,
    int offset = 0,
  }) => _request(() async {
    final rows = await _client.rpc(
      'list_my_invitees',
      params: {'p_limit': limit, 'p_offset': offset},
    );
    return (rows as List)
        .map((row) => InviteeRecord.fromJson(_row(row)))
        .toList();
  });

  @override
  Future<VipExchangeResult> exchangeVip(String planId) => _request(
    () async => VipExchangeResult.fromJson(
      _row(await _client.rpc('exchange_vip', params: {'p_plan_id': planId})),
    ),
  );

  @override
  Future<bool> checkInviteCode(String code) => _request(
    () async =>
        await _client.rpc('check_invite_code', params: {'p_code': code})
            as bool,
    anonymous: true,
  );
}
