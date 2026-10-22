import 'package:zhenhe/app/services/hls_ad_filter/playback_timeline.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final map = PlaybackTimeline(
    originalDuration: const Duration(microseconds: 1411810166),
    ranges: [
      RemovedHlsRange(
        const Duration(microseconds: 301342703),
        const Duration(microseconds: 327102703),
      ),
    ],
  );
  test('旧历史广告之后转换一次，反向保存保持原位置', () {
    expect(
      map.toPlayback(const Duration(seconds: 360)),
      const Duration(milliseconds: 334240),
    );
    expect(
      map.toSource(const Duration(milliseconds: 334240)),
      const Duration(seconds: 360),
    );
    expect(
      map.toPlayback(const Duration(minutes: 4)),
      const Duration(minutes: 4),
    );
  });
  test('广告内映射到正片衔接点，逆向选择广告之后', () {
    expect(
      map.toPlayback(const Duration(seconds: 310)),
      const Duration(microseconds: 301342703),
    );
    expect(
      map.toSource(const Duration(microseconds: 301342703)),
      const Duration(microseconds: 327102703),
    );
    expect(map.containsRemovedSource(const Duration(seconds: 310)), isTrue);
    expect(
      map.containsRemovedSource(const Duration(microseconds: 327102703)),
      isFalse,
    );
    expect(
      map.toSource(const Duration(microseconds: 301342702)),
      const Duration(microseconds: 301342702),
    );
  });
  test('多个区间累计而非固定减时', () {
    final multiple = PlaybackTimeline(
      originalDuration: const Duration(seconds: 100),
      ranges: [
        RemovedHlsRange(
          const Duration(seconds: 10),
          const Duration(seconds: 15),
        ),
        RemovedHlsRange(
          const Duration(seconds: 30),
          const Duration(seconds: 33),
        ),
      ],
    );
    expect(
      multiple.toPlayback(const Duration(seconds: 32)),
      const Duration(seconds: 25),
    );
    expect(
      multiple.toSource(const Duration(seconds: 25)),
      const Duration(seconds: 33),
    );
    expect(
      multiple.toPlayback(const Duration(seconds: 100)),
      const Duration(seconds: 92),
    );
    expect(
      multiple.toSource(const Duration(seconds: 92)),
      const Duration(seconds: 100),
    );
  });
  test('未过滤流采用恒等映射，包括未知总时长', () {
    const identity = PlaybackTimeline.identity();
    expect(
      identity.toSource(const Duration(minutes: 6)),
      const Duration(minutes: 6),
    );
    expect(
      identity.toPlayback(const Duration(minutes: 6)),
      const Duration(minutes: 6),
    );
  });
}
