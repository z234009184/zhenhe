import 'dart:async';

import 'package:zhenhe/app/data/user_profile_entity.dart';
import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';

import '../routes/app_pages.dart';
import 'capability/app_capability.dart';
import 'capability/capability_service.dart';

enum VipAccessState { vip, free, unavailable }

/// VIP 是否对非会员公开展示。
///
/// 未能从服务端确认状态时使用 [unavailable]，并按关闭处理，避免在
/// 后台已收口时短暂露出开通入口。
enum VipPublicAccessState { enabled, hidden, unavailable }

@immutable
class VipAccessDecision {
  const VipAccessDecision._(this.state, {this.expireAt});

  const VipAccessDecision.vip({DateTime? expireAt})
    : this._(VipAccessState.vip, expireAt: expireAt);

  const VipAccessDecision.free({DateTime? expireAt})
    : this._(VipAccessState.free, expireAt: expireAt);

  const VipAccessDecision.unavailable() : this._(VipAccessState.unavailable);

  final VipAccessState state;
  final DateTime? expireAt;

  bool get grantsVip => state == VipAccessState.vip;
  bool get isUnavailable => state == VipAccessState.unavailable;
}

typedef VipSearchAccessLoader = Future<dynamic> Function();
typedef VipPublicAccessLoader = Future<dynamic> Function();

class VipService extends GetxService {
  VipService({
    VipSearchAccessLoader? searchAccessLoader,
    VipPublicAccessLoader? publicAccessLoader,
    Duration searchValidationTimeout = const Duration(seconds: 3),
    Duration publicAccessTimeout = const Duration(seconds: 3),
  }) : _searchAccessLoader = searchAccessLoader,
       _publicAccessLoader = publicAccessLoader,
       _searchValidationTimeout = searchValidationTimeout,
       _publicAccessTimeout = publicAccessTimeout;

  static const _vipSuccessPromptPrefix = 'vip_success_prompt_expire_at_';
  static const vipRefreshFreshness = Duration(seconds: 60);
  static const _periodicRefreshInterval = Duration(minutes: 10);

  final VipSearchAccessLoader? _searchAccessLoader;
  final VipPublicAccessLoader? _publicAccessLoader;
  final Duration _searchValidationTimeout;
  final Duration _publicAccessTimeout;
  DateTime? _lastRefreshAt;
  DateTime? _lastPublicAccessRefreshAt;
  Timer? _periodicRefreshTimer;
  bool _isRefreshing = false;
  bool _isForegroundActive = true;
  int _searchValidationGeneration = 0;
  int _publicAccessGeneration = 0;

  /// 默认不对非会员暴露 VIP，等待后台开关确认后再打开。
  final publicAccessState = VipPublicAccessState.unavailable.obs;

  static Future<VipService> register({bool foregroundActive = true}) async {
    final service = Get.isRegistered<VipService>()
        ? Get.find<VipService>()
        : Get.put(VipService());
    service.setForegroundActive(foregroundActive);
    if (foregroundActive) {
      unawaited(
        service.refreshVipStatusIfNeeded(force: true, showPrompt: false),
      );
      unawaited(service.refreshVipPublicAccess(force: true));
    }
    return service;
  }

  /// 控制前台轮询。进入后台立即取消，回到前台再按原间隔启动。
  void setForegroundActive(bool active) {
    if (_isForegroundActive == active &&
        (_periodicRefreshTimer?.isActive ?? false) == active) {
      return;
    }
    _isForegroundActive = active;
    if (!active) {
      _periodicRefreshTimer?.cancel();
      _periodicRefreshTimer = null;
      return;
    }
    _startPeriodicRefresh();
    unawaited(refreshVipPublicAccess());
  }

  /// 后台开关只控制非会员可见的推广、入口和引导，不参与会员权益判定。
  Future<VipPublicAccessState> refreshVipPublicAccess({
    bool force = false,
  }) async {
    final lastRefreshAt = _lastPublicAccessRefreshAt;
    final isFresh =
        lastRefreshAt != null &&
        DateTime.now().difference(lastRefreshAt) < vipRefreshFreshness;
    if (!force && isFresh) return publicAccessState.value;

    final generation = ++_publicAccessGeneration;
    try {
      final response =
          await (_publicAccessLoader?.call() ??
                  app.supabase.client
                      .from('config')
                      .select('vip_public_enabled')
                      .single())
              .timeout(_publicAccessTimeout);
      final isEnabled = _parsePublicAccessEnabled(response);
      if (generation == _publicAccessGeneration) {
        publicAccessState.value = isEnabled
            ? VipPublicAccessState.enabled
            : VipPublicAccessState.hidden;
        _lastPublicAccessRefreshAt = DateTime.now();
      }
    } on TimeoutException {
      logger.w('VIP 对外开关查询超时，继续隐藏非会员入口');
      if (generation == _publicAccessGeneration) {
        publicAccessState.value = VipPublicAccessState.unavailable;
      }
    } catch (e) {
      logger.w('VIP 对外开关查询失败: ${e.runtimeType}');
      if (generation == _publicAccessGeneration) {
        publicAccessState.value = VipPublicAccessState.unavailable;
      }
    }
    return publicAccessState.value;
  }

