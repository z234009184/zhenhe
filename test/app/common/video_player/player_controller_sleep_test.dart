import 'package:zhenhe/app/common/video_player/player_controller.dart';
import 'package:zhenhe/app/services/picture_in_picture_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pipChannel = MethodChannel('zhenhe/pip');

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pipChannel, null);
  });

  test('普通影视看完本集到期会停止 PiP 并保持暂停', () async {
    var stopPictureInPictureCount = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pipChannel, (call) async {
          if (call.method == 'stopPictureInPicture') {
            stopPictureInPictureCount++;
            return true;
          }
          return false;
        });

    final controller = PlayerController(playerTypeProvider: () => 0);
    addTearDown(controller.sleepTimer.dispose);
    controller.pictureInPictureState.value = PictureInPictureState.active;

    expect(await controller.startSleepAtEpisodeEnd(), isTrue);
    expect(
      await controller.consumeSleepEpisodeCompletion(
        playbackGeneration: controller.playbackGeneration,
      ),
      isTrue,
    );

    expect(stopPictureInPictureCount, 1);
    expect(controller.sleepTimer.isActive, isFalse);
    expect(controller.playerState.value, PlayerState.paused);
  });

  test('普通播放器未播放时不存在高频活动 Timer', () {
    final controller = PlayerController(playerTypeProvider: () => 0);
    addTearDown(controller.sleepTimer.dispose);

    expect(controller.hasActivePlaybackActivityTimers, isFalse);
  });
}
