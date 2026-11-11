import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../utils/toast_util.dart';
import 'app_capability.dart';
import 'capability_service.dart';

/// 路由 → 能力的映射与门禁中间件。
///
/// 只在这里维护一次映射，`AppPages` 构造期统一注入，
/// 因此直接调用、深链、分享与续播恢复都会经过同一道门禁。
abstract final class CapabilityRoutes {
  static const Map<String, AppCapability> _exact = {
    '/home': AppCapability.moviesHome,
    '/home-more': AppCapability.moviesHome,
    '/home-sift': AppCapability.moviesHome,
    '/search': AppCapability.moviesHome,
    '/video-detail': AppCapability.moviesHome,
    '/short-video': AppCapability.moviesHome,
    '/short-drama-episode': AppCapability.moviesHome,
    '/celebrity-detail': AppCapability.moviesHome,
    '/favorite': AppCapability.moviesHome,
    '/history': AppCapability.moviesHome,
    '/live': AppCapability.live,
    '/live-detail': AppCapability.live,
    '/download-page': AppCapability.downloads,
    '/invite': AppCapability.invite,
    '/vip': AppCapability.vip,
    '/coin-ledger': AppCapability.vip,
    '/local-player': AppCapability.localPlayer,
  };

  static const Map<String, AppCapability> _prefixes = {
    '/shortplay': AppCapability.shortplay,
    '/reading': AppCapability.mediaReading,
    '/local-player/': AppCapability.localPlayer,
    // 后台管理页在审核面同样不可达，避免露出会员与充值配置。
    '/vip-admin': AppCapability.vip,
  };

  /// 返回该路由所属能力；`null` 表示不受能力门禁限制。
  static AppCapability? capabilityForRoute(String? route) {
    if (route == null || route.isEmpty) return null;
    final path = route.split('?').first;
    final exact = _exact[path];
    if (exact != null) return exact;
    for (final entry in _prefixes.entries) {
      if (path.startsWith(entry.key)) return entry.value;
    }
    return null;
  }

  /// 路由是否被当前能力结果允许。
  static bool allows(String? route, CapabilityService service) {
    final capability = capabilityForRoute(route);
    if (capability == null) return true;
    return service.allows(capability);
  }
}

/// 关闭能力对应的路由统一重定向到可用首入口。
class CapabilityRouteMiddleware extends GetMiddleware {
  CapabilityRouteMiddleware({required this.redirectTo}) : super(priority: -100);

  final String redirectTo;

  @override
  RouteSettings? redirect(String? route) {
    if (!Get.isRegistered<CapabilityService>()) return null;
    final service = Get.find<CapabilityService>();
    if (CapabilityRoutes.allows(route, service)) return null;
    if (route != redirectTo) {
      ToastUtil.show('该功能暂未开放');
    }
    return RouteSettings(name: redirectTo);
  }
}
