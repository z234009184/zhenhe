import 'package:zhenhe/app/services/casting/airplay_switch_coordinator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('先暂停当前播放，再切换系统播放器并恢复上下文', () async {
    const context = AirPlayPlaybackContext<int>(
      mediaUrl: 'https://example.com/episode-3.m3u8?token=1',
      selection: 2,
      position: Duration(minutes: 18, seconds: 6),
    );
    final events = <String>[];
    AirPlayPlaybackContext<int>? restored;

    await const AirPlaySwitchCoordinator().switchAndRestore(
      context: context,
      pauseCurrentPlayback: () async => events.add('pause'),
      switchBackend: () async => events.add('switch'),
      restore: (snapshot) async {
        events.add('restore');
        restored = snapshot;
      },
    );

    expect(events, <String>['pause', 'switch', 'restore']);
    expect(restored?.mediaUrl, context.mediaUrl);
    expect(restored?.selection, 2);
    expect(restored?.position, const Duration(minutes: 18, seconds: 6));
  });
}
