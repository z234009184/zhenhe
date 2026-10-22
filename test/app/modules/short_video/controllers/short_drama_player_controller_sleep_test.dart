import 'package:zhenhe/app/modules/short_video/controllers/short_drama_player_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('看完本集优先消费定时并阻止自动下一集回调', () async {
    final controller = ShortDramaPlayerController();
    addTearDown(controller.sleepTimer.dispose);
    var finishedCount = 0;
    controller.onVideoFinished = () => finishedCount++;

    expect(await controller.startSleepAtEpisodeEnd(), isTrue);
    await controller.handleVideoFinishedForTesting(0);

    expect(controller.sleepTimer.isActive, isFalse);
    expect(finishedCount, 0);

    await controller.handleVideoFinishedForTesting(0);
    expect(finishedCount, 1);
  });

  test('短剧未播放时不存在进度 Timer', () {
    final controller = ShortDramaPlayerController();
    addTearDown(controller.sleepTimer.dispose);

    expect(controller.hasActiveProgressTimer, isFalse);
  });
}
