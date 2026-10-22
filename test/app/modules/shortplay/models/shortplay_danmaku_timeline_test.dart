import 'package:zhenhe/app/data/shortplay/shortplay_danmaku.dart';
import 'package:zhenhe/app/modules/shortplay/models/shortplay_danmaku_timeline.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('动画基于媒体时间，暂停缓冲冻结，倍速与跳转重新对齐', () {
    final clock = ShortplayDanmakuClock();
    clock.sync(positionMs: 1000, playing: true, speed: 1, nowMs: 0);
    expect(clock.positionAt(250), 1250);
    clock.sync(positionMs: 1250, playing: false, speed: 1, nowMs: 250);
    expect(clock.positionAt(1250), 1250);
    clock.sync(positionMs: 1250, playing: true, speed: 2, nowMs: 1250);
    expect(clock.positionAt(1500), 1750);
    clock.sync(positionMs: 40000, playing: true, speed: 2, nowMs: 1500);
    expect(clock.positionAt(1600), 40200);
    clock.sync(positionMs: 1000, playing: true, speed: .5, nowMs: 1600);
    expect(clock.positionAt(1800), 1100);
    expect(clock.positionAt(5000), 1300); // 原生进度停止后只允许有界插值。
  });
  test('真实时间出现、暂停位置不漂移、倒拖可重现，密集评论不推迟到错误时间', () {
    final timeline = ShortplayDanmakuTimeline(
      comments: [
        for (var i = 0; i < 5; i++)
          ShortplayDanmakuComment(id: '$i', text: '字', offsetMs: 1000),
        const ShortplayDanmakuComment(id: 'later', text: '长评论', offsetMs: 5000),
      ],
      viewWidth: 300,
      measure: (_) => 60,
      tracks: 3,
    );
    expect(timeline.framesAt(999), isEmpty);
    final frames = timeline.framesAt(1000);
    expect(frames.length, 3);
    expect(frames.first.x, 300);
    expect(timeline.framesAt(4000).first.x, 156);
    expect(timeline.framesAt(4000).first.x, 156);
    expect(timeline.framesAt(7000).first.comment.id, '0');
    expect(timeline.framesAt(1000).first.x, 300);
    expect(timeline.framesAt(12500), isEmpty);
  });
}