  bool _parsePublicAccessEnabled(dynamic response) {
    Map<dynamic, dynamic>? row;
    if (response is List && response.isNotEmpty && response.first is Map) {
      row = response.first as Map;
    } else if (response is Map) {
      row = response;
    }
    final enabled = row?['vip_public_enabled'];
    if (enabled is! bool) {
      throw const FormatException('VIP 对外开关返回缺少 vip_public_enabled');
    }
    return enabled;
  }

  Future<bool> refreshVipStatusIfNeeded({
    bool force = false,
    required bool showPrompt,
  }) async {
    final userId = app.supabase.client.auth.currentUser?.id;
    if (userId == null) {
      app.isVipUser.value = false;
      return false;
    }

    final lastRefreshAt = _lastRefreshAt;
    final isFresh =
        lastRefreshAt != null &&
        DateTime.now().difference(lastRefreshAt) < vipRefreshFreshness;
    if (!force && isFresh) return app.isVipUser.value;
    if (_isRefreshing) return app.isVipUser.value;

    _isRefreshing = true;
    try {
      final profile = await app.getProfile(userId: userId);
      if (profile == null) {
        // 资料读取失败（网络抖动等）不代表会员过期，保留最近成功的展示状态。
        return app.isVipUser.value;
      }
      final wasVip = app.isVipUser.value;
      final isVipNow = profile.vipStatus && _isNotExpired(profile.vipExpireAt);
      app.isVipUser.value = isVipNow;
      _lastRefreshAt = DateTime.now();

      if (showPrompt && isVipNow) {
        await _showVipSuccessPromptIfNeeded(profile, wasVip: wasVip);
      } else if (wasVip && !isVipNow) {
        SmartDialog.showToast('VIP 已过期');
      }

      return isVipNow;
    } catch (e) {
      logger.e('刷新 VIP 状态失败: $e');
      return app.isVipUser.value;
    } finally {
      _isRefreshing = false;
    }
  }

  /// 搜索专用强校验：每次都访问服务端，不复用普通 VIP 刷新的 60 秒缓存。
  Future<VipAccessDecision> validateForSearch() async {
    final generation = ++_searchValidationGeneration;
    if (_searchAccessLoader == null &&
        app.supabase.client.auth.currentUser == null) {
      if (generation == _searchValidationGeneration) {
        app.isVipUser.value = false;
      }
      return const VipAccessDecision.free();
    }

    try {
      final response =
          await (_searchAccessLoader?.call() ??
                  app.supabase.client.rpc('get_my_vip_access'))
              .timeout(_searchValidationTimeout);
      final decision = _parseSearchAccessDecision(response);
      if (generation == _searchValidationGeneration) {
        app.isVipUser.value = decision.grantsVip;
      }
      return decision;
    } on TimeoutException {
      logger.w('搜索前 VIP 服务端校验超时，当前搜索降级普通资源');
      return const VipAccessDecision.unavailable();
    } catch (e) {
      logger.w('搜索前 VIP 服务端校验失败: ${e.runtimeType}');
      return const VipAccessDecision.unavailable();
    }
  }

  VipAccessDecision _parseSearchAccessDecision(dynamic response) {
    Map<dynamic, dynamic>? row;
    if (response is List && response.isNotEmpty && response.first is Map) {
      row = response.first as Map;
    } else if (response is Map) {
      row = response;
    }

    final isVip = row?['is_vip'];
    if (isVip is! bool) {
      throw const FormatException('VIP RPC 返回缺少 is_vip');
    }

    final expireAt = DateTime.tryParse(row?['vip_expire_at']?.toString() ?? '');
    return isVip
        ? VipAccessDecision.vip(expireAt: expireAt)
        : VipAccessDecision.free(expireAt: expireAt);
  }

