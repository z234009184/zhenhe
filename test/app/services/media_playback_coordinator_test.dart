import 'package:audio_service/audio_service.dart';
import 'package:zhenhe/app/services/media_playback_coordinator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('短剧后台隐藏系统控制且拒绝 Play，保留互斥所有权', () async {
    final switcher = SwitchAudioHandler();
    final coordinator = MediaPlaybackCoordinator(
      isMobilePlatform: true,
      handlerInitializer: () async => switcher,
      audioSessionInitializer: () async {},
    );
    final owners = <String?>[];
    final subscription = coordinator.videoOwnerStream.listen(owners.add);
    final video = _PolicyVideoDelegate('shortplay');
    await coordinator.initialize();
    await coordinator.activateVideo(video);
    final handler = switcher.inner as VideoMediaAudioHandler;
    video.systemControlsEnabled = false;
    coordinator.syncVideo('shortplay');
    await handler.play();
    expect(video.playCount, 0);
    expect(coordinator.activeVideoOwnerId, 'shortplay');
    expect(handler.mediaItem.value, isNull);
    expect(
      handler.playbackState.value.processingState,
      AudioProcessingState.idle,
    );
    expect(handler.playbackState.value.controls, isEmpty);
    video.systemControlsEnabled = true;
    coordinator.syncVideo('shortplay');
    await handler.play();
    expect(video.playCount, 1);
    expect(handler.mediaItem.value?.title, '测试视频');
    await coordinator.activateMusic(_FakeMusicHandler());
    await Future<void>.delayed(Duration.zero);
    expect(owners, ['shortplay', null]);
    await subscription.cancel();
    coordinator.onClose();
  });

  test('视频所有权变化可观察，音乐和阅读切换仍保持系统控制', () async {
    final switcher = SwitchAudioHandler();
    final coordinator = MediaPlaybackCoordinator(
      isMobilePlatform: true,
      handlerInitializer: () async => switcher,
      audioSessionInitializer: () async {},
    );
    final owners = <String?>[];
    final subscription = coordinator.videoOwnerStream.listen(owners.add);
    await coordinator.initialize();
    await coordinator.activateVideo(_FakeVideoDelegate('first'));
    await coordinator.activateVideo(_FakeVideoDelegate('second'));
    final audiobook = _FakeMusicHandler();
    await coordinator.activateAudiobook(audiobook);
    expect(switcher.inner, same(audiobook));
    await coordinator.activateVideo(_FakeVideoDelegate('third'));
    final speech = _FakeMusicHandler();
    await coordinator.activateTts(speech);
    expect(switcher.inner, same(speech));
    await coordinator.activateVideo(_FakeVideoDelegate('fourth'));
    await coordinator.deactivateVideo('fourth');
    await Future<void>.delayed(Duration.zero);
    expect(owners, ['first', 'second', null, 'third', null, 'fourth', null]);
    await subscription.cancel();
    coordinator.onClose();
  });

  test('移动端初始化失败时拒绝激活视频', () async {
    final coordinator = MediaPlaybackCoordinator(
      isMobilePlatform: true,
      handlerInitializer: () async => throw StateError('init failed'),
      audioSessionInitializer: () async {},
    );

    await coordinator.initialize();

    expect(coordinator.isReady, isFalse);
    expect(
      await coordinator.activateVideo(_FakeVideoDelegate('video')),
      isFalse,
    );
  });

  test('视频媒体处理器转发播放暂停 seek 和任务移除', () async {
    final delegate = _FakeVideoDelegate('video');
    final handler = VideoMediaAudioHandler(delegate);

    await handler.play();
    await handler.seek(const Duration(seconds: 20));
    await handler.pause();
    await handler.onTaskRemoved();

    expect(delegate.playCount, 1);
    expect(delegate.pauseCount, 1);
    expect(delegate.position, const Duration(seconds: 20));
    expect(delegate.stopCount, 1);
    expect(
      handler.playbackState.value.processingState,
      AudioProcessingState.idle,
    );
  });

  test('切换视频所有者会停止旧委托且只同步当前所有者', () async {
    final switcher = SwitchAudioHandler();
    final coordinator = MediaPlaybackCoordinator(
      isMobilePlatform: true,
      handlerInitializer: () async => switcher,
      audioSessionInitializer: () async {},
    );
    final first = _FakeVideoDelegate('first');
    final second = _FakeVideoDelegate('second');
    await coordinator.initialize();

    expect(await coordinator.activateVideo(first), isTrue);
    expect(await coordinator.activateVideo(second), isTrue);

    expect(first.stopCount, 1);
    expect(coordinator.activeVideoOwnerId, 'second');
    coordinator.syncVideo('first');
    coordinator.syncVideo('second');
  });

  test('同一视频所有者重新设置时复用媒体处理器并更新剧集信息', () async {
    final switcher = SwitchAudioHandler();
    final coordinator = MediaPlaybackCoordinator(
      isMobilePlatform: true,
      handlerInitializer: () async => switcher,
      audioSessionInitializer: () async {},
    );
    final video = _FakeVideoDelegate('video');
    await coordinator.initialize();
    await coordinator.activateVideo(video);
    final handler = switcher.inner as VideoMediaAudioHandler;

    video.title = '测试视频 第 2 集';
    await coordinator.activateVideo(video);

    expect(switcher.inner, same(handler));
    expect(handler.mediaItem.value?.title, '测试视频 第 2 集');
    expect(video.stopCount, 0);
  });

  test('音乐和视频通过同一个 SwitchAudioHandler 切换', () async {
    final switcher = SwitchAudioHandler();
    final music = _FakeMusicHandler();
    final coordinator = MediaPlaybackCoordinator(
      isMobilePlatform: true,
      handlerInitializer: () async => switcher,
      audioSessionInitializer: () async {},
    );
    await coordinator.initialize();

    expect(await coordinator.activateMusic(music), isTrue);
    expect(switcher.inner, same(music));

    final video = _FakeVideoDelegate('video');
    expect(await coordinator.activateVideo(video), isTrue);
    expect(switcher.inner, isA<VideoMediaAudioHandler>());
    expect(music.pauseCount, 1);

    expect(await coordinator.activateMusic(music), isTrue);
    expect(video.stopCount, 1);
    expect(switcher.inner, same(music));

    await coordinator.deactivateMusic(music);
    expect(switcher.inner, isA<BaseAudioHandler>());
  });

  test('文字朗读与音乐、视频、有声书互斥并切换系统控制', () async {
    final switcher = SwitchAudioHandler();
    final coordinator = MediaPlaybackCoordinator(
      isMobilePlatform: true,
      handlerInitializer: () async => switcher,
      audioSessionInitializer: () async {},
    );
    final music = _FakeMusicHandler();
    final speech = _FakeMusicHandler();
    final audiobook = _FakeMusicHandler();
    final video = _FakeVideoDelegate('video');
    await coordinator.initialize();

    await coordinator.activateMusic(music);
    music.playbackState.add(music.playbackState.value.copyWith(playing: true));
    expect(await coordinator.activateTts(speech), isTrue);
    expect(music.pauseCount, 1);
    expect(switcher.inner, same(speech));

    await coordinator.activateVideo(video);
    expect(speech.pauseCount, 1);
    expect(switcher.inner, isA<VideoMediaAudioHandler>());

    await coordinator.activateTts(speech);
    expect(video.stopCount, 1);
    await coordinator.activateAudiobook(audiobook);
    expect(speech.pauseCount, 2);
    expect(switcher.inner, same(audiobook));

    await coordinator.activateTts(speech);
    expect(audiobook.pauseCount, 1);
    await coordinator.deactivateTts(speech);
    expect(switcher.inner, isA<BaseAudioHandler>());
  });

  test('未播放的音乐处理器不会阻止文字朗读启动', () async {
    final coordinator = MediaPlaybackCoordinator(isMobilePlatform: false);
    final idleMusic = _FailingPauseHandler();
    coordinator.registerMusicHandler(idleMusic);
    await coordinator.initialize();
    expect(await coordinator.activateTts(_FakeMusicHandler()), isTrue);
    expect(idleMusic.pauseCount, 0);
  });

  test('任务被划掉后解除视频委托并清理媒体状态', () async {
    final switcher = SwitchAudioHandler();
    final coordinator = MediaPlaybackCoordinator(
      isMobilePlatform: true,
      handlerInitializer: () async => switcher,
      audioSessionInitializer: () async {},
    );
    final video = _FakeVideoDelegate('video');
    await coordinator.initialize();
    await coordinator.activateVideo(video);

    final handler = switcher.inner as VideoMediaAudioHandler;
    await handler.onTaskRemoved();

    expect(video.stopCount, 1);
    expect(coordinator.activeVideoOwnerId, isNull);
    expect(switcher.inner, isA<BaseAudioHandler>());
  });
}

