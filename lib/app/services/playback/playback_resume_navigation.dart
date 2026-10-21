import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

/// 先释放旧播放路由的 GetX 依赖，再由调用方进入新的播放页面。
abstract final class PlaybackResumeNavigation {
  static Future<bool> leaveCurrentPlayer({
    required Set<String> playerRoutes,
    required String fallbackRoute,
    required bool Function() isCurrent,
  }) async {
    if (!isCurrent()) return false;
    final route = Get.rawRoute;
    if (route == null || !playerRoutes.contains(route.settings.name)) {
      return isCurrent();
    }
    if (route is! TransitionRoute) return false;
    if (route.isFirst) {
      if (playerRoutes.contains(fallbackRoute)) {
        throw ArgumentError.value(fallbackRoute, 'fallbackRoute', '回退页不能是播放页');
      }
      Get.offNamed<void>(fallbackRoute, preventDuplicates: false);
    } else {
      Get.back<void>();
    }
    // pop/pushReplacement 的返回 Future 早于退出动画和依赖清理。
    // completed 才保证旧路由不会再按相同类型 key 删除新 Controller。
    await route.completed;
    return isCurrent();
  }
}
