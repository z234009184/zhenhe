import 'package:zhenhe/app/modules/home/home_ui_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HomeUiPolicy', () {
    test('窄屏降低海报列数，大屏保持现有密度', () {
      expect(HomeUiPolicy.categoryColumnCount(320), 2);
      expect(HomeUiPolicy.categoryColumnCount(390), 3);
      expect(HomeUiPolicy.categoryColumnCount(600), 4);
      expect(HomeUiPolicy.categoryColumnCount(800), 5);
      expect(HomeUiPolicy.categoryColumnCount(1000), 6);
      expect(HomeUiPolicy.categoryColumnCount(1200), 7);
      expect(HomeUiPolicy.categoryColumnCount(1400), 8);
    });

    test('继续观看出现时使用紧凑 VIP 入口', () {
      expect(
        HomeUiPolicy.shouldUseCompactVipBanner(
          hasVisibleContinueWatching: true,
        ),
        isTrue,
      );
      expect(
        HomeUiPolicy.shouldUseCompactVipBanner(
          hasVisibleContinueWatching: false,
        ),
        isFalse,
      );
    });
  });
}
