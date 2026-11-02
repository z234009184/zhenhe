import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zhenhe/app/data/coin/coin_admin_models.dart';
import 'package:zhenhe/app/data/coin/coin_models.dart';
import 'package:zhenhe/app/design/components/zh_dialogs.dart';
import 'package:zhenhe/app/services/coin_admin_api.dart';
import 'package:zhenhe/app/services/coin_api.dart';
import 'package:zhenhe/app/services/vip_service.dart';
import 'package:zhenhe/app/utils/app_constants.dart';
import 'package:zhenhe/app_session.dart';

typedef VipAdminRpcCaller =
    Future<dynamic> Function(String functionName, Map<String, dynamic> params);
typedef VipAdminMessagePresenter = void Function(String message);

class VipAdminController extends GetxController {
  VipAdminController({
    VipAdminRpcCaller? rpcCaller,
    CoinAdminApi? coinAdminApi,
    VipAdminMessagePresenter? messagePresenter,
    bool? allowedAdminOverride,
  }) : _rpcCaller = rpcCaller ?? _callSupabaseRpc,
       _api = coinAdminApi ?? SupabaseCoinAdminApi(),
       _messagePresenter = messagePresenter ?? showZhToast,
       _allowedAdminOverride = allowedAdminOverride {
    emailController.addListener(_emailChanged);
  }

  static const adminEmail = AppConstants.vipAdminEmail;
  static const _pageSize = 50;
  static const _maxInt32 = 2147483647;
  static final _emailPattern = RegExp(
    r'[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}',
    caseSensitive: false,
  );
  static final _emailAllowedChar = RegExp(r'[A-Za-z0-9._%+\-@]');
  final VipAdminRpcCaller _rpcCaller;
  final CoinAdminApi _api;
  final VipAdminMessagePresenter _messagePresenter;
  final bool? _allowedAdminOverride;

  final emailController = TextEditingController();
  final historyEmailController = TextEditingController();
  final rateController = TextEditingController();
  final capController = TextEditingController();
  final userWallet = Rxn<AdminUserWallet>();
  final isLoading = false.obs;
  final isSubmitting = false.obs;
  final queryError = RxnString();
  final userRecharges = <AdminRechargeRecord>[].obs;
  final userRechargesLoading = false.obs;
  final userRechargesError = RxnString();
  final packages = <CoinPackage>[].obs;
  final plans = <VipPlan>[].obs;
  final settings = Rxn<MembershipSettings>();
  final catalogLoading = false.obs;
  final catalogSaving = false.obs;
  final catalogError = RxnString();
  final ledger = <AdminLedgerEntry>[].obs;
  final ledgerLoading = false.obs;
  final ledgerHasMore = false.obs;
  final ledgerError = RxnString();
  final recharges = <AdminRechargeRecord>[].obs;
  final rechargesLoading = false.obs;
  final rechargesError = RxnString();
  final isVipPublicControlLoading = false.obs;
  final isVipPublicControlSaving = false.obs;
  final vipPublicEnabled = false.obs;
  final vipPublicUpdatedAt = Rxn<DateTime>();
  final vipPublicUpdatedBy = RxnString();
  final vipPublicError = RxnString();

  bool _disposed = false;
  int _userGeneration = 0;
  int _ledgerGeneration = 0;
  int _rechargesGeneration = 0;
  String _inputEmail = '';
  String? _ledgerEmail;
  bool get _inactive => isClosed || _disposed;
  bool get isAllowedAdmin =>
      _allowedAdminOverride ??
      app.getCurrentUserEmail().toLowerCase() == adminEmail;
  String get normalizedEmail => sanitizeEmailInput(emailController.text);

  static Future<dynamic> _callSupabaseRpc(
    String name,
    Map<String, dynamic> params,
  ) => app.supabase.client.rpc(name, params: params);

  static String sanitizeEmailInput(String value) {
    final raw = value.trim();
    if (raw.isEmpty) return '';
    final match = _emailPattern.firstMatch(raw);
    if (match != null) return match.group(0)!.trim();
    return raw
        .split('')
        .where((char) => _emailAllowedChar.hasMatch(char))
        .join();
  }

  void setEmailInput(String value) {
    if (_inactive) return;
    final email = sanitizeEmailInput(value);
    emailController.value = TextEditingValue(
      text: email,
      selection: TextSelection.collapsed(offset: email.length),
    );
  }

