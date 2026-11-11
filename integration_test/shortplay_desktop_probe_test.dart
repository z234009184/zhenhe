import 'dart:io';

import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_device.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_shortplay_api.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_transport.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';
import 'package:integration_test/integration_test.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

/// 显式运行的真实源探针，不进入普通单元测试，不持久化媒体地址或内容密钥。
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('桌面真实加密短剧首帧、音轨、进度与拖动', (tester) async {
    MediaKit.ensureInitialized(
      libmpv: Platform.isMacOS ? '@rpath/Mpv.framework/Versions/A/Mpv' : null,
    );
    final temp = await Directory.systemTemp.createTemp('shortplay-desktop-');
    final box = GetStorage('desktop_probe', temp.path);
    await box.initStorage;
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 12),
        receiveTimeout: const Duration(seconds: 12),
      ),
    );
    // 只记录阶段和响应长度，禁止输出签名 URL、匿名身份、响应正文或密钥。
    dio.interceptors.add(
      InterceptorsWrapper(
        onResponse: (response, handler) {
          debugPrint(
            '取流探针：${response.requestOptions.method} '
            '${response.requestOptions.uri.path} HTTP ${response.statusCode} '
            '字符数=${response.data is String ? (response.data as String).length : 0}',
          );
          handler.next(response);
        },
      ),
    );
    final api = HongguoShortplayApi(
      transport: HongguoTransport(
        dio: dio,
        device: HongguoDevice(storage: box),
      ),
    );
    final player = Player(
      configuration: const PlayerConfiguration(logLevel: MPVLogLevel.error),
    );
    final video = VideoController(player);
    addTearDown(() async {
      api.dispose();
      await player.dispose();
      await box.erase();
      await temp.delete(recursive: true);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Video(controller: video, controls: NoVideoControls),
        ),
      ),
    );
    await tester.pump();
    const fixedVideo = String.fromEnvironment('HONGGUO_PROBE_VIDEO_ID');
    late ShortplayEpisode episode;
    if (fixedVideo.isNotEmpty) {
      episode = const ShortplayEpisode(
        seriesId: 'probe',
        videoId: fixedVideo,
        index: 0,
        title: '探针分集',
      );
    } else {
      final page = await api.fetchCatalog(
        category: ShortplayCategory.recommend,
        audience: ShortplayAudience.all,
        cancelToken: CancelToken(),
      );
      expect(page.items.isNotEmpty, isTrue, reason: '推荐目录为空');
      final directory = await api.fetchEpisodeDirectory(
        page.items.first.id,
        cancelToken: CancelToken(),
      );
      expect(directory.episodes.isNotEmpty, isTrue, reason: '剧集为空');
      episode = directory.episodes.first;
    }
    debugPrint('取流探针：分集=${episode.videoId}');
    final source = await api.resolve(episode, cancelToken: CancelToken());
    debugPrint(
      '取流探针：解析成功 codec=${source.codec} definition=${source.definition} encrypted=${source.keyHex.isNotEmpty}',
    );
    await player.setVolume(0);
    final native = player.platform as NativePlayer;
    await native.setProperty(
      'demuxer-lavf-o',
      'decryption_key=${source.keyHex}',
    );
    await player.open(Media(source.url.toString()));
    await video.waitUntilFirstFrameRendered.timeout(
      const Duration(seconds: 45),
    );
    await Future<void>.delayed(const Duration(seconds: 3));
    expect(player.state.width ?? 0, greaterThan(0), reason: '缺少真实视频尺寸');
    expect(
      player.state.position.inMilliseconds,
      greaterThan(0),
      reason: '播放进度未前进',
    );
    expect(
      player.state.tracks.audio.any(
        (track) => track.id != 'auto' && track.id != 'no',
      ),
      isTrue,
      reason: '缺少音轨',
    );
    await player.pause();
    await player.seek(const Duration(seconds: 10));
    await Future<void>.delayed(const Duration(seconds: 2));
    expect(
      player.state.position.inSeconds,
      inInclusiveRange(8, 12),
      reason: '拖动未生效',
    );
    await player.setRate(1.5);
    await player.play();
    await Future<void>.delayed(const Duration(seconds: 2));
    expect(player.state.position.inSeconds, greaterThan(10));
    await player.pause();
    await tester.pumpWidget(const SizedBox.shrink());
  }, timeout: const Timeout(Duration(minutes: 4)));
}
