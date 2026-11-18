import 'package:zhenhe/app/common/video_player/player_controller.dart';
import 'package:zhenhe/app/services/screen_awake_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  _RecordingController createController({
    DateTime Function()? playbackNow,
    ScreenAwakeService? screenAwake,
  }) {
    final controller = _RecordingController(
      playbackNow: playbackNow,
      screenAwake: screenAwake,
    );
    controller.vodController = _FakePlayer();
    controller.playerState.value = PlayerState.paused;
    controller.videoStateListener();
    addTearDown(controller.sleepTimer.dispose);
    return controller;
  }

  testWidgets('错误事件已清零且未初始化时仍恢复一次，并携带正常进度', (tester) async {
    final controller = createController();
    controller.vodController!.value = const VideoPlayerValue.erroneous('测试错误');
    controller.videoStateListener();
    controller.videoStateListener();
    controller.videoStateListener();
    expect(controller.lastPosition, const Duration(minutes: 10));
    expect(controller.canPublishPlaybackProgress, isFalse);
    await tester.pump(const Duration(seconds: 1));
    expect(controller.requests, [const Duration(minutes: 10)]);
  });

  test('错误页手动重试保留正常进度', () {
    final controller = createController();
    controller.playerState.value = PlayerState.error;
    controller.vodController!.value = const VideoPlayerValue.erroneous('测试错误');
    controller.replay();
    expect(controller.requests, [const Duration(minutes: 10)]);
  });

  test('主动后退后下一次重试使用新的位置', () async {
    final controller = createController();
    expect(await controller.seekPlayback(const Duration(minutes: 5)), isTrue);
    controller.playerState.value = PlayerState.error;
    controller.replay();
    expect(controller.requests, [const Duration(minutes: 5)]);
  });

  testWidgets('断点后低时间戳持续推进超过卡顿阈值，不 seek 或重新加载', (tester) async {
    var now = DateTime(2026, 10, 8);
    final controller = createController(playbackNow: () => now);
    final player = controller.vodController! as _FakePlayer;
    controller.playerState.value = PlayerState.playing;
    for (var second = 0; second <= 24; second += 3) {
      player.value = player.value.copyWith(
        position: Duration(seconds: second),
        isPlaying: true,
      );
      controller.videoStateListener();
      now = now.add(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 3));
    }
    expect(controller.lastPosition, const Duration(minutes: 10));
    expect(controller.canPublishPlaybackProgress, isFalse);
    expect(player.seeks, isEmpty);
    expect(controller.requests, isEmpty);
    player.value = player.value.copyWith(isPlaying: false);
    controller.videoStateListener();
  });

  testWidgets('断点后真正停滞只暂停并显示重试，不向异常位置跳转', (tester) async {
    var now = DateTime(2026, 10, 8);
    final controller = createController(playbackNow: () => now);
    final player = controller.vodController! as _FakePlayer;
    controller.playerState.value = PlayerState.playing;
    player.value = player.value.copyWith(
      position: Duration.zero,
      isPlaying: true,
    );
    controller.videoStateListener();
    for (var i = 0; i < 6; i++) {
      now = now.add(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 3));
    }
    expect(controller.playerState.value, PlayerState.error);
    expect(player.value.isPlaying, isFalse);
    expect(player.seeks, isEmpty);
    expect(controller.lastPosition, const Duration(minutes: 10));
    expect(controller.hasActivePlaybackActivityTimers, isFalse);
  });

  testWidgets('正常时间轴真正卡顿时从原位置恢复一次', (tester) async {
    var now = DateTime(2026, 10, 8);
    final controller = createController(playbackNow: () => now);
    final player = controller.vodController! as _FakePlayer;
    controller.playerState.value = PlayerState.playing;
    player.value = player.value.copyWith(isPlaying: true);
    controller.videoStateListener();
    for (var i = 0; i < 5; i++) {
      now = now.add(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 3));
    }
    expect(player.seeks, [const Duration(minutes: 10)]);
    expect(player.playCount, 1);
    expect(controller.requests, isEmpty);
    player.value = player.value.copyWith(isPlaying: false);
    controller.videoStateListener();
  });

  testWidgets('未经 play 直接开始播放时申请屏幕常亮，暂停后释放', (tester) async {
    final toggles = <bool>[];
    final awake = ScreenAwakeService(
      toggle: (enabled) async => toggles.add(enabled),
      isEnabled: () async => false,
    );
    final controller = createController(screenAwake: awake);
    final player = controller.vodController! as _FakePlayer;
    controller.playerState.value = PlayerState.playing;

    player.value = player.value.copyWith(isPlaying: true);
    controller.videoStateListener();
    await tester.pump(Duration.zero);
    expect(awake.isRequested, isTrue);
    expect(toggles, [true]);

    player.value = player.value.copyWith(isPlaying: false);
    controller.videoStateListener();
    await tester.pump(Duration.zero);
    expect(awake.isRequested, isFalse);
    expect(toggles, [true, false]);
  });
}

class _RecordingController extends PlayerController {
  _RecordingController({super.playbackNow, ScreenAwakeService? screenAwake})
    : super(
        playerTypeProvider: () => 1,
        screenAwakeService: screenAwake ?? _NoopScreenAwake(),
      );
  final requests = <Duration>[];

  @override
  Future<void> playChange({
    required int index,
    Duration position = Duration.zero,
    bool isRetry = false,
    bool resetErrorRetry = true,
  }) async {
    requests.add(position);
  }
}

class _FakePlayer extends VideoPlayerController {
  _FakePlayer() : super.networkUrl(Uri.parse('https://example.com/test.m3u8')) {
    value = const VideoPlayerValue(
      duration: Duration(minutes: 20),
      position: Duration(minutes: 10),
      isInitialized: true,
    );
  }

  final seeks = <Duration>[];
  int playCount = 0;

  @override
  Future<Duration?> get position async => value.position;

  @override
  Future<void> play() async {
    playCount++;
    value = value.copyWith(isPlaying: true);
  }

  @override
  Future<void> pause() async {
    value = value.copyWith(isPlaying: false);
  }

  @override
  Future<void> seekTo(Duration target) async {
    seeks.add(target);
    value = value.copyWith(position: target);
  }
}

class _NoopScreenAwake extends ScreenAwakeService {
  @override
  Future<void> setOwner(String owner, {required bool enabled}) async {}

  @override
  Future<void> reconcile() async {}
}