class _FakeMusicHandler extends BaseAudioHandler {
  int pauseCount = 0;

  @override
  Future<void> pause() async {
    pauseCount++;
  }
}

class _FailingPauseHandler extends BaseAudioHandler {
  int pauseCount = 0;

  @override
  Future<void> pause() async {
    pauseCount++;
    throw StateError('未播放的音乐处理器不可暂停');
  }
}

class _FakeVideoDelegate implements VideoMediaPlaybackDelegate {
  _FakeVideoDelegate(this.ownerId);

  @override
  final String ownerId;

  String title = '测试视频';

  @override
  VideoMediaMetadata get metadata =>
      VideoMediaMetadata(id: ownerId, title: title);

  @override
  bool isPlaying = false;

  @override
  Duration position = Duration.zero;

  @override
  Duration duration = const Duration(minutes: 1);

  @override
  Duration bufferedPosition = Duration.zero;

  @override
  double speed = 1;

  int playCount = 0;
  int pauseCount = 0;
  int stopCount = 0;

  @override
  Future<void> play() async {
    playCount++;
    isPlaying = true;
  }

  @override
  Future<void> pause() async {
    pauseCount++;
    isPlaying = false;
  }

  @override
  Future<void> seek(Duration position) async {
    this.position = position;
  }

  @override
  Future<void> onSystemStopRequested() async {
    stopCount++;
    isPlaying = false;
  }
}

class _PolicyVideoDelegate extends _FakeVideoDelegate
    implements VideoSystemControlPolicy {
  _PolicyVideoDelegate(super.ownerId);

  @override
  bool systemControlsEnabled = true;
}
