import 'package:zhenhe/app/services/shortplay/shortplay_platform_policy.dart';
import 'package:zhenhe/app/modules/root/models/root_tab_destination.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('移动专属能力与在线播放独立，Web 不调用原生能力', () {
    for (final platform in TargetPlatform.values) {
      for (final web in [false, true]) {
        final mobile =
            !web &&
            (platform == TargetPlatform.android ||
                platform == TargetPlatform.iOS);
        expect(
          ShortplayPlatformPolicy.supportsDownloads(
            platform: platform,
            isWeb: web,
          ),
          mobile,
        );
        expect(
          ShortplayPlatformPolicy.supportsNativePrewarm(
            platform: platform,
            isWeb: web,
          ),
          mobile,
        );
        expect(
          ShortplayPlatformPolicy.supportsOnlinePlayback(
            platform: platform,
            isWeb: web,
          ),
          !web && platform != TargetPlatform.fuchsia,
        );
      }
    }
  });
  for (final platform in [
    TargetPlatform.macOS,
    TargetPlatform.windows,
    TargetPlatform.linux,
  ]) {
    test('$platform 正常导航可进入短剧，Web 不开放', () {
      expect(
        buildRootTabIds(
          reviewMode: false,
          showShortplay: ShortplayPlatformPolicy.showTab(
            platform: platform,
            isWeb: false,
          ),
        ),
        contains(RootTabId.shortplay),
      );
      expect(
        ShortplayPlatformPolicy.showTab(platform: platform, isWeb: true),
        isFalse,
      );
      expect(
        ShortplayPlatformPolicy.supportsNativePlayback(
          platform: platform,
          isWeb: false,
        ),
        isFalse,
      );
    });
  }
}
