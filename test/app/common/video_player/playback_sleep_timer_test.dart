import 'package:zhenhe/app/common/video_player/playback_sleep_timer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime now;
  late _FakeTickerFactory tickerFactory;
  late List<PlaybackSleepTrigger> triggers;
  late PlaybackSleepTimer timer;

  setUp(() {
    now = DateTime(2026, 7, 19, 22);
    tickerFactory = _FakeTickerFactory();
    triggers = <PlaybackSleepTrigger>[];
    timer = PlaybackSleepTimer(
      now: () => now,
      tickerFactory: tickerFactory.call,
      onExpired: (trigger) async => triggers.add(trigger),
    );
  });

  tearDown(() => timer.dispose());

  test('固定时长使用绝对截止时间且重新设置会替换旧定时', () {
    timer.startDuration(const Duration(minutes: 30), playbackGeneration: 1);
    expect(timer.deadline, DateTime(2026, 7, 19, 22, 30));

    now = now.add(const Duration(minutes: 5));
    timer.startDuration(const Duration(minutes: 15), playbackGeneration: 2);

    expect(timer.deadline, DateTime(2026, 7, 19, 22, 20));
    expect(tickerFactory.tickers.first.cancelled, isTrue);
    expect(timer.remaining, const Duration(minutes: 15));
  });

  test('暂停或未触发周期回调不会延长现实时间倒计时', () async {
    timer.startDuration(const Duration(minutes: 15), playbackGeneration: 1);
    now = now.add(const Duration(minutes: 16));

    await timer.reconcile();

    expect(triggers, [PlaybackSleepTrigger.deadline]);
    expect(timer.mode, PlaybackSleepMode.off);
  });

  test('多个到期入口只执行一次到期动作', () async {
    timer.startDuration(const Duration(minutes: 15), playbackGeneration: 1);
    now = now.add(const Duration(minutes: 15));

    await Future.wait([timer.reconcile(), timer.reconcile()]);
    tickerFactory.latest.fire();
    await Future<void>.delayed(Duration.zero);

    expect(triggers, [PlaybackSleepTrigger.deadline]);
  });

  test('看完本集只消费当前播放代次的完成事件', () async {
    timer.startEndOfEpisode(playbackGeneration: 3);

    expect(
      await timer.consumeEpisodeCompletion(playbackGeneration: 2),
      isFalse,
    );
    expect(timer.isActive, isTrue);
    expect(await timer.consumeEpisodeCompletion(playbackGeneration: 3), isTrue);
    expect(triggers, [PlaybackSleepTrigger.endOfEpisode]);
  });

  test('看完本集会跟随更新后的当前播放代次', () async {
    timer.startEndOfEpisode(playbackGeneration: 1);
    timer.updatePlaybackGeneration(2);

    expect(
      await timer.consumeEpisodeCompletion(playbackGeneration: 1),
      isFalse,
    );
    expect(await timer.consumeEpisodeCompletion(playbackGeneration: 2), isTrue);
  });

  test('取消和销毁会停止 ticker 且不触发到期', () {
    timer.startDuration(const Duration(minutes: 15), playbackGeneration: 1);
    final ticker = tickerFactory.latest;

    timer.cancel();
    timer.dispose();
    ticker.fire();

    expect(ticker.cancelled, isTrue);
    expect(triggers, isEmpty);
    expect(timer.mode, PlaybackSleepMode.off);
  });

  test('自定义时长限制为 1 到 180 分钟', () {
    expect(
      () => timer.startDuration(
        const Duration(seconds: 59),
        playbackGeneration: 1,
      ),
      throwsRangeError,
    );
    expect(
      () => timer.startDuration(
        const Duration(minutes: 181),
        playbackGeneration: 1,
      ),
      throwsRangeError,
    );
  });
}

class _FakeTickerFactory {
  final List<_FakeTicker> tickers = <_FakeTicker>[];

  _FakeTicker call(Duration _, void Function() callback) {
    final ticker = _FakeTicker(callback);
    tickers.add(ticker);
    return ticker;
  }

  _FakeTicker get latest => tickers.last;
}

class _FakeTicker implements PlaybackSleepTicker {
  _FakeTicker(this.callback);

  final void Function() callback;
  bool cancelled = false;

  void fire() {
    if (!cancelled) callback();
  }

  @override
  void cancel() => cancelled = true;
}