  void sanitizeEmailField(String value) {
    if (sanitizeEmailInput(value) != value) setEmailInput(value);
  }

  void _emailChanged() {
    if (_inactive) return;
    final email = normalizedEmail.toLowerCase();
    if (email == _inputEmail) return;
    _inputEmail = email;
    ++_userGeneration;
    userWallet.value = null;
    userRecharges.clear();
    queryError.value = null;
    userRechargesError.value = null;
    isLoading.value = false;
    userRechargesLoading.value = false;
  }

  void _message(String message) {
    if (!_inactive) _messagePresenter(message);
  }

  String _error(Object error) =>
      (SupabaseCoinApi.mapError(error) as CoinException).message;

  bool _allowed() {
    if (_inactive) return false;
    if (!isAllowedAdmin) {
      _message('没有操作权限');
      return false;
    }
    return true;
  }

  @override
  void onInit() {
    super.onInit();
    if (!isAllowedAdmin) return;
    unawaited(loadVipPublicControl());
    unawaited(loadCatalog());
  }

  Future<void> queryUser() async {
    if (!_allowed() || isSubmitting.value) return;
    final email = normalizedEmail;
    if (email.isEmpty) {
      _message('请输入用户邮箱');
      return;
    }
    setEmailInput(email);
    await _query(email);
  }

  Future<bool> _query(String email) async {
    final generation = ++_userGeneration;
    isLoading.value = true;
    userWallet.value = null;
    userRecharges.clear();
    // 新查询接管加载状态，旧代次的记录回调不会再负责清理它。
    userRechargesLoading.value = false;
    userRechargesError.value = null;
    queryError.value = null;
    try {
      final wallet = await _api.getUserWallet(email);
      if (_inactive || generation != _userGeneration) return false;
      userWallet.value = wallet;
      await loadUserRecharges();
      return !_inactive && generation == _userGeneration;
    } catch (error) {
      if (!_inactive && generation == _userGeneration) {
        queryError.value = _error(error);
        _message(queryError.value!);
      }
      return false;
    } finally {
      if (!_inactive && generation == _userGeneration) isLoading.value = false;
    }
  }

  Future<void> loadUserRecharges() async {
    if (!_allowed() || userRechargesLoading.value) return;
    final wallet = userWallet.value;
    if (wallet == null) return;
    final generation = _userGeneration;
    userRechargesLoading.value = true;
    userRechargesError.value = null;
    try {
      final rows = await _api.listRecharges(email: wallet.email);
      if (_inactive || generation != _userGeneration) return;
      userRecharges.assignAll(rows);
    } catch (error) {
      if (!_inactive && generation == _userGeneration) {
        userRechargesError.value = _error(error);
      }
    } finally {
      if (!_inactive && generation == _userGeneration) {
        userRechargesLoading.value = false;
      }
    }
  }

  AdminUserWallet? _requireUser() {
    final wallet = userWallet.value;
    if (wallet == null ||
        wallet.email.toLowerCase() != normalizedEmail.toLowerCase()) {
      _message('请先查询用户');
      return null;
    }
    return wallet;
  }

  Future<bool> recharge(CoinPackage package, String note) async {
    if (!_allowed() || isSubmitting.value || isLoading.value) return false;
    final wallet = _requireUser();
    if (wallet == null) return false;
    if (!package.enabled || package.id.isEmpty) {
      _message('该充值套餐已下架');
      return false;
    }
    return _moneyOperation(wallet, () async {
      final result = await _api.recharge(
        wallet.email,
        package.id,
        note.trim().isEmpty ? null : note.trim(),
      );
      final firstText = !result.isFirst
          ? ''
          : result.inviterReward > 0
          ? '（首充），邀请人获得 ${result.inviterReward} 金币'
          : '（首充）';
      return '入账成功：+${package.coins} 金币$firstText';
    });
  }

