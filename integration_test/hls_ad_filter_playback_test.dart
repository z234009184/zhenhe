import 'package:zhenhe/app/services/hls_ad_filter/hls_playback_preparer.dart';
import 'package:zhenhe/app/utils/app_constants.dart';
import 'package:zhenhe/app/utils/video_request_headers.dart';
import 'package:zhenhe/app_session.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:video_player/video_player.dart';

// 显式提供公网测试片源才运行，不在仓库记录用户播放地址或初始化账号服务。
// 真机运行前必须核对安装签名，Flutter 遇到签名冲突可能自动卸载旧应用。
const sampleUrl = String.fromEnvironment('HLS_AD_FILTER_SAMPLE_URL');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  for (final type in [
    AppConstants.playerTypeStandard,
    AppConstants.playerTypeFVP,
    AppConstants.playerTypeMediaKit,
  ]) {
    testWidgets('后端$type播放过滤列表并跨越广告衔接点', (tester) async {
      final dio = Dio();
      PreparedHlsPlayback? media;
      VideoPlayerController? controller;
      try {
        media = await HlsPlaybackPreparer(
          dio: dio,
        ).prepare(sampleUrl, headers: VideoRequestHeaders.forUrl(sampleUrl));
        expect(
          media.isFiltered,
          isTrue,
          reason: '片源必须命中完整注入规则，准备错误分类：${media.preparationFailure}',
        );
        app = AppSession();
        app.playerType.value = type;
        app.switchPlayer();
        controller = VideoPlayerController.networkUrl(
          media.playbackUri,
          httpHeaders: media.headers,
        );
        var initialized = false;
        Object? failure;
        final initializing = controller.initialize().then<void>(
          (_) => initialized = true,
          onError: (Object error) {
            failure = error;
            initialized = true;
          },
        );
        await (() async {
          while (!initialized) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        })().timeout(const Duration(seconds: 30));
        await initializing;
        if (failure != null) throw failure!;
        await controller.setVolume(0);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 320,
                  height: 180,
                  child: VideoPlayer(controller),
                ),
              ),
            ),
          ),
        );
        expect(
          controller.value.duration.inMilliseconds,
          closeTo(media.timeline.playbackDuration.inMilliseconds, 1000),
        );
        final join = media.timeline.toPlayback(
          media.timeline.ranges.first.start,
        );
        await controller.seekTo(join - const Duration(milliseconds: 1500));
        await controller.play();
        final watch = Stopwatch()..start();
        var crossed = false;
        while (watch.elapsed < const Duration(seconds: 20)) {
          await tester.pump(const Duration(milliseconds: 100));
          expect(controller.value.hasError, isFalse);
          final position = await controller.position;
          if (position != null &&
              position > join + const Duration(seconds: 2)) {
            crossed = true;
            break;
          }
        }
        expect(crossed, isTrue, reason: '广告前起播后必须直接经过正片衔接点');
      } finally {
        await controller?.pause();
        await tester.pumpWidget(const SizedBox.shrink());
        await controller?.dispose();
        await media?.release();
        dio.close(force: true);
      }
    }, skip: sampleUrl.isEmpty);
  }
}
