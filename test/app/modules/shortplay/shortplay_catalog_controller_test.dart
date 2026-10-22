import 'dart:async';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_validation_controller.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api.dart';
import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'controllers/shortplay_playback_controller_test.dart'
    show FakePlayer, source;
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_validation_view.dart';

class FakeNative extends MethodChannelShortplayNative {
  @override
  Future<NativeCapabilities> probe() async => const NativeCapabilities(
    platform: 'android',
    abi: 'arm64-v8a',
    pageSize: 4096,
    cryptoAvailable: true,
  );
  @override
  Future<String> sign(String payload) async => 'fixture-signature';
}

class FakeApi implements ShortplayApi {
  final catalogs = <Completer<List<ShortplaySeries>>>[];
  final details = <Completer<List<ShortplayEpisode>>>[];
  final resolutions = <Completer<ShortplayMediaSource>>[];
  final tokens = <CancelToken>[];
  bool disposed = false;
  @override
  Future<List<ShortplaySeries>> fetchSeries({
    required CancelToken cancelToken,
  }) {
    tokens.add(cancelToken);
    final c = Completer<List<ShortplaySeries>>();
    catalogs.add(c);
    return c.future;
  }

  @override
  Future<List<ShortplayEpisode>> fetchEpisodes(
    String seriesId, {
    required CancelToken cancelToken,
  }) {
    tokens.add(cancelToken);
    final c = Completer<List<ShortplayEpisode>>();
    details.add(c);
    return c.future;
  }

  @override
  Future<ShortplayMediaSource> resolve(
    ShortplayEpisode episode, {
    required CancelToken cancelToken,
  }) {
    tokens.add(cancelToken);
    final c = Completer<ShortplayMediaSource>();
    resolutions.add(c);
    return c.future;
  }