  Future<bool> adjustCoins(String deltaText, String note) async {
    if (!_allowed() || isSubmitting.value || isLoading.value) return false;
    final wallet = _requireUser();
    if (wallet == null) return false;
    if (note.trim().isEmpty) {
      _message('请填写备注');
      return false;
    }
    final delta = _parseInteger(deltaText);
    if (delta == null || delta == 0) {
      _message('请输入非 0 的整数');
      return false;
    }
    return _moneyOperation(wallet, () async {
      final result = await _api.adjustCoins(wallet.email, delta, note.trim());
      return '已调整 ${delta > 0 ? '+' : ''}$delta 金币，当前余额 ${result.coinBalance}';
    });
  }

  Future<bool> _moneyOperation(
    AdminUserWallet wallet,
    Future<String> Function() action,
  ) async {
    isSubmitting.value = true;
    try {
      final message = await action();
      if (_inactive) return true;
      // 资金已入账后，查询失败不能让调用者误以为需要再次提交。
      if (normalizedEmail.toLowerCase() == wallet.email.toLowerCase()) {
        await _query(wallet.email);
      }
      if (!_inactive) _message(message);
      return true;
    } catch (error) {
      if (!_inactive) {
        final mapped = SupabaseCoinApi.mapError(error) as CoinException;
        const rejectedCodes = {
          'insufficient_balance',
          'invalid_package',
          'not_authenticated',
          'permission_denied',
          'user_not_found',
          'note_required',
          'invalid_amount',
        };
        // 网关超时或响应解析失败也可能发生于提交之后，只有明确业务拒绝可直接重试。
        final uncertain = !rejectedCodes.contains(mapped.code);
        _message(uncertain ? '操作结果未确认，请先查询余额与流水，勿重复提交' : mapped.message);
        if (uncertain) userWallet.value = null;
      }
      return false;
    } finally {
      if (!_inactive) isSubmitting.value = false;
    }
  }

  Future<void> loadLedger({String? email, bool loadMore = false}) async {
    if (!_allowed()) return;
    if (loadMore && (ledgerLoading.value || !ledgerHasMore.value)) return;
    if (!loadMore) _ledgerEmail = _filterEmail(email);
    final generation = loadMore ? _ledgerGeneration : ++_ledgerGeneration;
    final before = loadMore && ledger.isNotEmpty ? ledger.last.createdAt : null;
    if (loadMore && before == null) return;
    if (!loadMore) {
      ledger.clear();
      ledgerHasMore.value = false;
    }
    ledgerLoading.value = true;
    ledgerError.value = null;
    try {
      final rows = await _api.listLedger(
        email: _ledgerEmail,
        before: before,
        limit: _pageSize,
      );
      if (_inactive || generation != _ledgerGeneration) return;
      final knownIds = ledger.map((entry) => entry.id).toSet();
      ledger.addAll(rows.where((entry) => knownIds.add(entry.id)));
      ledgerHasMore.value =
          rows.length == _pageSize && rows.last.createdAt != null;
    } catch (error) {
      if (!_inactive && generation == _ledgerGeneration) {
        ledgerError.value = _error(error);
      }
    } finally {
      if (!_inactive && generation == _ledgerGeneration) {
        ledgerLoading.value = false;
      }
    }
  }

  Future<void> loadRecharges({String? email}) async {
    if (!_allowed()) return;
    final generation = ++_rechargesGeneration;
    rechargesLoading.value = true;
    rechargesError.value = null;
    recharges.clear();
    try {
      final rows = await _api.listRecharges(
        email: _filterEmail(email),
        limit: 200,
      );
      if (_inactive || generation != _rechargesGeneration) return;
      recharges.assignAll(rows);
    } catch (error) {
      if (!_inactive && generation == _rechargesGeneration) {
        rechargesError.value = _error(error);
      }
    } finally {
      if (!_inactive && generation == _rechargesGeneration) {
        rechargesLoading.value = false;
      }
    }
  }

  String? _filterEmail(String? email) {
    final value = sanitizeEmailInput(email ?? '');
    return value.isEmpty ? null : value;
  }

  Future<void> loadCatalog() async {
    if (!_allowed() || catalogLoading.value) return;
    catalogLoading.value = true;
    catalogError.value = null;
    try {
      final results = await Future.wait<Object>([
        _api.listAllPackages(),
        _api.listAllPlans(),
        _api.getSettings(),
      ]);
      if (_inactive) return;
      packages.assignAll(results[0] as List<CoinPackage>);
      plans.assignAll(results[1] as List<VipPlan>);
      final value = results[2] as MembershipSettings;
      settings.value = value;
      rateController.text = value.ratePercentText.replaceAll('%', '');
      capController.text = '${value.inviteRewardCap}';
    } catch (error) {
      if (!_inactive) catalogError.value = _error(error);
    } finally {
      if (!_inactive) catalogLoading.value = false;
    }
  }

