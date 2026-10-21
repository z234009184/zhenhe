/// 首页纯 UI 决策，集中管理不同屏幕和首屏状态下的展示规则。
abstract final class HomeUiPolicy {
  static int categoryColumnCount(double width) {
    if (width >= 1400) return 8;
    if (width >= 1200) return 7;
    if (width >= 1000) return 6;
    if (width >= 800) return 5;
    if (width >= 600) return 4;
    if (width < 360) return 2;
    return 3;
  }

  static bool shouldUseCompactVipBanner({
    required bool hasVisibleContinueWatching,
  }) {
    return hasVisibleContinueWatching;
  }
}
