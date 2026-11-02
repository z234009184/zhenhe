import 'dart:async';
import 'package:zhenhe/app/utils/app_constants.dart';

import 'package:zhenhe/app/services/vip_service.dart';
import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:zhenhe/app_session.dart';
import 'package:flutter/cupertino.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/vip_admin_log_entry.dart';

typedef VipAdminRpcCaller =
    Future<dynamic> Function(String functionName, Map<String, dynamic> params);
typedef VipAdminMessagePresenter = void Function(String message);

class VipAdminController extends GetxController {
  VipAdminController({
    VipAdminRpcCaller? rpcCaller,
    VipAdminMessagePresenter? messagePresenter,
    bool? allowedAdminOverride,
  }) : _rpcCaller = rpcCaller ?? _callSupabaseRpc,
       _messagePresenter = messagePresenter ?? _showToast,
       _allowedAdminOverride = allowedAdminOverride;

  static const adminEmail = AppConstants.vipAdminEmail;
  static const _historyPageSize = 20;
  static final RegExp _emailPattern = RegExp(
    r'[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}',
    caseSensitive: false,
  );
  static final RegExp _emailAllowedChar = RegExp(r'[A-Za-z0-9._%+\-@]');

  final emailController = TextEditingController();
  final historyEmailController = TextEditingController();
  final isLoading = false.obs;
  final isVipPublicControlLoading = false.obs;
  final isVipPublicControlSaving = false.obs;
  final vipPublicEnabled = false.obs;
  final vipPublicUpdatedAt = Rxn<DateTime>();
  final vipPublicUpdatedBy = RxnString();
  final userInfo = Rxn<Map<String, dynamic>>();
  final userHistory = <VipAdminLogEntry>[].obs;
  final userHistorySummary = const VipAdminLogSummary().obs;
  final isUserHistoryLoading = false.obs;
  final userHistoryHasMore = false.obs;
  final userHistoryError = RxnString();
  final globalHistory = <VipAdminLogEntry>[].obs;
  final globalHistorySummary = const VipAdminLogSummary().obs;
  final globalHistoryFilter = VipAdminActionGroup.all.obs;
  final isGlobalHistoryLoading = false.obs;
  final globalHistoryHasMore = false.obs;
  final globalHistoryError = RxnString();

  final VipAdminRpcCaller _rpcCaller;
  final VipAdminMessagePresenter _messagePresenter;
  final bool? _allowedAdminOverride;
  String? _userHistoryTargetId;
  String? _globalHistoryQuerySignature;
  int _userHistoryGeneration = 0;
  int _globalHistoryGeneration = 0;

  bool get isAllowedAdmin =>
      _allowedAdminOverride ??
      app.getCurrentUserEmail().toLowerCase() == adminEmail;

  String get normalizedEmail => sanitizeEmailInput(emailController.text);
  String get normalizedHistoryEmail =>
      sanitizeEmailInput(historyEmailController.text);
  List<VipAdminLogEntry> get userHistoryPreview =>
      userHistory.take(5).toList(growable: false);

  static Future<dynamic> _callSupabaseRpc(
    String functionName,
    Map<String, dynamic> params,
  ) {
    return app.supabase.client.rpc(functionName, params: params);
  }

  static void _showToast(String message) {
    ToastUtil.show(message);
  }

  static String sanitizeEmailInput(String value) {
    final raw = value.trim();
    if (raw.isEmpty) return '';

    final match = _emailPattern.firstMatch(raw);
    if (match != null) {
      return match.group(0)!.trim();
    }

    return raw
        .split('')
        .where((char) => _emailAllowedChar.hasMatch(char))
        .join();
  }

  void setEmailInput(String value) {
    final email = sanitizeEmailInput(value);
    emailController.value = TextEditingValue(
      text: email,
      selection: TextSelection.collapsed(offset: email.length),
    );
  }

  void sanitizeEmailField(String value) {
    final email = sanitizeEmailInput(value);
    if (email == value) return;
    setEmailInput(email);
  }

  void setHistoryEmailInput(String value) {
    final email = sanitizeEmailInput(value);
    historyEmailController.value = TextEditingValue(
      text: email,
      selection: TextSelection.collapsed(offset: email.length),
    );
  }

