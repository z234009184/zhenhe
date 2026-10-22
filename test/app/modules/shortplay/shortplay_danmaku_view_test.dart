import 'dart:async';
import 'dart:ui' as ui;
import 'package:zhenhe/app/data/shortplay/shortplay_danmaku.dart';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_player_route_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_player_view.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_danmaku_layer.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'shortplay_episode_panel_test.dart' show PanelApi;
import 'controllers/shortplay_playback_controller_test.dart'
    show FakePlayer, source;
import 'controllers/shortplay_interaction_controller_test.dart'
    show FakeEnvironment;

class CommentApi extends PanelApi implements ShortplayDanmakuApi {
  @override
  Future<ShortplayDanmakuPage> fetchDanmaku({
    required String episodeId,
    String? seriesId,
    required int durationMs,
    int startOffsetMs = 0,
    String? cursor,
    required CancelToken cancelToken,
  }) async => const ShortplayDanmakuPage(
    comments: [
      ShortplayDanmakuComment(
        id: 'comment',
        text: '真实[笑哭][赞]评论🙂[未知]',
        offsetMs: 1000,
      ),
      ShortplayDanmakuComment(id: 'second', text: '第二条[赞]', offsetMs: 1000),
      ShortplayDanmakuComment(id: 'third', text: '第三条[笑哭]', offsetMs: 1000),
    ],
    cursor: '',
    hasMore: false,
    startOffsetMs: 0,
    endOffsetMs: 68000,
  );
}

class CommentRoute extends ShortplayPlayerRouteController {
  CommentRoute()
    : super(
        series: const ShortplaySeries(id: 's', title: '剧'),
        api: CommentApi(),
        environment: FakeEnvironment(),
      );
  @override
  void onReady() {}
}

class MissingEmojiBundle extends CachingAssetBundle {
  final failed = Completer<void>();
  @override
  Future<ByteData> load(String key) {
    if (key.endsWith('.webp')) {
      if (!failed.isCompleted) failed.complete();
      return Future.error(StateError('fixture missing emoji'));
    }
    return rootBundle.load(key);
  }
}

Future<Uint8List> pixels(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('shortplay-danmaku-canvas')),
  );
  return (await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return data!.buffer.asUint8List();
  }))!;
}

void main() {
  testWidgets('表情资源不可用时显示Unicode备用表情，退出无迟到绘制', (tester) async {
    final native = FakePlayer();
    final player = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    await tester.runAsync(() => player.start(source, autoplay: false));
    native.event('progress', {'positionMs': 3000, 'durationMs': 68000});
    final bundle = MissingEmojiBundle();
    Widget layer(String text) => MaterialApp(
      home: DefaultAssetBundle(
        bundle: bundle,
        child: Center(
          child: SizedBox(
            width: 390,
            height: 100,
            child: ShortplayDanmakuLayer(
              player: player,
              comments: [
                ShortplayDanmakuComment(id: 'c', text: text, offsetMs: 1000),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(layer('[笑哭]'));
    await tester.runAsync(() async {
      await bundle.failed.future;
    });
    await tester.pump();
    final fallback = await pixels(tester);
    expect(fallback.any((x) => x > 0), true);
    await tester.pumpWidget(layer('😂'));
    await tester.pump();
    expect(await pixels(tester), fallback);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(player.stop);
    await native.stream.close();
    expect(tester.takeException(), isNull);
  });
  testWidgets('弹幕入口暂时隐藏，设置与选集不影响播放器', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    final c = Get.put<ShortplayPlayerRouteController>(CommentRoute());
    final native = FakePlayer();
    final player = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    c.isVisible.value = c.nativeReady.value = true;
    c.selectedSeries.value = c.seriesToPlay;
    c.episodes.assignAll([
      const ShortplayEpisode(
        seriesId: 's',
        videoId: 'v0',
        index: 0,
        title: '第1集',
      ),
    ]);
    c.playback.value = player;
    await tester.runAsync(() => c.selectEpisode(0));
    native.event('progress', {'positionMs': 2000, 'durationMs': 68000});
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    addTearDown(() async {
      await tester.runAsync(c.close);
      Get.reset();
      await native.stream.close();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      debugDefaultTargetPlatformOverride = null;
    });
    await tester.pumpWidget(GetMaterialApp(home: const ShortplayPlayerView()));
    await tester.pump();
    // 新版签名取流暂不提供弹幕：不请求、不绘制、也没有开关入口。
    expect(c.danmaku.comments, isEmpty);
    expect(find.byType(ShortplayDanmakuLayer), findsNothing);
    await tester.tap(find.byTooltip('播放菜单'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('shortplay-danmaku-switch')),
      findsNothing,
    );
    await tester.tap(find.byTooltip('关闭播放设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('shortplay-open-episodes')));
    await tester.pumpAndSettle();
    expect(find.byType(ShortplayDanmakuLayer), findsNothing);
    await tester.tap(find.byTooltip('关闭选集'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.runAsync(c.close);
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });
}
