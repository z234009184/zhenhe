import 'dart:async';
import 'dart:io';

import 'package:zhenhe/app/common/video_player/player_controller.dart';
import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/services/casting/cast_service.dart';
import 'package:zhenhe/app/services/history_service.dart';
import 'package:zhenhe/app/services/hls_ad_filter/hls_playback_preparer.dart';
import 'package:zhenhe/app/services/media_playback_coordinator.dart';
import 'package:zhenhe/app/services/picture_in_picture_service.dart';
import 'package:zhenhe/app/services/playback/playback_resume_card_service.dart';
import 'package:zhenhe/app/services/playback/resume_card_bridge.dart';
import 'package:zhenhe/app/services/playback/video_resume_card_source.dart';
import 'package:zhenhe/app/services/screen_awake_service.dart';
import 'package:zhenhe/app/utils/downloader/m3u8_downloader.dart';
import 'package:zhenhe/app_session.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
// 沿用已锁定的平台接口，仅替代原生播放边界，不新增产品依赖。
// ignore: depend_on_referenced_packages
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channels = [
    'plugins.flutter.io/path_provider',
    'zhenhe/pip',
    'dev.fluttercommunity.plus/battery',
    'dev.fluttercommunity.plus/charging',
    'com.kurenai7968.volume_controller.method',
    'com.kurenai7968.volume_controller.volume_listener_event',
    'github.com/aaassseee/screen_brightness',
    'window_manager',
  ];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory root;
  late Directory directory;
  late GetStorage box;
  late _Session session;
  late _PlayerPlatform platform;
  late _Bridge bridge;
  late PlaybackResumeCardService cards;
  late _Coordinator coordinator;
  late _Player player;
  late Dio dio;
  var sequence = 0;
  String? identity;

  setUpAll(() async {
    root = await Directory.systemTemp.createTemp('zhenhe_player_resume_');
    messenger.setMockMethodCallHandler(
      MethodChannel(channels[0]),
      (_) async => root.path,
    );
    messenger.setMockMethodCallHandler(
      MethodChannel(channels[1]),
      (_) async => false,
    );
    messenger.setMockMethodCallHandler(
      MethodChannel(channels[2]),
      (call) async => call.method == 'getBatteryState' ? 'full' : 90,
    );
    messenger.setMockMethodCallHandler(
      MethodChannel(channels[3]),
      (_) async => null,
    );
    messenger.setMockMethodCallHandler(
      MethodChannel(channels[4]),
      (_) async => 0.5,
    );
    messenger.setMockMethodCallHandler(
      MethodChannel(channels[5]),
      (_) async => null,
    );
    messenger.setMockMethodCallHandler(
      MethodChannel(channels[6]),
      (_) async => 0.5,
    );
    messenger.setMockMethodCallHandler(
      MethodChannel(channels[7]),
      (_) async => null,
    );
    await GetStorage.init('DanmakuCache');
  });
  setUp(() async {
    directory = await Directory('${root.path}/${++sequence}').create();
    box = GetStorage('ResumePlayer_$sequence', directory.path);
    await box.initStorage;
    identity = null;
    session = _Session()..storage = box;
    app = session;
    session.castService = CastService();
    session.historyService = HistoryService(
      storage: box,
      identity: () => identity,
      historyEnabled: () => session.isOpenHistory.value,
      isLoggedIn: () => false,
    );
    platform = _PlayerPlatform();
    VideoPlayerPlatform.instance = platform;
    coordinator = _Coordinator();
    bridge = _Bridge();
    cards = Get.put<PlaybackResumeCardService>(
      PlaybackResumeCardService(
        bridge: bridge,
        store: MemoryResumeCardIndexStore(),
        sources: [VideoResumeCardSource.source(session.historyService)],
        navigate: (_, __) async {},
        tokenFactory: () => 'resume_token_$sequence',
      ),
    );
    await cards.initialize();
    cards.setNavigationReady();
    dio = Dio();
    player =
        _Player(
            preparer: HlsPlaybackPreparer(dio: dio),
            coordinator: coordinator,
          )
          ..movieEntity = (MovieDetailEntity()
            ..vodId = 15
            ..vodName = '真实影视测试'
            ..vodYear = '2026'
            ..sourceUrl = 'fixture-source'
            ..vodPlayUrl = '正片\$https://media.example.test/movie.mp4');
    player.movieEntity.getEpisodeList();
    player.setDataSource(movieEntity: player.movieEntity);
    coordinator.owner = 'video-player-${identityHashCode(player)}';
    player.onInit();
  });
  tearDown(() async {
    platform.pauseBlocker?.complete();
    platform.pauseBlocker = null;
    platform.disposeBlocker?.complete();
    platform.disposeBlocker = null;
    await player.closeForResumeNavigation();
    await cards.close();
    await bridge._clicks.close();
    await Get.delete<PlaybackResumeCardService>(force: true);
    await session.historyService.flushLocalWrites();
    await box.erase();
    await box.queue.add<void>(() async {});
    final backup = File('${directory.path}/ResumePlayer_$sequence.bak');
    await _waitFor(
      () async => await backup.exists() && await backup.readAsString() == '{}',
    );
    coordinator.onClose();
    dio.close(force: true);
  });
  tearDownAll(() async {
    for (final name in channels) {
      messenger.setMockMethodCallHandler(MethodChannel(name), null);
    }
    await root.delete(recursive: true);
  });

  Future<void> start() async {
    await player.playChange(index: 0, position: const Duration(seconds: 320));
    expect(player.canPublishPlaybackProgress, isTrue);
    await player.prepareResumeCard();
    await cards.flush();
  }

  void lifecycle(AppLifecycleState state) {
    cards.didChangeAppLifecycleState(state);
    player.didChangeAppLifecycleState(state);
  }

  test('真实进度准备卡片，后台暂停后show，前台恢复播放与同一断点', () async {
    await start();
    expect(bridge.prepared.last['subtitle'], '正片 · 已看 05:20');
    expect(bridge.shown, isEmpty);
    final key = session.historyService.buildContentKey(player.movieEntity);
    expect(session.historyService.readResumeRecord(key)?.historyPosition, 320);
    platform.pauseBlocker = Completer<void>();
    platform.pauseEntered = Completer<void>();
    lifecycle(AppLifecycleState.paused);
    await platform.pauseEntered!.future;
    expect(bridge.shown, isEmpty, reason: '原生暂停尚未完成时不能先发布卡片');
    platform.pauseBlocker!.complete();
    platform.pauseBlocker = null;
    await _waitFor(() => bridge.shown.isNotEmpty);
    expect(player.playerValue?.isPlaying, isFalse);
    expect(bridge.shown.single['subtitle'], '正片 · 已看 05:20');
    expect(platform.positions[1], const Duration(seconds: 320));
    final prepared = bridge.prepared.length;
    lifecycle(AppLifecycleState.resumed);
    await _waitFor(
      () =>
          player.playerValue?.isPlaying == true &&
          bridge.prepared.length > prepared,
    );
    expect(player.historyPosition, const Duration(seconds: 320));
    expect(platform.sources, hasLength(1));
  });

  test('inactive只失去焦点，不发布后台卡片', () async {
    await start();
    lifecycle(AppLifecycleState.inactive);
    await player.prepareResumeCard();
    await cards.flush();
    expect(bridge.shown, isEmpty);
    expect(player.playerValue?.isPlaying, isTrue);
  });

  test('hidden紧接paused只暂停发布一次', () async {
    await start();
    final pauses = platform.pauseCount;
    lifecycle(AppLifecycleState.hidden);
    lifecycle(AppLifecycleState.paused);
    await _waitFor(() => bridge.shown.isNotEmpty);
    await player.prepareResumeCard();
    await cards.flush();
    expect(bridge.shown, hasLength(1));
    expect(platform.pauseCount - pauses, 1);
  });

  test('关闭历史后退后台仍拦截直接Play，不因卡片失效而出声', () async {
    await start();
    session.isOpenHistory.value = false;
    await cards.flush();
    expect(cards.store.read(), isNull, reason: '关闭历史即使仍在前台也要撤销入口');
    lifecycle(AppLifecycleState.paused);
    await _waitFor(() => player.playerValue?.isPlaying == false);
    await player.prepareResumeCard();
    await cards.flush();
    final plays = platform.playCount;
    await player.play();
    expect(platform.playCount, plays);
    expect(player.playerValue?.isPlaying, isFalse);
    expect(bridge.shown, isEmpty);
    expect(cards.store.read(), isNull);
  });

  test('定时后台模式不发布暂停续播卡片', () async {
    await start();
    expect(
      await player.startSleepDuration(const Duration(minutes: 10)),
      isTrue,
    );
    lifecycle(AppLifecycleState.paused);
    await player.prepareResumeCard();
    await cards.flush();
    expect(bridge.shown, isEmpty);
    expect(cards.store.read(), isNull);
  });

  for (final state in [
    PictureInPictureState.starting,
    PictureInPictureState.active,
    PictureInPictureState.stopping,
  ]) {
    test('画中画${state.name}不发布暂停续播卡片', () async {
      await start();
      player.pictureInPictureState.value = state;
      lifecycle(AppLifecycleState.paused);
      await player.prepareResumeCard();
      await cards.flush();
      expect(bridge.shown, isEmpty);
      expect(cards.store.read(), isNull);
    });
  }

  test('切账号后的迟到保存拒绝写入新身份分区', () async {
    await start();
    identity = 'next-account';
    final late = MovieDetailEntity.fromJson(player.movieEntity.toJson())
      ..historyTime = DateTime.now().millisecondsSinceEpoch
      ..historyPosition = 400
      ..historyDuration = 1800;
    expect(await player.savePlaybackHistory(late), isFalse);
    await session.historyService.flushLocalWrites();
    expect(session.historyService.getHistoryMap(), isEmpty);
    expect(box.read('${HistoryService.historyKey}_next-account'), isNull);
    final guest = box.read<Map>('${HistoryService.historyKey}_guest')!;
    expect((guest.values.single as Map)['historyPosition'], 320);
  });

  test('清空观看历史后迟到保存不得复活原记录', () async {
    await start();
    await session.historyService.clearHistory();
    final late = MovieDetailEntity.fromJson(player.movieEntity.toJson())
      ..historyTime = DateTime.now().millisecondsSinceEpoch
      ..historyPosition = 400
      ..historyDuration = 1800;
    expect(await player.savePlaybackHistory(late), isFalse);
    await session.historyService.flushLocalWrites();
    expect(session.historyService.getHistoryMap(), isEmpty);
  });

  test('删除当前记录后退出保存不得重建已删记录', () async {
    await start();
    session.historyService.removeHistory(player.movieEntity);
    await session.historyService.flushLocalWrites();
    expect(await player.savePlaybackHistory(player.movieEntity), isFalse);
    await player.closeForResumeNavigation();
    await session.historyService.flushLocalWrites();
    expect(session.historyService.getHistoryMap(), isEmpty);
  });

  test('恢复导航关闭入口等待真实原生播放器释放', () async {
    await start();
    platform.disposeBlocker = Completer<void>();
    var finished = false;
    final closing = player.closeForResumeNavigation().then(
      (_) => finished = true,
    );
    await platform.disposeEntered.future;
    expect(finished, isFalse);
    expect(platform.disposed, isEmpty);
    platform.disposeBlocker!.complete();
    platform.disposeBlocker = null;
    await closing;
    expect(platform.disposed, [1]);
    expect(player.vodController, isNull);
    expect(player.hasActivePlaybackActivityTimers, isFalse);
  });
}