  static int? _parseInteger(String value) =>
      RegExp(r'^[+-]?\d+$').hasMatch(value.trim())
      ? int.tryParse(value.trim())
      : null;
  int? _positive(String value) {
    final number = _parseInteger(value);
    return number != null && number > 0 && number <= _maxInt32 ? number : null;
  }

  int? _sort(String text) {
    final number = text.trim().isEmpty ? 0 : _parseInteger(text);
    if (number == null || number < -2147483648 || number > _maxInt32) {
      _message('排序需为有效整数');
      return null;
    }
    return number;
  }

  int? _priceCents(String text) {
    final match = RegExp(
      r'^\+?(?:(\d+)(?:\.(\d*))?|\.(\d+))$',
    ).firstMatch(text.trim());
    if (match == null) return null;
    final fraction = (match[2] ?? match[3] ?? '').padRight(3, '0');
    // 以十进制整数换算，避免 1.005 * 100 的二进制误差向下舍入。
    final cents =
        BigInt.parse(match[1] ?? '0') * BigInt.from(100) +
        BigInt.parse(fraction.substring(0, 2)) +
        (int.parse(fraction[2]) >= 5 ? BigInt.one : BigInt.zero);
    return cents > BigInt.zero && cents <= BigInt.from(_maxInt32)
        ? cents.toInt()
        : null;
  }

  Future<bool> savePackage({
    String? id,
    required String name,
    required String priceYuanText,
    required String coinsText,
    required bool enabled,
    required String sortText,
  }) async {
    if (!_allowed() || catalogSaving.value || catalogLoading.value) {
      return false;
    }
    if (name.trim().isEmpty) {
      _message('请填写名称');
      return false;
    }
    final priceCents = _priceCents(priceYuanText);
    if (priceCents == null) {
      _message('价格需大于 0');
      return false;
    }
    final coins = _positive(coinsText);
    if (coins == null) {
      _message('金币数需大于 0');
      return false;
    }
    final sort = _sort(sortText);
    if (sort == null) return false;
    return _saveCatalog(
      () => _api.savePackage(
        CoinPackage(
          id: id ?? '',
          name: name.trim(),
          priceCents: priceCents,
          coins: coins,
          enabled: enabled,
          sort: sort,
        ),
      ),
      '已保存充值套餐',
    );
  }

  Future<bool> savePlan({
    String? id,
    required String name,
    required String daysText,
    required String costText,
    required bool enabled,
    required String sortText,
  }) async {
    if (!_allowed() || catalogSaving.value || catalogLoading.value) {
      return false;
    }
    if (name.trim().isEmpty) {
      _message('请填写名称');
      return false;
    }
    final days = _positive(daysText);
    if (days == null) {
      _message('天数需大于 0');
      return false;
    }
    final cost = _positive(costText);
    if (cost == null) {
      _message('所需金币需大于 0');
      return false;
    }
    final sort = _sort(sortText);
    if (sort == null) return false;
    return _saveCatalog(
      () => _api.savePlan(
        VipPlan(
          id: id ?? '',
          name: name.trim(),
          days: days,
          coinCost: cost,
          enabled: enabled,
          sort: sort,
        ),
      ),
      '已保存会员套餐',
    );
  }

  Future<bool> deletePackage(String id) =>
      _saveCatalog(() => _api.deletePackage(id), '已删除充值套餐');
  Future<bool> deletePlan(String id) =>
      _saveCatalog(() => _api.deletePlan(id), '已删除会员套餐');

  Future<bool> saveSettings(String ratePercentText, String capText) async {
    if (!_allowed() || catalogSaving.value || catalogLoading.value) {
      return false;
    }
    final rate = double.tryParse(ratePercentText.trim());
    if (rate == null || !rate.isFinite || rate < 0 || rate > 100) {
      _message('奖励比例需在 0–100 之间');
      return false;
    }
    final cap = _parseInteger(capText);
    if (cap == null || cap < 0 || cap > _maxInt32) {
      _message('奖励上限需为不小于 0 的整数');
      return false;
    }
    return _saveCatalog(() => _api.updateSettings(rate / 100, cap), '已保存邀请参数');
  }