  void _startPeriodicRefresh() {
    if (!_isForegroundActive) return;
    _periodicRefreshTimer?.cancel();
    _periodicRefreshTimer = Timer.periodic(_periodicRefreshInterval, (_) {
      if (!_isForegroundActive) return;
      if (app.supabase.client.auth.currentUser == null) return;
      unawaited(refreshVipStatusIfNeeded(force: true, showPrompt: false));
    });
  }

  @visibleForTesting
  bool get hasActivePeriodicRefresh => _periodicRefreshTimer?.isActive ?? false;

  bool _isNotExpired(String? expireAtStr) {
    if (expireAtStr == null) return false;
    final expireAt = DateTime.tryParse(expireAtStr);
    return expireAt != null && DateTime.now().isBefore(expireAt);
  }

  Future<void> _showVipSuccessPromptIfNeeded(
    UserProfileEntity profile, {
    required bool wasVip,
  }) async {
    if (!capabilityAllowsVip) return;
    final expireAtStr = profile.vipExpireAt;
    if (expireAtStr == null) return;

    final expireAt = DateTime.tryParse(expireAtStr);
    if (expireAt == null) return;

    final userId = app.supabase.client.auth.currentUser?.id;
    if (userId == null) return;

    final storageKey = '$_vipSuccessPromptPrefix$userId';
    final promptedExpireAt = DateTime.tryParse(
      app.storage.read<String>(storageKey) ?? '',
    );
    final hasPromptedThisExpire =
        promptedExpireAt != null &&
        !expireAt.toUtc().isAfter(promptedExpireAt.toUtc());

    if (hasPromptedThisExpire) return;

    await app.storage.write(storageKey, expireAt.toUtc().toIso8601String());
    _showVipSuccessDialog(expireAt: expireAt, isRenewal: wasVip);
  }

  void _showVipSuccessDialog({
    required DateTime expireAt,
    required bool isRenewal,
  }) {
    final title = isRenewal ? 'VIP 续费成功' : 'VIP 已开通成功';
    final expireText = _formatExpireAt(expireAt);

    SmartDialog.dismiss(status: SmartStatus.toast);
    Get.dialog<void>(
      Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
            boxShadow: [
              BoxShadow(
                color: AppColors.warning.withValues(alpha: 0.18),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppColors.warning,
                      AppColors.warning.withValues(alpha: 0.65),
                    ],
                  ),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.workspace_premium_rounded,
                  color: Colors.white,
                  size: 38,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                '🎉 $title',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '你的 VIP 权益已生效\n有效期至：$expireText',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 15,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  '已开启智能选源、音乐模式、影视工具箱等会员体验。',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.warning,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textSecondary,
                        side: BorderSide(color: AppColors.divider),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () => Get.back<void>(),
                      child: const Text('我知道了'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.warning,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () {
                        Get.back<void>();
                        if (Get.currentRoute != Routes.VIP) {
                          Get.toNamed(Routes.VIP);
                        }
                      },
                      child: const Text('查看权益'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      barrierDismissible: true,
    );
  }

  String _formatExpireAt(DateTime expireAt) {
    final local = expireAt.toLocal();
    final year = local.year.toString().padLeft(4, '0');
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$year-$month-$day $hour:$minute';
  }

  Future<bool> requireVip({String feature = '此功能'}) async {
    if (app.isVipUser.value) return true;
    if (!capabilityAllowsVip) return false;
    await refreshVipStatusIfNeeded(force: true, showPrompt: false);
    if (app.isVipUser.value) return true;

    await refreshVipPublicAccess(force: true);
    if (!shouldPromptForVip) return false;

    SmartDialog.showToast('$feature 为 VIP 专属功能');
    Get.toNamed(Routes.VIP);
    return false;
  }

  bool get isVip => app.isVipUser.value;

  /// 会员属于可关闭的业务面：审核面下所有会员与充值入口一律不可见。
  bool get capabilityAllowsVip =>
      !Get.isRegistered<CapabilityService>() ||
      Get.find<CapabilityService>().allows(AppCapability.vip);

  bool get isVipPublicEnabled =>
      capabilityAllowsVip &&
      publicAccessState.value == VipPublicAccessState.enabled;

  bool get showVipPromotion => !isVip && isVipPublicEnabled;

  bool get showVipCenterEntry => isVipPublicEnabled;

  bool get showVipProtectedFeatureEntry => isVip || isVipPublicEnabled;

  bool get canUseVipFeature => isVip;

  bool get shouldPromptForVip => isVipPublicEnabled;

  @override
  void onClose() {
    _periodicRefreshTimer?.cancel();
    super.onClose();
  }
}
