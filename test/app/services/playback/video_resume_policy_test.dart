import 'package:zhenhe/app/services/playback/video_resume_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('只有常规有效播放可以准备暂停续播卡片', () {
    expect(
      VideoResumePolicy.allows(
        initialized: true,
        historyEnabled: true,
        pip: false,
        timedPlayback: false,
        casting: false,
        externalPlayback: false,
      ),
      true,
    );
    for (final key in [
      'initializing',
      'history',
      'pip',
      'timer',
      'cast',
      'airplay',
      'unknown',
    ]) {
      expect(
        VideoResumePolicy.allows(
          initialized: key != 'initializing',
          historyEnabled: key != 'history',
          pip: key == 'pip',
          timedPlayback: key == 'timer',
          casting: key == 'cast',
          externalPlayback: key == 'unknown' ? null : key == 'airplay',
        ),
        false,
        reason: key,
      );
    }
  });
  test('后台系统Play门禁独立于卡片与历史开关', () {
    expect(
      VideoResumePolicy.systemControlsAllowed(
        foreground: false,
        pip: false,
        timedPlayback: false,
        casting: false,
        externalPlayback: false,
      ),
      false,
    );
    expect(
      VideoResumePolicy.systemControlsAllowed(
        foreground: false,
        pip: false,
        timedPlayback: false,
        casting: false,
        externalPlayback: null,
      ),
      false,
    );
    expect(
      VideoResumePolicy.systemControlsAllowed(
        foreground: false,
        pip: true,
        timedPlayback: false,
        casting: false,
        externalPlayback: false,
      ),
      true,
    );
    expect(
      VideoResumePolicy.systemControlsAllowed(
        foreground: false,
        pip: false,
        timedPlayback: true,
        casting: false,
        externalPlayback: false,
      ),
      true,
    );
    expect(
      VideoResumePolicy.systemControlsAllowed(
        foreground: true,
        pip: false,
        timedPlayback: false,
        casting: false,
        externalPlayback: false,
      ),
      true,
    );
  });
  test('电影条目及进度按原片秒数显示', () {
    expect(
      VideoResumePolicy.subtitle('正片', const Duration(seconds: 320)),
      '正片 · 已看 05:20',
    );
    expect(
      VideoResumePolicy.subtitle('第12集', const Duration(hours: 1, seconds: 9)),
      '第12集 · 已看 1:00:09',
    );
    expect(VideoResumePolicy.subtitle('', Duration.zero), '已看 00:00');
  });
}