  Future<bool> _saveCatalog(
    Future<void> Function() action,
    String message,
  ) async {
    if (!_allowed() || catalogSaving.value || catalogLoading.value) {
      return false;
    }
    catalogSaving.value = true;
    try {
      await action();
      if (_inactive) return true;
      await loadCatalog();
      if (!_inactive) {
        _message(
          catalogError.value == null ? message : '$message，列表刷新失败，请重试刷新',
        );
      }
      return true;
    } catch (error) {
      _message(_error(error));
      return false;
    } finally {
      if (!_inactive) catalogSaving.value = false;
    }
  }

  Future<void> loadVipPublicControl() async {
    if (!_allowed() ||
        isVipPublicControlLoading.value ||
        isVipPublicControlSaving.value) {
      return;
    }
    isVipPublicControlLoading.value = true;
    vipPublicError.value = null;
    try {
      final response = await _rpcCaller(
        'admin_get_vip_public_control',
        const {},
      );
      if (_inactive) return;
      _applyVipPublicControl(_firstRow(response));
    } catch (error) {
      if (!_inactive) {
        vipPublicError.value = error is PostgrestException
            ? _friendlyVipPublicControlError(error.message)
            : 'VIP 对外开关加载失败，请稍后重试';
        _message(vipPublicError.value!);
      }
    } finally {
      if (!_inactive) isVipPublicControlLoading.value = false;
    }
  }

  Future<bool> setVipPublicEnabled(bool enabled) async {
    if (!_allowed() ||
        isVipPublicControlSaving.value ||
        isVipPublicControlLoading.value) {
      return false;
    }
    isVipPublicControlSaving.value = true;
    try {
      final response = await _rpcCaller('admin_set_vip_public_control', {
        'p_enabled': enabled,
      });
      if (_inactive) return false;
      _applyVipPublicControl(_firstRow(response));
      vipPublicError.value = null;
      _message(enabled ? '已开放 VIP 对外展示' : '已隐藏 VIP 对外展示');
      return true;
    } catch (error) {
      _message(
        error is PostgrestException
            ? _friendlyVipPublicControlError(error.message)
            : 'VIP 对外开关更新失败，请稍后重试',
      );
      return false;
    } finally {
      if (!_inactive) isVipPublicControlSaving.value = false;
    }
  }

  Map<String, dynamic> _firstRow(dynamic response) {
    final dynamic row = response is List && response.isNotEmpty
        ? response.first
        : response;
    if (row is! Map) throw const FormatException('VIP 对外开关返回为空');
    return Map<String, dynamic>.from(row);
  }

  void _applyVipPublicControl(Map<String, dynamic> control) {
    final enabled = control['vip_public_enabled'];
    if (enabled is! bool) {
      throw const FormatException('VIP 对外开关返回缺少 vip_public_enabled');
    }
    vipPublicEnabled.value = enabled;
    vipPublicUpdatedAt.value = DateTime.tryParse(
      control['vip_public_updated_at']?.toString() ?? '',
    );
    vipPublicUpdatedBy.value = control['vip_public_updated_by']?.toString();
    if (Get.isRegistered<VipService>()) {
      Get.find<VipService>().publicAccessState.value = enabled
          ? VipPublicAccessState.enabled
          : VipPublicAccessState.hidden;
    }
  }

  String _friendlyVipPublicControlError(String message) {
    if (message.contains('permission denied')) return '无权限修改 VIP 对外开关';
    if (message.contains('config row not found')) return '未找到应用配置，请先检查数据库';
    return 'VIP 对外开关操作失败，请稍后重试';
  }

  String formatLogDate(DateTime? value) =>
      value?.toLocal().toString().split('.').first ?? '无';

  @override
  void onClose() {
    _disposed = true;
    ++_userGeneration;
    ++_ledgerGeneration;
    ++_rechargesGeneration;
    emailController.removeListener(_emailChanged);
    for (final controller in [
      emailController,
      historyEmailController,
      rateController,
      capController,
    ]) {
      controller.dispose();
    }
    super.onClose();
  }
}
