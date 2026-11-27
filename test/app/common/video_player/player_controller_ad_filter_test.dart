import 'dart:async';
import 'dart:io';

import 'package:zhenhe/app/common/video_player/player_controller.dart';
import 'package:zhenhe/app/common/video_player/dlna_controller.dart';
import 'package:zhenhe/app/services/casting/cast_models.dart';
import 'package:get/get.dart';
import 'package:canvas_danmaku/canvas_danmaku.dart';
import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/services/hls_ad_filter/hls_playback_preparer.dart';
import 'package:zhenhe/app/services/picture_in_picture_service.dart';
import 'package:zhenhe/app/utils/downloader/m3u8_downloader.dart';
import 'package:zhenhe/app_session.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';
// 测试直接替代原生边界，沿用 video_player 自带的平台接口，不增加产品依赖。
// ignore: depend_on_referenced_packages
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import '../../services/hls_ad_filter/hls_playback_preparer_test.dart'
    show PlaylistAdapter;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late GetStorage storage;
  late _PlayerPlatform platform;
  late _HarnessPlayer player;
  late PlaylistAdapter adapter;
  late Dio dio;
  late _Session session;
  final pipCalls = <MethodCall>[];

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp(
      'zhenhe_ad_filter_player_',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => directory.path,
        );
    storage = GetStorage('HlsPlayerTest', directory.path);
    await GetStorage.init('HlsPlayerTest');
  });
  setUp(() {
    session = _Session()..storage = storage;
    app = session;
    platform = _PlayerPlatform();
    VideoPlayerPlatform.instance = platform;
    adapter = PlaylistAdapter();
    dio = Dio()..httpClientAdapter = adapter;
    player = _HarnessPlayer(preparer: HlsPlaybackPreparer(dio: dio))
      ..movieEntity = (MovieDetailEntity()..vodName = '测试影视')
      ..episodes = [
        MovieEpisodeEntity()
          ..url = 'https://media.example.test/index.m3u8'
          ..name = '第1集',
        MovieEpisodeEntity()
          ..url = 'https://media.example.test/next.m3u8'
          ..name = '第2集',
      ];
    pipCalls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('zhenhe/pip'), (
          call,
        ) async {
          pipCalls.add(call);
          return true;
        });
  });
  tearDown(() async {
    await player.pause();
    if (!player.isClosed) player.onClose();
    await Future<void>.delayed(const Duration(milliseconds: 650));
    dio.close(force: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('zhenhe/pip'), null);
  });
  tearDownAll(() async {
    await storage.erase();
    await storage.queue.add<void>(() async {});
    final backup = File('${directory.path}/HlsPlayerTest.bak');
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (!await backup.exists() || (await backup.readAsString()) != '{}') {
      if (DateTime.now().isAfter(deadline)) {
        throw StateError('测试存储备份未完成');
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
    await directory.delete(recursive: true);
  });

  test('在线初始化使用过滤列表，并从旧历史恢复到对应正片', () async {
    await player.playChange(index: 0, position: const Duration(seconds: 20));
    expect(platform.sources.single.uri, startsWith('http://127.0.0.1:'));
    expect(
      platform.positions.values.single,
      const Duration(milliseconds: 14240),
    );
    expect(player.historyPosition, const Duration(seconds: 20));
    expect(player.historyDuration, const Duration(milliseconds: 35760));
  });

  test('同剧集重试复用过滤结果，历史位置只换算一次', () async {
    await player.playChange(index: 0, position: const Duration(seconds: 20));
    final firstUri = platform.sources.single.uri;
    final retry = player.playChange(
      index: 0,
      position: player.historyPosition,
      isRetry: true,
    );
    expect(
      player.historyPosition,
      const Duration(seconds: 20),
      reason: '重建尚未完成时也不能把原时间轴再加一次广告时长',
    );
    await retry;
    expect(platform.sources.last.uri, firstUri);
    expect(platform.positions.values.last, const Duration(milliseconds: 14240));
    expect(adapter.requests, hasLength(1));
    expect(session.parseCalls, 1);
  });

  test('广告后原生错误零进度不覆盖可信位置，恢复仍只减时一次', () async {
    await player.playChange(index: 0, position: const Duration(seconds: 20));
    final filteredUri = platform.sources.single.uri;
    platform.events[1]!.addError(
      PlatformException(code: '测试播放异常', message: '测试切片错误'),
    );
    final deadline = DateTime.now().add(const Duration(seconds: 4));
    while (platform.sources.length < 2 ||
        player.playerValue?.isPlaying != true) {
      if (DateTime.now().isAfter(deadline)) throw StateError('错误恢复未完成');
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(platform.sources.last.uri, filteredUri);
    expect(platform.positions.values.last, const Duration(milliseconds: 14240));
    expect(player.historyPosition, const Duration(seconds: 20));
    expect(adapter.requests, hasLength(1));
  });

  test('过滤列表初始化失败只回退原片一次，保留旧历史', () async {
    platform.failFiltered = true;
    await player.playChange(index: 0, position: const Duration(seconds: 20));
    expect(platform.sources, hasLength(2));
    expect(platform.sources.first.uri, startsWith('http://127.0.0.1:'));
    expect(platform.sources.last.uri, 'https://media.example.test/index.m3u8');
    expect(platform.positions.values.last, const Duration(seconds: 20));
    expect(adapter.requests, hasLength(1));
  });

  test('旧历史位于广告内时恢复到衔接点，保存到广告后位置', () async {
    await player.playChange(index: 0, position: const Duration(seconds: 12));
    expect(platform.positions.values.single, const Duration(seconds: 10));
    expect(player.historyPosition, const Duration(milliseconds: 15760));
  });

  test('过滤列表定位失败回退原片，并从原时间轴恢复', () async {
    platform.failFilteredSeek = true;
    await player.playChange(index: 0, position: const Duration(seconds: 20));
    expect(platform.sources, hasLength(2));
    expect(platform.sources.last.uri, 'https://media.example.test/index.m3u8');
    expect(platform.positions.values.last, const Duration(seconds: 20));
  });

  test('DLNA使用原地址和原进度，AirPlay重建复用过滤地址', () async {
    await player.playChange(index: 0, position: const Duration(seconds: 20));
    final filteredUri = platform.sources.single.uri;
    final cast = Get.put<DLNAController>(_CastHarness());
    try {
      await player.startDLNAProjection();
      expect(
        (cast as _CastHarness).request!.url,
        'https://media.example.test/index.m3u8',
      );
      expect(cast.request!.startPosition, const Duration(seconds: 20));
      await cast.switchBackend!();
      expect(platform.sources.last.uri, filteredUri);
      expect(
        platform.positions.values.last,
        const Duration(milliseconds: 14240),
      );
      expect(player.historyPosition, const Duration(seconds: 20));
      expect(adapter.requests, hasLength(1));
    } finally {
      await Get.delete<DLNAController>();
    }
  });

  test('广告后发送的弹幕在回看时仍按原片时间同步', () async {
    await player.playChange(index: 0, position: const Duration(seconds: 20));
    final displayed = <String>[];
    player.danmakuController = DanmakuController(
      addDanmaku: (item) => displayed.add(item.text),
      updateOption: (_) {},
      pause: () {},
      resume: () {},
      clear: () {},
      getOption: () => DanmakuOption(),
      isRunning: () => true,
      findDanmaku: (_) => [],
      findSingleDanmaku: (_) => null,
      getViewWidth: () => 640,
      getViewHeight: () => 360,
      scrollDanmaku: [],
      staticDanmaku: [],
      specialDanmaku: [],
    );
    player.sendUserDanmaku('正片弹幕');
    expect(displayed, ['正片弹幕']);
    displayed.clear();
    player.hasDanmakuData.value = true;
    await player.seekPlayback(const Duration(milliseconds: 13240));
    await player.seekPlayback(const Duration(milliseconds: 14240));
    player.startDanmakuDisplay();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    player.stopDanmakuDisplay();
    expect(displayed, ['正片弹幕']);
  });

  test('画中画沿用过滤地址和当前播放时间，不重新解析原片', () async {
    await player.playChange(index: 0, position: const Duration(seconds: 20));
    player.isPictureInPictureSupported.value = true;
    await player.startPictureInPicture();
    final args =
        pipCalls
                .firstWhere((c) => c.method == 'startPictureInPicture')
                .arguments
            as Map;
    expect(args['videoUrl'], platform.sources.single.uri);
    expect(args['currentTime'], closeTo(14.24, 0.001));
    expect(session.parseCalls, 1);
  });

  test('画中画准备期间先暂停主播放器，失败后恢复原播放状态', () async {
    await player.playChange(index: 0, position: const Duration(seconds: 20));
    final entered = Completer<void>();
    final native = Completer<bool>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('zhenhe/pip'), (
          call,
        ) async {
          if (call.method == 'startPictureInPicture') {
            entered.complete();
            return native.future;
          }
          return true;
        });
    player.isPictureInPictureSupported.value = true;
    final start = player.startPictureInPicture();
    await entered.future;
    final playingDuringStart = player.playerValue!.isPlaying;
    native.complete(false);
    await start;
    expect(playingDuringStart, isFalse);
    expect(player.playerValue!.isPlaying, isTrue);
    expect(player.historyPosition, const Duration(seconds: 20));
    expect(player.showPictureInPictureOverlay, isFalse);
  });

  test('暂停状态启动画中画失败后仍保持暂停，并允许重试', () async {
    await player.playChange(index: 0, position: const Duration(seconds: 20));
    await player.pause();
    var starts = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('zhenhe/pip'), (
          call,
        ) async {
          if (call.method == 'startPictureInPicture') {
            starts++;
            expect((call.arguments as Map)['isPlaying'], isFalse);
            return false;
          }
          return true;
        });
    player.isPictureInPictureSupported.value = true;
    await player.startPictureInPicture();
    await player.startPictureInPicture();
    expect(starts, 2);
    expect(player.playerValue!.isPlaying, isFalse);
    expect(player.showPictureInPictureOverlay, isFalse);
  });

  test('画中画准备期间主动停止，迟到失败不能恢复播放', () async {
    await player.playChange(index: 0, position: const Duration(seconds: 20));
    final entered = Completer<void>();
    final native = Completer<bool>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('zhenhe/pip'), (
          call,
        ) async {
          if (call.method == 'startPictureInPicture') {
            entered.complete();
            return native.future;
          }
          return true;
        });
    player.isPictureInPictureSupported.value = true;
    final start = player.startPictureInPicture();
    await entered.future;
    await player.stopPictureInPicture();
    native.complete(false);
    await start;
    expect(player.playerValue!.isPlaying, isFalse);
    expect(player.showPictureInPictureOverlay, isFalse);
    expect(player.pictureInPictureState.value, PictureInPictureState.none);
    var retryStarted = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('zhenhe/pip'), (
          call,
        ) async {
          if (call.method == 'startPictureInPicture') retryStarted = true;
          return false;
        });
    await player.startPictureInPicture();
    expect(retryStarted, isTrue);
  });

  test('画中画等待全屏退出完成，退出流程不停止新画中画', () async {
    await player.playChange(index: 0, position: const Duration(seconds: 20));
    player.exitFullScreenGate = Completer<void>();
    player.isPictureInPictureSupported.value = true;
    final start = player.startPictureInPicture();
    await Future<void>.delayed(Duration.zero);
    final nativeStartedBeforeExit = pipCalls.any(
      (call) => call.method == 'startPictureInPicture',
    );
    player.exitFullScreenGate!.complete();
    await start;
    expect(player.stopPipOnExit, isFalse);
    expect(nativeStartedBeforeExit, isFalse);
    expect(
      pipCalls.any((call) => call.method == 'startPictureInPicture'),
      isTrue,
    );
  });

  test('解析画中画地址时取消，迟到解析不能暂停主播放器或阻止重试', () async {
    final file = File('${directory.path}/pip-cancel-cache.mp4');
    await file.writeAsBytes([0]);
    (player.m3u8Downloader as _NoDownloads).localPath = file.path;
    await player.playChange(index: 0);
    session.parseHold = Completer<String>();
    player.isPictureInPictureSupported.value = true;
    final start = player.startPictureInPicture();
    await Future<void>.delayed(Duration.zero);
    expect(session.parseCalls, 1);
    await player.stopPictureInPicture();
    session.parseHold!.complete('https://media.example.test/index.m3u8');
    await start;
    expect(player.pictureInPictureState.value, PictureInPictureState.none);
    expect(player.playerValue!.isPlaying, isTrue);
    expect(
      pipCalls.any((call) => call.method == 'startPictureInPicture'),
      isFalse,
    );
    await player.startPictureInPicture();
    expect(
      pipCalls.any((call) => call.method == 'startPictureInPicture'),
      isTrue,
    );
  });

  test('画中画准备期间点击播放不会重新启动主播放器', () async {
    await player.playChange(index: 0, position: const Duration(seconds: 20));
    final entered = Completer<void>();
    final native = Completer<bool>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('zhenhe/pip'), (
          call,
        ) async {
          if (call.method == 'startPictureInPicture') {
            entered.complete();
            return native.future;
          }
          return true;
        });
    player.isPictureInPictureSupported.value = true;
    final start = player.startPictureInPicture();
    await entered.future;
    await player.play();
    final playingDuringStart = player.playerValue!.isPlaying;
    native.complete(true);
    await start;
    expect(playingDuringStart, isFalse);
    expect(player.playerValue!.isPlaying, isFalse);
  });

  test('广告检查中切集，迟到结果不能创建旧播放器', () async {
    adapter.hold = Completer<void>();
    final first = player.playChange(index: 0);
    while (adapter.requests.isEmpty) {
      await Future<void>.delayed(Duration.zero);
    }
    final oldHold = adapter.hold!;
    adapter.hold = null;
    final second = player.playChange(
      index: 1,
      position: const Duration(seconds: 20),
    );
    await second;
    oldHold.complete();
    await first;
    expect(player.curEpisodeIndex.value, 1);
    expect(platform.sources, hasLength(1));
    expect(adapter.wasCancelled, isTrue);
  });

  test('广告检查中退出，迟到结果不能创建播放器', () async {
    adapter.hold = Completer<void>();
    final preparing = player.playChange(index: 0);
    while (adapter.requests.isEmpty) {
      await Future<void>.delayed(Duration.zero);
    }
    player.onClose();
    adapter.hold!.complete();
    await preparing;
    expect(platform.sources, isEmpty);
    expect(adapter.wasCancelled, isTrue);
  });

  test('原地址也失败时后端降级保持过滤禁用，不循环请求', () async {
    platform.failFiltered = true;
    platform.originalFailures = 1;
    await player.playChange(index: 0, position: const Duration(seconds: 20));
    expect(platform.sources, hasLength(3));
    expect(platform.sources.first.uri, startsWith('http://127.0.0.1:'));
    expect(
      platform.sources.skip(1).map((source) => source.uri),
      everyElement('https://media.example.test/index.m3u8'),
    );
    expect(platform.positions.values.last, const Duration(seconds: 20));
    expect(adapter.requests, hasLength(1));
  });

  test('同剧集从在线过滤转为本地缓存后不再套用旧映射', () async {
    await player.playChange(index: 0, position: const Duration(seconds: 20));
    final file = File('${directory.path}/local.mp4');
    await file.writeAsBytes([1]);
    (player.m3u8Downloader as _NoDownloads).localPath = file.path;
    await player.playChange(index: 0, position: const Duration(seconds: 20));
    expect(platform.sources.last.sourceType, DataSourceType.file);
    expect(player.historyPosition, const Duration(seconds: 20));
  });

  test('PiP启动期间连续切集共用停止任务，只恢复最新剧集', () async {
    await player.playChange(index: 0, position: const Duration(seconds: 20));
    final entered = Completer<void>();
    final native = Completer<bool>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('zhenhe/pip'), (
          call,
        ) async {
          pipCalls.add(call);
          if (call.method == 'startPictureInPicture') {
            entered.complete();
            return native.future;
          }
          return true;
        });
    player.isPictureInPictureSupported.value = true;
    final start = player.startPictureInPicture();
    await entered.future;
    final second = player.playChange(index: 1);
    final latest = player.playChange(
      index: 0,
      position: const Duration(seconds: 20),
    );
    native.complete(true);
    await Future.wait([start, second, latest]);
    expect(
      pipCalls.where((call) => call.method == 'cleanupPictureInPicture'),
      hasLength(1),
    );
    expect(platform.sources, hasLength(2));
    expect(player.curEpisodeIndex.value, 0);
    expect(player.historyPosition, const Duration(seconds: 20));
  });

  test('PiP启动期间切集，旧原生实例停止且新剧集不被暂停', () async {
    await player.playChange(index: 0, position: const Duration(seconds: 20));
    final entered = Completer<void>();
    final native = Completer<bool>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('zhenhe/pip'), (
          call,
        ) async {
          pipCalls.add(call);
          if (call.method == 'startPictureInPicture') {
            entered.complete();
            return native.future;
          }
          return true;
        });
    player.isPictureInPictureSupported.value = true;
    final start = player.startPictureInPicture();
    await entered.future;
    final next = player.playChange(
      index: 1,
      position: const Duration(seconds: 20),
    );
    native.complete(true);
    await start;
    await next;
    expect(pipCalls.any((c) => c.method == 'stopPictureInPicture'), isTrue);
    expect(pipCalls.any((c) => c.method == 'cleanupPictureInPicture'), isTrue);
    expect(player.curEpisodeIndex.value, 1);
    expect(player.playerValue!.isPlaying, isTrue);
    expect(player.historyPosition, const Duration(seconds: 20));
  });
}

