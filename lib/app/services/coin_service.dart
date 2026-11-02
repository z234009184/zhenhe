import 'dart:async';

import 'package:get/get.dart';
import 'package:zhenhe/app/data/coin/coin_models.dart';
import 'package:zhenhe/app/services/coin_api.dart';
import 'package:zhenhe/app/services/vip_service.dart';
import 'package:zhenhe/app_session.dart';

/// 钱包状态的唯一所有者；账号切换与销毁会使旧请求失效。
class CoinService extends GetxService {
  CoinService({CoinApi? api, Future<void> Function()? onVipChanged})
    : _api = api ?? SupabaseCoinApi(),
      _onVipChanged = onVipChanged ?? _refreshVip;

  final CoinApi _api;
  final Future<void> Function() _onVipChanged;
  final Rxn<CoinWallet> wallet = Rxn<CoinWallet>();
  final RxBool isLoading = false.obs;
  Future<void>? _refreshFuture;
  int _sessionGeneration = 0;
  int _refreshGeneration = 0;

  static Future<CoinService> register() async {
    final service = Get.isRegistered<CoinService>()
        ? Get.find<CoinService>()
        : Get.put(CoinService(), permanent: true);
    if (app.supabase.client.auth.currentUser != null) {
      unawaited(service.refresh());
    }
    return service;
  }

  static Future<void> _refreshVip() async {
    if (Get.isRegistered<VipService>()) {
      await Get.find<VipService>().refreshVipStatusIfNeeded(
        force: true,
        showPrompt: false,
      );
    }
  }

  Future<void> refresh() {
    if (isClosed) return Future<void>.value();
    final pending = _refreshFuture;
    if (pending != null) return pending;
    final generation = ++_refreshGeneration;
    isLoading.value = true;
    return _refreshFuture = _refresh(generation);
  }

  Future<void> _refresh(int generation) async {
    try {
      final result = await _api.getMyWallet();
      if (!isClosed && generation == _refreshGeneration) {
        wallet.value = result;
      }
    } catch (error) {
      if (!isClosed && generation == _refreshGeneration) {
        final mapped = SupabaseCoinApi.mapError(error);
        if (mapped is CoinException && mapped.code == 'not_authenticated') {
          clear();
        }
        logger.w('刷新金币钱包失败: ${error.runtimeType}');
      }
    } finally {
      if (!isClosed && generation == _refreshGeneration) {
        isLoading.value = false;
        _refreshFuture = null;
      }
    }
  }

  Future<VipExchangeResult> exchangeVip(VipPlan plan) async {
    if (isClosed) throw CoinException.fromCode('not_authenticated');
    final session = _sessionGeneration;
    final VipExchangeResult result;
    try {
      result = await _api.exchangeVip(plan.id);
    } catch (error) {
      throw SupabaseCoinApi.mapError(error);
    }
    if (isClosed || session != _sessionGeneration) return result;

    // 兑换前发出的读取可能仍返回旧余额，强制开启新的刷新批次。
    ++_refreshGeneration;
    _refreshFuture = null;
    await refresh();
    if (!isClosed && session == _sessionGeneration) {
      try {
        await _onVipChanged();
      } catch (error) {
        // 兑换已经提交，不把后续刷新失败伪装为兑换失败以免重复扣款。
        logger.w('兑换后刷新会员失败: ${error.runtimeType}');
      }
    }
    return result;
  }

  Future<List<CoinPackage>> loadPackages() => _api.listPackages();
  Future<MembershipSettings> loadSettings() => _api.getSettings();
  Future<List<VipPlan>> loadPlans() => _api.listPlans();
  Future<List<CoinLedgerEntry>> loadLedger({
    DateTime? before,
    int limit = 20,
  }) => _api.listMyLedger(before: before, limit: limit);
  Future<List<InviteeRecord>> loadInvitees({int limit = 20, int offset = 0}) =>
      _api.listMyInvitees(limit: limit, offset: offset);

  void clear() {
    ++_sessionGeneration;
    ++_refreshGeneration;
    _refreshFuture = null;
    wallet.value = null;
    isLoading.value = false;
  }

  @override
  void onClose() {
    clear();
    super.onClose();
  }
}
