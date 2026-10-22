import 'package:zhenhe/app/services/shortplay/shortplay_platform_policy.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('五个原生平台默认显示短剧，Web 与 Fuchsia 不显示', () {
    for (final platform in TargetPlatform.values) {
      final mobile = platform != TargetPlatform.fuchsia;
      expect(
        ShortplayPlatformPolicy.showTab(platform: platform, isWeb: false),
        mobile,
        reason: '$platform',
      );
      expect(
        ShortplayPlatformPolicy.showTab(platform: platform, isWeb: true),
        isFalse,
        reason: '$platform web',
      );
    }
  });
}
