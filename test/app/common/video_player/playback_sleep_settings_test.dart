import 'package:zhenhe/app/common/video_player/playback_sleep_settings.dart';
import 'package:zhenhe/app/common/video_player/playback_sleep_timer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  PlaybackSleepTimer createTimer() {
    return PlaybackSleepTimer(
      tickerFactory: (_, __) => _NoopTicker(),
      onExpired: (_) async {},
    );
  }

  Widget buildSubject({
    required PlaybackSleepTimer timer,
    required Future<bool> Function(Duration duration) onDurationSelected,
    required Future<bool> Function() onEndOfEpisodeSelected,
    required Future<void> Function() onCancel,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: PlaybackSleepSettings(
            timer: timer,
            onDurationSelected: onDurationSelected,
            onEndOfEpisodeSelected: onEndOfEpisodeSelected,
            onCancel: onCancel,
          ),
        ),
      ),
    );
  }

  testWidgets('预设时长会激活并显示剩余时间', (tester) async {
    final timer = createTimer();
    addTearDown(timer.dispose);

    await tester.pumpWidget(
      buildSubject(
        timer: timer,
        onDurationSelected: (duration) async {
          timer.startDuration(duration, playbackGeneration: 1);
          return true;
        },
        onEndOfEpisodeSelected: () async => true,
        onCancel: () async => timer.cancel(),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('sleepPreset30')));
    await tester.pump();

    expect(timer.mode, PlaybackSleepMode.deadline);
    expect(timer.remaining.inMinutes, 29);
    expect(find.text('30:00'), findsOneWidget);
    expect(find.byKey(const ValueKey('sleepTimerActiveIndicator')), findsOne);
    expect(find.byKey(const ValueKey('sleepTimerCancel')), findsOne);
  });

  testWidgets('看完本集会替换固定时长定时', (tester) async {
    final timer = createTimer();
    addTearDown(timer.dispose);

    await tester.pumpWidget(
      buildSubject(
        timer: timer,
        onDurationSelected: (duration) async {
          timer.startDuration(duration, playbackGeneration: 1);
          return true;
        },
        onEndOfEpisodeSelected: () async {
          timer.startEndOfEpisode(playbackGeneration: 1);
          return true;
        },
        onCancel: () async => timer.cancel(),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('sleepPreset15')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('sleepEndOfEpisode')));
    await tester.pump();

    expect(timer.mode, PlaybackSleepMode.endOfEpisode);
    expect(find.text('本集结束后关闭'), findsOne);
  });

  testWidgets('自定义时长限制为 1 到 180 分钟', (tester) async {
    final timer = createTimer();
    addTearDown(timer.dispose);
    Duration? selectedDuration;

    await tester.pumpWidget(
      buildSubject(
        timer: timer,
        onDurationSelected: (duration) async {
          selectedDuration = duration;
          timer.startDuration(duration, playbackGeneration: 1);
          return true;
        },
        onEndOfEpisodeSelected: () async => true,
        onCancel: () async => timer.cancel(),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('sleepCustomDuration')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('sleepCustomMinutesInput')),
      '181',
    );
    await tester.tap(find.byKey(const ValueKey('sleepCustomConfirm')));
    await tester.pump();

    expect(find.text('请输入 1–180 分钟'), findsWidgets);
    expect(selectedDuration, isNull);

    await tester.enterText(
      find.byKey(const ValueKey('sleepCustomMinutesInput')),
      '45',
    );
    await tester.tap(find.byKey(const ValueKey('sleepCustomConfirm')));
    await tester.pumpAndSettle();

    expect(selectedDuration, const Duration(minutes: 45));
    expect(timer.isActive, isTrue);
  });

  testWidgets('媒体会话初始化失败时不显示虚假启用状态', (tester) async {
    final timer = createTimer();
    addTearDown(timer.dispose);

    await tester.pumpWidget(
      buildSubject(
        timer: timer,
        onDurationSelected: (_) async => false,
        onEndOfEpisodeSelected: () async => false,
        onCancel: () async => timer.cancel(),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('sleepPreset60')));
    await tester.pump();

    expect(timer.isActive, isFalse);
    expect(find.text('当前设备无法开启锁屏播放'), findsOne);
    expect(
      find.byKey(const ValueKey('sleepTimerActiveIndicator')),
      findsNothing,
    );
  });
}

class _NoopTicker implements PlaybackSleepTicker {
  @override
  void cancel() {}
}
