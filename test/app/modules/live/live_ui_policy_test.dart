import 'package:zhenhe/app/modules/live/utils/live_ui_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LiveUiPolicy layout', () {
    test('手机竖屏使用上播下选，手机横屏沉浸，宽屏使用双栏', () {
      expect(
        LiveUiPolicy.layoutMode(
          width: 320,
          height: 700,
          isMobile: true,
          isFullScreen: false,
        ),
        LiveLayoutMode.mobilePortrait,
      );
      expect(
        LiveUiPolicy.layoutMode(
          width: 390,
          height: 844,
          isMobile: true,
          isFullScreen: false,
        ),
        LiveLayoutMode.mobilePortrait,
      );
      expect(
        LiveUiPolicy.layoutMode(
          width: 700,
          height: 390,
          isMobile: true,
          isFullScreen: false,
        ),
        LiveLayoutMode.immersive,
      );
      expect(
        LiveUiPolicy.layoutMode(
          width: 600,
          height: 800,
          isMobile: false,
          isFullScreen: false,
        ),
        LiveLayoutMode.wide,
      );
      expect(
        LiveUiPolicy.layoutMode(
          width: 1024,
          height: 768,
          isMobile: false,
          isFullScreen: false,
        ),
        LiveLayoutMode.wide,
      );
    });

    test('全屏始终使用沉浸布局', () {
      expect(
        LiveUiPolicy.layoutMode(
          width: 390,
          height: 844,
          isMobile: true,
          isFullScreen: true,
        ),
        LiveLayoutMode.immersive,
      );
    });
  });

  group('LiveUiPolicy gestures', () {
    test('上滑下一频道，下滑上一频道', () {
      expect(
        LiveUiPolicy.resolveSwipe(distance: -60, velocity: 0),
        LiveChannelDirection.next,
      );
      expect(
        LiveUiPolicy.resolveSwipe(distance: 60, velocity: 0),
        LiveChannelDirection.previous,
      );
      expect(
        LiveUiPolicy.resolveSwipe(distance: 0, velocity: -900),
        LiveChannelDirection.next,
      );
      expect(
        LiveUiPolicy.resolveSwipe(distance: 0, velocity: 900),
        LiveChannelDirection.previous,
      );
    });

    test('短距离慢速拖动不换台', () {
      expect(LiveUiPolicy.resolveSwipe(distance: 20, velocity: 300), isNull);
    });
  });

  group('LiveUiPolicy adjacent channel', () {
    const sizes = [2, 0, 3];

    test('可在非空分组之间移动', () {
      expect(
        LiveUiPolicy.adjacentPosition(
          groupSizes: sizes,
          current: const LiveChannelPosition(groupIndex: 0, channelIndex: 1),
          direction: LiveChannelDirection.next,
        ),
        const LiveChannelPosition(groupIndex: 2, channelIndex: 0),
      );
      expect(
        LiveUiPolicy.adjacentPosition(
          groupSizes: sizes,
          current: const LiveChannelPosition(groupIndex: 2, channelIndex: 0),
          direction: LiveChannelDirection.previous,
        ),
        const LiveChannelPosition(groupIndex: 0, channelIndex: 1),
      );
    });

    test('全局首尾不循环', () {
      expect(
        LiveUiPolicy.adjacentPosition(
          groupSizes: sizes,
          current: const LiveChannelPosition(groupIndex: 0, channelIndex: 0),
          direction: LiveChannelDirection.previous,
        ),
        isNull,
      );
      expect(
        LiveUiPolicy.adjacentPosition(
          groupSizes: sizes,
          current: const LiveChannelPosition(groupIndex: 2, channelIndex: 2),
          direction: LiveChannelDirection.next,
        ),
        isNull,
      );
    });
  });
}
