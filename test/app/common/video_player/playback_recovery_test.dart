import 'dart:async';

import 'package:zhenhe/app/common/video_player/playback_recovery.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  VideoPlayerValue sample(int seconds, {int duration = 1200}) =>
      VideoPlayerValue(
        duration: Duration(seconds: duration),
        position: Duration(seconds: seconds),
        isInitialized: true,
        isPlaying: true,
      );

  test('错误清零和无效时长不能覆盖正常进度', () {
    final progress = PlaybackProgress();
    progress.observe(sample(600));
    progress.observe(const VideoPlayerValue.erroneous('测试错误'));
    progress.observe(sample(0, duration: 0));
    expect(progress.position, const Duration(seconds: 600));
    expect(progress.duration, const Duration(seconds: 1200));
  });

  test('时间戳回退后持续播放也不能覆盖正片位置，恢复原时间轴后解除保护', () {
    final progress = PlaybackProgress();
    progress.observe(sample(600));
    progress.observe(sample(0));
    progress.observe(sample(1));
    progress.observe(sample(20));
    expect(progress.hasDiscontinuity, isTrue);
    expect(progress.position, const Duration(seconds: 600));
    progress.observe(sample(601));
    expect(progress.hasDiscontinuity, isFalse);
    expect(progress.position, const Duration(seconds: 601));
  });

  test('主动后退和拖回零点建立新的进度基准', () {
    final progress = PlaybackProgress();
    progress.observe(sample(600));
    progress.acceptSeek(const Duration(seconds: 300));
    progress.observe(sample(301));
    expect(progress.position, const Duration(seconds: 301));
    expect(progress.hasDiscontinuity, isFalse);
    progress.acceptSeek(Duration.zero);
    progress.observe(sample(0));
    expect(progress.position, Duration.zero);
  });

  test('新剧集不继承上一集的恢复位置', () {
    final progress = PlaybackProgress();
    progress.observe(sample(600));
    progress.reset();
    progress.observe(sample(1));
    expect(progress.position, const Duration(seconds: 1));
  });

  test('同一会话只能启动一个恢复任务，取消后不能再启动', () {
    final session = PlaybackRecoverySession();
    expect(session.beginRecovery(), isTrue);
    expect(session.beginRecovery(), isFalse);
    session.cancel();
    expect(session.beginRecovery(), isFalse);
  });

  test('等待有效时长后才定位并播放', () async {
    final player = _FakePlayer()..value = sample(0, duration: 0);
    final session = PlaybackRecoverySession();
    final restore = resumePlaybackAt(
      player,
      const Duration(seconds: 600),
      session,
    );
    await Future<void>.delayed(Duration.zero);
    expect(player.seeks, isEmpty);
    expect(player.playCount, 0);
    player.value = sample(0);
    await restore;
    expect(player.seeks, [const Duration(seconds: 600)]);
    expect(player.playCount, 1);
  });

  test('时长始终过短时恢复失败，绝不从头播放', () async {
    final player = _FakePlayer()..value = sample(0, duration: 30);
    await expectLater(
      resumePlaybackAt(
        player,
        const Duration(seconds: 600),
        PlaybackRecoverySession(),
        timeout: const Duration(milliseconds: 30),
      ),
      throwsA(isA<TimeoutException>()),
    );
    expect(player.seeks, isEmpty);
    expect(player.playCount, 0);
  });

  test('seek 的乐观状态不等于内核定位成功', () async {
    final player = _FakePlayer()
      ..value = sample(0)
      ..completeNativeSeek = false;
    await expectLater(
      resumePlaybackAt(
        player,
        const Duration(seconds: 600),
        PlaybackRecoverySession(),
        timeout: const Duration(milliseconds: 30),
      ),
      throwsA(isA<TimeoutException>()),
    );
    expect(player.value.position, const Duration(seconds: 600));
    expect(player.playCount, 0);
  });

  test('等待时长时切集或退出立即取消，迟到状态不能恢复播放', () async {
    final player = _FakePlayer()..value = sample(0, duration: 0);
    final session = PlaybackRecoverySession();
    final restore = resumePlaybackAt(
      player,
      const Duration(seconds: 600),
      session,
    );
    final expectation = expectLater(
      restore,
      throwsA(isA<PlaybackRecoveryCancelled>()),
    );
    session.cancel();
    await expectation;
    player.value = sample(0);
    expect(player.seeks, isEmpty);
    expect(player.playCount, 0);
  });

  test('定位尚未返回时取消，旧 Future 完成不能重新播放', () async {
    final player = _FakePlayer()..value = sample(0);
    player.seekGate = Completer<void>();
    final session = PlaybackRecoverySession();
    final restore = resumePlaybackAt(
      player,
      const Duration(seconds: 600),
      session,
    );
    final expectation = expectLater(
      restore,
      throwsA(isA<PlaybackRecoveryCancelled>()),
    );
    await player.seekStarted.future;
    session.cancel();
    await expectation;
    player.seekGate!.complete();
    await Future<void>.delayed(Duration.zero);
    expect(player.playCount, 0);
  });
}

class _FakePlayer extends VideoPlayerController {
  _FakePlayer() : super.networkUrl(Uri.parse('https://example.com/test.m3u8'));

  final seeks = <Duration>[];
  final seekStarted = Completer<void>();
  Completer<void>? seekGate;
  bool completeNativeSeek = true;
  Duration nativePosition = Duration.zero;
  int playCount = 0;

  @override
  Future<void> pause() async {}

  @override
  Future<void> seekTo(Duration position) async {
    seeks.add(position);
    value = value.copyWith(position: position);
    if (!seekStarted.isCompleted) seekStarted.complete();
    await seekGate?.future;
    if (completeNativeSeek) nativePosition = position;
  }

  @override
  Future<Duration?> get position async => nativePosition;

  @override
  Future<void> play() async {
    playCount++;
  }
}