Future<void> _waitFor(FutureOr<bool> Function() predicate) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (!await predicate()) {
    if (DateTime.now().isAfter(deadline)) throw StateError('等待真实异步流程超时');
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

class _Session extends AppSession {
  @override
  Future<String> jsonParseWithUrl(String url, String? rule) async => url;
  @override
  void switchPlayer() {}
}

class _Player extends PlayerController {
  _Player({
    required HlsPlaybackPreparer preparer,
    required _Coordinator coordinator,
  }) : super(
         playerTypeProvider: () => 0,
         hlsPlaybackPreparer: preparer,
         mediaPlaybackCoordinator: coordinator,
         screenAwakeService: ScreenAwakeService(
           toggle: (_) async {},
           isEnabled: () async => false,
         ),
       ) {
    m3u8Downloader = _NoDownloads();
  }
  @override
  Future<void> loadDanmaku() async {}
  @override
  void delayHiddenControlBar() {}
}

class _NoDownloads extends M3U8Downloader {
  @override
  Future<String?> getLocalM3U8File(String url) async => null;
}

class _Coordinator extends MediaPlaybackCoordinator {
  _Coordinator() : super(isMobilePlatform: false);
  String? owner;
  @override
  String? get activeVideoOwnerId => owner;
  @override
  void syncVideo(String ownerId) {}
  @override
  Future<void> deactivateVideo(String ownerId) async {
    if (owner == ownerId) owner = null;
  }
}

class _Bridge implements ShortplayResumeCardBridge {
  final _clicks = StreamController<void>.broadcast();
  final prepared = <Map<String, Object?>>[];
  final shown = <Map<String, Object?>>[];
  @override
  Stream<void> get clicks => _clicks.stream;
  @override
  Future<bool> available() async => true;
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<bool> prepare(Map<String, Object?> payload) async {
    prepared.add(Map.from(payload));
    return true;
  }

  @override
  Future<bool> show(Map<String, Object?> payload) async {
    shown.add(Map.from(payload));
    return true;
  }

  @override
  Future<void> dismiss() async {}
  @override
  Future<void> invalidate() async {}
  @override
  Future<String?> takePendingClick() async => null;
}

class _PlayerPlatform extends VideoPlayerPlatform {
  final sources = <DataSource>[];
  final events = <int, StreamController<VideoEvent>>{};
  final positions = <int, Duration>{};
  final disposed = <int>[];
  final disposeEntered = Completer<void>();
  Completer<void>? disposeBlocker;
  Completer<void>? pauseBlocker, pauseEntered;
  int playCount = 0, pauseCount = 0;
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
    events[playerId]!.add(
      VideoEvent(
        eventType: VideoEventType.initialized,
        duration: const Duration(minutes: 30),
        size: const Size(640, 360),
      ),
    );
    return events[playerId]!.stream;
  }

  @override
  Future<void> dispose(int playerId) async {
    if (!disposeEntered.isCompleted) disposeEntered.complete();
    await disposeBlocker?.future;
    disposed.add(playerId);
    await events.remove(playerId)?.close();
  }

  @override
  Future<void> play(int playerId) async {
    playCount++;
  }

  @override
  Future<void> pause(int playerId) async {
    pauseCount++;
    if (pauseBlocker != null && pauseEntered?.isCompleted == false) {
      pauseEntered!.complete();
    }
    await pauseBlocker?.future;
  }

  @override
  Future<void> seekTo(int playerId, Duration position) async {
    positions[playerId] = position;
  }

  @override
  Future<Duration> getPosition(int playerId) async => positions[playerId]!;
  @override
  Future<void> setLooping(int playerId, bool looping) async {}
  @override
  Future<void> setVolume(int playerId, double volume) async {}
  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}
  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}
  @override
  Future<void> setAllowBackgroundPlayback(bool allowBackgroundPlayback) async {}
  @override
  Future<void> setPreventsDisplaySleepDuringVideoPlayback(
    int playerId,
    bool value,
  ) async {}
}