class _Session extends AppSession {
  int parseCalls = 0;
  Completer<String>? parseHold;
  @override
  Future<String> jsonParseWithUrl(String originUrl, String? ruleUrl) async {
    parseCalls++;
    return parseHold?.future ?? originUrl;
  }

  @override
  void switchPlayer() {}
}

class _NoDownloads extends M3U8Downloader {
  String? localPath;
  @override
  Future<String?> getLocalM3U8File(String url) async => localPath;
}

class _HarnessPlayer extends PlayerController {
  _HarnessPlayer({required HlsPlaybackPreparer preparer})
    : super(hlsPlaybackPreparer: preparer) {
    m3u8Downloader = _NoDownloads();
  }
  @override
  Future<void> loadDanmaku() async {}
  @override
  void delayHiddenControlBar() {}

  Completer<void>? exitFullScreenGate;
  bool? stopPipOnExit;
  @override
  Future<void> onExitFullScreen({bool stopPip = true}) async {
    stopPipOnExit = stopPip;
    await exitFullScreenGate?.future;
  }
}

class _PlayerPlatform extends VideoPlayerPlatform {
  final sources = <DataSource>[];
  final events = <int, StreamController<VideoEvent>>{};
  final positions = <int, Duration>{};
  bool failFiltered = false;
  bool failFilteredSeek = false;
  int originalFailures = 0;
  @override
  Future<void> init() async {}
  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    sources.add(options.dataSource);
    final id = sources.length;
    events[id] = StreamController<VideoEvent>();
    positions[id] = Duration.zero;
    return id;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) {
    final uri = sources[playerId - 1].uri!;
    final originalFailure =
        !uri.startsWith('http://127.0.0.1:') && originalFailures > 0;
    if (originalFailure) originalFailures--;
    if ((failFiltered && uri.startsWith('http://127.0.0.1:')) ||
        originalFailure) {
      events[playerId]!.addError(
        PlatformException(code: '测试过滤初始化失败', message: '测试后端不支持过滤列表'),
      );
    } else {
      events[playerId]!.add(
        VideoEvent(
          eventType: VideoEventType.initialized,
          duration: Duration(
            milliseconds: uri.startsWith('http://127.0.0.1:') ? 30000 : 35760,
          ),
          size: const Size(640, 360),
        ),
      );
    }
    return events[playerId]!.stream;
  }

  @override
  Future<void> dispose(int playerId) async {
    await events.remove(playerId)?.close();
  }

  @override
  Future<void> setLooping(int playerId, bool looping) async {}
  @override
  Future<void> setVolume(int playerId, double volume) async {}
  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}
  @override
  Future<void> play(int playerId) async {}
  @override
  Future<void> pause(int playerId) async {}
  @override
  Future<void> seekTo(int playerId, Duration position) async {
    if (failFilteredSeek &&
        sources[playerId - 1].uri!.startsWith('http://127.0.0.1:')) {
      throw PlatformException(code: '测试定位失败', message: '过滤列表无法定位');
    }
    positions[playerId] = position;
  }

  @override
  Future<Duration> getPosition(int playerId) async => positions[playerId]!;
  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}
  @override
  Future<void> setAllowBackgroundPlayback(bool allowBackgroundPlayback) async {}
  @override
  Future<void> setPreventsDisplaySleepDuringVideoPlayback(
    int playerId,
    bool preventsDisplaySleepDuringVideoPlayback,
  ) async {}
}

class _CastHarness extends DLNAController {
  CastMediaRequest? request;
  Future<void> Function()? switchBackend;
  @override
  Future<void> open({
    required CastMediaRequest media,
    Future<void> Function()? pauseLocal,
    Future<void> Function()? resumeLocal,
    Future<void> Function()? switchToSystemPlayer,
    required bool isSystemPlayer,
  }) async {
    request = media;
    switchBackend = switchToSystemPlayer;
  }
}