  void sanitizeHistoryEmailField(String value) {
    final email = sanitizeEmailInput(value);
    if (email == value) return;
    setHistoryEmailInput(email);
  }

  @override
  void onInit() {
    super.onInit();
    if (!isAllowedAdmin) {
      Future.microtask(() {
        _messagePresenter('无权限访问');
        Get.back();
      });
      return;
    }
    unawaited(loadVipPublicControl());
  }

  Future<void> loadVipPublicControl() async {
    if (!isAllowedAdmin || isVipPublicControlLoading.value) return;
    isVipPublicControlLoading.value = true;
    try {
      final response = await _rpcCaller(
        'admin_get_vip_public_control',
        const {},
      );
      final control = _firstRow(response);
      if (control == null) throw const FormatException('VIP 对外开关返回为空');
      _applyVipPublicControl(control);
    } on PostgrestException catch (e) {
      _messagePresenter(_friendlyVipPublicControlError(e.message));
    } catch (e) {
      _messagePresenter('VIP 对外开关加载失败，请稍后重试');
    } finally {
      isVipPublicControlLoading.value = false;
    }
  }

  Future<bool> setVipPublicEnabled(bool enabled) async {
    if (!isAllowedAdmin || isVipPublicControlSaving.value) return false;
    isVipPublicControlSaving.value = true;
    try {
      final response = await _rpcCaller('admin_set_vip_public_control', {
        'p_enabled': enabled,
      });
      final control = _firstRow(response);
      if (control == null) throw const FormatException('VIP 对外开关更新返回为空');
      _applyVipPublicControl(control);
      _messagePresenter(enabled ? '已开放 VIP 对外展示' : '已隐藏 VIP 对外展示');
      return true;
    } on PostgrestException catch (e) {
      _messagePresenter(_friendlyVipPublicControlError(e.message));
    } catch (e) {
      _messagePresenter('VIP 对外开关更新失败，请稍后重试');
    } finally {
      isVipPublicControlSaving.value = false;
    }
    return false;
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

  Future<void> queryUser() async {
    final email = _requireEmail();
    if (email == null) return;
    final info = await _runRpc('admin_get_vip_user_by_email', email);
    if (info == null) return;

    userInfo.value = info;
    final userId = info['user_id']?.toString() ?? '';
    final historyLoaded = userId.isNotEmpty && await refreshUserHistory(userId);
    _messagePresenter(historyLoaded ? '查询完成' : '查询完成，操作记录加载失败');
  }

  Future<void> extendVip() async {
    await _runMutation('admin_extend_vip_by_email', '已续费 1 个月');
  }

  Future<void> extendVip7Days() async {
    await _runMutation('admin_extend_vip_7_days_by_email', '已续费 7 天');
  }

  Future<void> extendVip3Months() async {
    await _runMutation('admin_extend_vip_3_months_by_email', '已续费 3 个月');
  }

  Future<void> extendVip6Months() async {
    await _runMutation('admin_extend_vip_6_months_by_email', '已续费 6 个月');
  }

  Future<void> extendVip1Year() async {
    await _runMutation('admin_extend_vip_1_year_by_email', '已续费 1 年');
  }

  Future<void> reduceVip() async {
    await _runMutation('admin_reduce_vip_by_email', '已减少 1 个月');
  }

  Future<void> reduceVip7Days() async {
    await _runMutation('admin_reduce_vip_7_days_by_email', '已减少 7 天');
  }

  Future<void> reduceVip3Months() async {
    await _runMutation('admin_reduce_vip_3_months_by_email', '已减少 3 个月');
  }

  Future<void> reduceVip6Months() async {
    await _runMutation('admin_reduce_vip_6_months_by_email', '已减少 6 个月');
  }

  Future<void> reduceVip1Year() async {
    await _runMutation('admin_reduce_vip_1_year_by_email', '已减少 1 年');
  }

  Future<void> cancelVip() async {
    await _runMutation('admin_cancel_vip_by_email', '已取消 VIP');
  }

  Future<void> _runMutation(String functionName, String successText) async {
    final email = _requireEmail();
    if (email == null) return;
    final info = await _runRpc(functionName, email);
    if (info == null) return;

    userInfo.value = info;
    final userId = info['user_id']?.toString() ?? '';
    final results = await Future.wait<bool>([
      if (userId.isNotEmpty)
        refreshUserHistory(userId)
      else
        Future.value(false),
      refreshGlobalHistory(),
    ]);
    final historiesLoaded = results.every((loaded) => loaded);
    _messagePresenter(
      historiesLoaded ? successText : '$successText，记录刷新失败，可稍后重试',
    );
  }

  String? _requireEmail() {
    final email = normalizedEmail;
    if (emailController.text != email) {
      setEmailInput(email);
    }
    if (email.isEmpty) {
      _messagePresenter('请输入用户邮箱');
      return null;
    }
    return email;
  }

  Future<Map<String, dynamic>?> _runRpc(
    String functionName,
    String email,
  ) async {
    if (!isAllowedAdmin) {
      _messagePresenter('无权限访问');
      return null;
    }
    isLoading.value = true;
    try {
      final res = await _rpcCaller(functionName, {'target_email': email});
      final map = _firstRow(res);
      if (map == null) {
        userInfo.value = null;
        _messagePresenter('未找到该用户');
        return null;
      }
      return map;
    } on PostgrestException catch (e) {
      _messagePresenter(_friendlyError(e.message));
    } catch (e) {
      _messagePresenter(e.toString());
    } finally {
      isLoading.value = false;
    }
    return null;
  }

  Future<bool> refreshUserHistory(String targetUserId) {
    if (_userHistoryTargetId != targetUserId) {
      userHistory.clear();
      userHistorySummary.value = const VipAdminLogSummary();
      userHistoryError.value = null;
    }
    _userHistoryTargetId = targetUserId;
    return _loadUserHistory(reset: true);
  }

  Future<bool> loadMoreUserHistory() {
    if (!userHistoryHasMore.value) return Future.value(true);
    return _loadUserHistory(reset: false);
  }

  Future<bool> _loadUserHistory({required bool reset}) async {
    final targetUserId = _userHistoryTargetId;
    if (targetUserId == null || targetUserId.isEmpty) return false;
    if (isUserHistoryLoading.value && !reset) return false;

    final generation = reset
        ? ++_userHistoryGeneration
        : _userHistoryGeneration;
    if (reset) {
      userHistoryError.value = null;
      userHistoryHasMore.value = false;
    }
    isUserHistoryLoading.value = true;
    try {
      final page = await _fetchHistoryPage(
        targetUserId: targetUserId,
        cursor: reset || userHistory.isEmpty ? null : userHistory.last,
      );
      if (generation != _userHistoryGeneration) return false;
      if (reset) {
        userHistory.assignAll(page.items);
      } else {
        userHistory.addAll(page.items);
      }
      userHistorySummary.value = page.summary;
      userHistoryHasMore.value = page.hasMore;
      userHistoryError.value = null;
      return true;
    } catch (e) {
      if (generation == _userHistoryGeneration) {
        userHistoryError.value = _friendlyHistoryError(e);
      }
      return false;
    } finally {
      if (generation == _userHistoryGeneration) {
        isUserHistoryLoading.value = false;
      }
    }
  }

  Future<bool> refreshGlobalHistory() => _loadGlobalHistory(reset: true);

  Future<bool> loadMoreGlobalHistory() {
    if (!globalHistoryHasMore.value) return Future.value(true);
    return _loadGlobalHistory(reset: false);
  }

  Future<void> setGlobalHistoryFilter(VipAdminActionGroup filter) async {
    if (globalHistoryFilter.value == filter) return;
    globalHistoryFilter.value = filter;
    await refreshGlobalHistory();
  }

  Future<bool> _loadGlobalHistory({required bool reset}) async {
    if (isGlobalHistoryLoading.value && !reset) return false;
    final querySignature =
        '$normalizedHistoryEmail|${globalHistoryFilter.value.rpcValue}';
    if (reset && _globalHistoryQuerySignature != querySignature) {
      globalHistory.clear();
      globalHistorySummary.value = const VipAdminLogSummary();
      globalHistoryError.value = null;
    }
    _globalHistoryQuerySignature = querySignature;
    final generation = reset
        ? ++_globalHistoryGeneration
        : _globalHistoryGeneration;
    if (reset) {
      globalHistoryError.value = null;
      globalHistoryHasMore.value = false;
    }
    isGlobalHistoryLoading.value = true;
    try {
      final page = await _fetchHistoryPage(
        targetEmail: normalizedHistoryEmail,
        actionGroup: globalHistoryFilter.value,
        cursor: reset || globalHistory.isEmpty ? null : globalHistory.last,
      );
      if (generation != _globalHistoryGeneration) return false;
      if (reset) {
        globalHistory.assignAll(page.items);
      } else {
        globalHistory.addAll(page.items);
      }
      globalHistorySummary.value = page.summary;
      globalHistoryHasMore.value = page.hasMore;
      globalHistoryError.value = null;
      return true;
    } catch (e) {
      if (generation == _globalHistoryGeneration) {
        globalHistoryError.value = _friendlyHistoryError(e);
      }
      return false;
    } finally {
      if (generation == _globalHistoryGeneration) {
        isGlobalHistoryLoading.value = false;
      }
    }
  }

  Future<VipAdminLogPage> _fetchHistoryPage({
    String? targetUserId,
    String? targetEmail,
    VipAdminActionGroup actionGroup = VipAdminActionGroup.all,
    VipAdminLogEntry? cursor,
  }) async {
    if (!isAllowedAdmin) throw StateError('permission denied');
    final response = await _rpcCaller('admin_list_vip_logs', {
      'p_target_user_id': targetUserId,
      'p_target_email': targetEmail?.isNotEmpty == true ? targetEmail : null,
      'p_action_group': actionGroup.rpcValue,
      'p_cursor_created_at': cursor?.createdAt.toUtc().toIso8601String(),
      'p_cursor_id': cursor?.id,
      'p_page_size': _historyPageSize,
    });
    return VipAdminLogPage.fromJson(response);
  }

  String _friendlyHistoryError(Object error) {
    final message = error is PostgrestException
        ? error.message
        : error.toString();
    if (message.contains('permission denied')) return '无权限查看操作记录';
    if (message.contains('invalid action group')) return '操作类型筛选无效';
    return '操作记录加载失败，请稍后重试';
  }

  Map<String, dynamic>? _firstRow(dynamic res) {
    if (res is List && res.isNotEmpty && res.first is Map) {
      return Map<String, dynamic>.from(res.first as Map);
    }
    if (res is Map) {
      return Map<String, dynamic>.from(res);
    }
    return null;
  }

  String _friendlyError(String message) {
    if (message.contains('permission denied')) return '无权限操作';
    if (message.contains('user not found')) return '未找到该邮箱用户';
    if (message.contains('profile not found')) return '用户资料不存在';
    return message;
  }

  String _friendlyVipPublicControlError(String message) {
    if (message.contains('permission denied')) return '无权限修改 VIP 对外开关';
    if (message.contains('config row not found')) return '未找到应用配置，请先检查数据库';
    return 'VIP 对外开关操作失败，请稍后重试';
  }

  String formatExpireAt(dynamic value) {
    if (value == null) return '无';
    final dt = DateTime.tryParse(value.toString());
    if (dt == null) return value.toString();
    return dt.toLocal().toString().split('.').first;
  }

  String remainingText(dynamic value) {
    if (value == null) return '0 天';
    final dt = DateTime.tryParse(value.toString());
    if (dt == null) return '未知';
    final diff = dt.toLocal().difference(DateTime.now());
    if (diff.inDays > 0) return '${diff.inDays} 天';
    if (diff.inHours > 0) return '${diff.inHours} 小时';
    return '已过期';
  }

  String formatLogDate(DateTime? value) {
    if (value == null) return '无';
    return value.toLocal().toString().split('.').first;
  }

  @override
  void onClose() {
    emailController.dispose();
    historyEmailController.dispose();
    super.onClose();
  }
}