  @override
  void dispose() => disposed = true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeApi api;
  late ShortplayValidationController c;
  const s1 = ShortplaySeries(id: 's1', title: '第一部');
  const s2 = ShortplaySeries(id: 's2', title: '第二部');
  const e1 = ShortplayEpisode(
    seriesId: 's1',
    videoId: 'v1',
    index: 0,
    title: '接口此字段返回整剧简介，无法作为选集标题',
  );
  setUp(() async {
    api = FakeApi();
    c = ShortplayValidationController(native: FakeNative(), api: api);
    await c.enterTab();
    await c.checkNativeLibraries();
  });
  tearDown(() => c.onClose());
  test('iOS也能创建播放会话，切走释放后可重新进入同集', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final native = FakePlayer();
    final player = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    c.playback.value = player;
    final detail = c.loadEpisodes(s1);
    api.details.single.complete([e1]);
    await detail;
    final starting = c.playEpisode(e1);
    expect(api.resolutions, hasLength(1));
    api.resolutions.single.complete(await source(null));
    await starting;
    expect(player.firstFrame.value, true);
    await c.prepareToLeaveTab();
    expect(player.textureId.value, isNull);
    final resume = c.enterTab();
    await Future<void>.delayed(Duration.zero);
    api.resolutions.last.complete(await source(null));
    await resume;
    expect(player.firstFrame.value, true);
    await c.stopPlayback();
    await native.stream.close();
  });
  test('目录乱序只保留最后请求，旧 finally 不覆盖新 loading', () async {
    final a = c.loadCatalog();
    final b = c.loadCatalog();
    expect(api.tokens.first.isCancelled, true);
    api.catalogs[0].complete([s1]);
    await a;
    expect(c.isLoadingCatalog.value, true);
    expect(c.series, isEmpty);
    api.catalogs[1].complete([s2]);
    await b;
    expect(c.series.single.id, 's2');
  });
  test('暂停后切Tab重建先恢复位置再等首帧，全程不自动播放', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final native = FakePlayer();
    final player = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
      firstFrameTimeout: Duration.zero,
    );
    c.playback.value = player;
    final detail = c.loadEpisodes(s1);
    api.details.single.complete([e1]);
    await detail;
    final first = c.playEpisode(e1);
    api.resolutions.single.complete(await source(null));
    await first;
    await player.pause();
    native.event('progress', {'positionMs': 42000, 'durationMs': 60000});
    await c.prepareToLeaveTab();
    native.emitFirstFrame = false;
    native.frameOnSeek = true;
    final playedBefore = native.calls.where((x) => x == 'play').length;
    final resume = c.enterTab();
    await Future<void>.delayed(Duration.zero);
    api.resolutions.last.complete(await source(null));
    await resume;
    expect(player.textureId.value, 12);
    expect(player.firstFrame.value, isTrue);
    expect(player.message.value, isEmpty);
    expect(player.wantsToPlay, isFalse);
    expect(native.seekPosition, 42000);
    expect(native.calls.where((x) => x == 'play').length, playedBefore);
    await c.stopPlayback();
    await native.stream.close();
  });
  test('快速选剧只保留最后剧集', () async {
    final a = c.loadEpisodes(s1);
    final b = c.loadEpisodes(s2);
    api.details[1].complete([
      const ShortplayEpisode(
        seriesId: 's2',
        videoId: 'v2',
        index: 0,
        title: '第1集',
      ),
    ]);
    await b;
    api.details[0].complete([e1]);
    await a;
    expect(c.selectedSeries.value?.id, 's2');
    expect(c.episodes.single.videoId, 'v2');
  });
  test('解析中退出取消且迟到秘密不回写，重入可再次请求', () async {
    final d = c.loadEpisodes(s1);
    api.details.single.complete([e1]);
    await d;
    final r = c.checkEpisode(e1);
    await c.prepareToLeaveTab();
    expect(api.tokens.last.isCancelled, true);
    api.resolutions.single.complete(
      ShortplayMediaSource(
        url: Uri.parse('https://private.invalid/sentinel-url'),
        keyHex: 'sentinel-key',
        codec: 'h264',
      ),
    );
    await r;
    expect(c.resourceMessage.value, isEmpty);
    expect(c.isResolving.value, false);
    await c.enterTab();
    final again = c.checkEpisode(e1);
    api.resolutions.last.complete(
      ShortplayMediaSource(
        url: Uri.parse('https://private.invalid/sentinel-url'),
        keyHex: 'sentinel-key',
        codec: 'h264',
      ),
    );
    await again;
    expect(c.resourceMessage.value, contains('解析成功'));
    expect(c.resourceMessage.value, isNot(contains('sentinel')));
  });
  test('错误可人工重试，关闭后无新请求', () async {
    final a = c.loadCatalog();
    api.catalogs.single.completeError(
      const ShortplayApiException('目录：网络连接失败或超时'),
    );
    await a;
    expect(c.catalogMessage.value, contains('网络'));
    final b = c.loadCatalog();
    api.catalogs.last.complete([]);
    await b;
    expect(c.catalogMessage.value, contains('暂无'));
    await c.close();
    await c.loadCatalog();
    expect(api.catalogs.length, 2);
  });
  testWidgets('目录到剧集解析只展示安全结果，有加载和返回目录入口', (tester) async {
    Get.put(c);
    addTearDown(Get.reset);
    await tester.pumpWidget(
      const GetMaterialApp(home: ShortplayValidationView()),
    );
    await tester.ensureVisible(find.text('加载真实目录'));
    await tester.tap(find.text('加载真实目录'));
    await tester.pump();
    expect(find.text('正在加载目录…'), findsOneWidget);
    api.catalogs.single.complete([s1]);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('第一部'));
    await tester.tap(find.text('第一部'));
    api.details.single.complete([e1]);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('第1集'));
    await tester.tap(find.text('第1集'));
    api.resolutions.single.complete(
      ShortplayMediaSource(
        url: Uri.parse('https://private.invalid/sentinel-url'),
        keyHex: 'sentinel-key',
        codec: 'h264',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('解析成功'), findsOneWidget);
    expect(find.textContaining('sentinel'), findsNothing);
    expect(find.textContaining('接口此字段返回'), findsNothing);
    await tester.ensureVisible(find.text('返回目录'));
    await tester.tap(find.text('返回目录'));
    await tester.pumpAndSettle();
    expect(c.selectedSeries.value, isNull);
  });
  testWidgets('播放ready时仍可选集，停止后恢复播放入口', (tester) async {
    final native = FakePlayer();
    final player = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    c.playback.value = player;
    Get.put(c);
    addTearDown(Get.reset);
    addTearDown(native.stream.close);
    final detail = c.loadEpisodes(s1);
    api.details.single.complete([e1]);
    await detail;
    final select = c.checkEpisode(e1);
    api.resolutions.single.complete(await source(null));
    await select;
    await tester.pumpWidget(
      const GetMaterialApp(home: ShortplayValidationView()),
    );
    await tester.ensureVisible(find.text('播放本集'));
    await tester.runAsync(() => player.start(source));
    await tester.pumpAndSettle();
    expect(
      tester.widget<ChoiceChip>(find.byType(ChoiceChip)).onSelected,
      isNotNull,
    );
    await tester.ensureVisible(find.text('停止播放并释放'));
    // 原生清理与 StreamSubscription.cancel 使用真实事件循环。
    await tester.runAsync(() async {
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, '停止播放并释放'))
          .onPressed!();
      await player.stop();
    });
    await tester.pumpAndSettle();
    expect(native.calls, contains('dispose'), reason: player.message.value);
    expect(player.hasSession, false, reason: native.calls.toString());
    expect(
      tester.widget<ChoiceChip>(find.byType(ChoiceChip)).onSelected,
      isNotNull,
    );
    expect(find.text('播放本集'), findsOneWidget);
  });
  test('返回目录遇到清理失败保留当前剧集并显示重试，不向UI抛异常', () async {
    final native = FakePlayer();
    final player = ShortplayPlaybackController(
      native: native,
      acquire: () async => true,
      release: () async {},
      awake: (_) async {},
    );
    c.playback.value = player;
    final detail = c.loadEpisodes(s1);
    api.details.single.complete([e1]);
    await detail;
    await player.start(source);
    native.failDispose = true;
    await c.returnToCatalog();
    expect(c.selectedSeries.value?.id, 's1');
    expect(player.message.value, contains('清理未完成'));
    native.failDispose = false;
    await c.returnToCatalog();
    expect(c.selectedSeries.value, isNull);
    await native.stream.close();
  });
}
