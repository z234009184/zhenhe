import 'package:zhenhe/app/modules/root/bindings/root_shell_binding.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_catalog_controller.dart';
import 'package:zhenhe/app/modules/live/controllers/live_controller.dart';
import 'package:zhenhe/app/services/capability/capability_service.dart';
import 'package:zhenhe/app/services/capability/capability_resolver.dart';

import 'dart:async';
import 'dart:io';

import 'package:zhenhe/app/modules/root/controllers/root_controller.dart';
import 'package:zhenhe/app/modules/root/models/root_tab_destination.dart';
import 'package:zhenhe/app/modules/root/views/root_view.dart';
import 'package:zhenhe/app/design/components/zh_bottom_bar.dart';
import 'package:zhenhe/app/design/components/zh_empty_state.dart';
import 'package:zhenhe/app/modules/media/controllers/media_home_controller.dart';
import 'package:zhenhe/app/modules/music_player/controllers/music_player_controller.dart';
import 'package:zhenhe/app/modules/short_video/controllers/short_video_controller.dart';
import 'package:zhenhe/app_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory storageDirectory;
  setUpAll(() async {
    storageDirectory = await Directory.systemTemp.createTemp('root_tab_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          return storageDirectory.path;
        });
    GetStorage('GetStorage', storageDirectory.path);
    await GetStorage.init();
  });
  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    await storageDirectory.delete(recursive: true);
  });

  setUp(() {
    app = AppSession();
  });

  test('macOS 能力刷新开放短剧时先注册目录依赖，重复刷新保留实例', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    addTearDown(Get.reset);
    final capabilities = Get.put(CapabilityService());
    RootShellBinding().dependencies();
    final root = Get.find<RootController>();
    expect(root.tabIds, [RootTabId.player, RootTabId.profile]);
    expect(Get.isRegistered<ShortplayCatalogController>(), isFalse);
    expect(Get.isRegistered<LiveController>(), isFalse);
    expect(Get.isRegistered<MediaHomeController>(), isFalse);

    final shortplayOnly = resolveCapabilities(
      presetId: 'full',
      overrides: {
        'movies_home': false,
        'live': false,
        'media_reading': false,
        'media_music': false,
      },
    );
    await capabilities.debugSetSnapshot(shortplayOnly);
    expect(root.tabIds, [RootTabId.shortplay, RootTabId.profile]);
    expect(Get.isRegistered<ShortplayCatalogController>(), isTrue);
    final catalog = Get.find<ShortplayCatalogController>();
    await capabilities.debugSetSnapshot(
      const CapabilitySnapshot.safeFallback(),
    );
    await capabilities.debugSetSnapshot(shortplayOnly);
    expect(Get.find<ShortplayCatalogController>(), same(catalog));
  });

  // 新顺序：影视 0、短剧 1、直播 2、文音 3、我的 4。
  int idx(RootController c, RootTabId id) => c.tabIds.indexOf(id);

  List<Widget> fiveTabs({
    Widget movies = const Text('影视内容'),
    Widget shortplay = const Text('短剧目录内容'),
    Widget live = const SizedBox(),
    Widget media = const Text('文音内容'),
    Widget profile = const Text('我的内容'),
  }) => [movies, shortplay, live, media, profile];

  test('所有平台与审核状态下根导航固定为五项', () {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    for (final platform in TargetPlatform.values) {
      debugDefaultTargetPlatformOverride = platform;
      for (final reviewing in [false, true]) {
        app.isReviewing.value = reviewing;
        expect(RootController().tabIds, buildRootTabIds());
      }
    }
  });

  test('只有直播是需要释放播放器的媒体 Tab', () {
    final controller = RootController();
    for (final id in RootTabId.values) {
      expect(
        controller.isMediaTab(idx(controller, id)),
        id == RootTabId.live,
        reason: '$id',
      );
    }
  });

  test('不支持短剧的平台在短剧 Tab 显示空状态', () {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    debugDefaultTargetPlatformOverride = TargetPlatform.fuchsia;
    final controller = RootController();
    final page = controller.widgets[idx(controller, RootTabId.shortplay)];
    expect(page, isA<ZhEmptyState>());
    expect((page as ZhEmptyState).title, '当前平台暂不支持短剧');
  });

  testWidgets('移动端底栏显示五个入口', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final controller = _DeferredTabRootController();
    controller.widgets = fiveTabs();
    Get.put<RootController>(controller);
    addTearDown(Get.reset);
    await tester.pumpWidget(const GetMaterialApp(home: RootView()));

    expect(find.text('影视内容'), findsOneWidget);
    for (final label in ['影视', '短剧', '直播', '文音', '我的']) {
      expect(
        find.descendant(
          of: find.byType(ZhBottomBar),
          matching: find.text(label),
        ),
        findsOneWidget,
        reason: label,
      );
    }
  });

  testWidgets('进入短剧不刷新个人页，进入我的会刷新', (tester) async {
    final controller = _TestRootController(nextVipStatus: false);
    addTearDown(Get.reset);
    final shortplay = idx(controller, RootTabId.shortplay);
    final profile = idx(controller, RootTabId.profile);
    final toDrama = controller.onTap(shortplay);
    await tester.pump();
    await toDrama;
    expect(controller.currentIndex.value, shortplay);
    expect(controller.profileRefreshCount, 0);
    expect(controller.isMediaTab(shortplay), isFalse);
    final toProfile = controller.onTap(profile);
    await tester.pump();
    await toProfile;
    expect(controller.currentIndex.value, profile);
    expect(controller.profileRefreshCount, 1);
    expect(controller.visitedNonMediaTabs, contains(shortplay));
    expect(Get.isRegistered<ShortVideoController>(), isFalse);
  });

  testWidgets('直播退出到短剧目录不阻塞，点回直播仍等待清理', (tester) async {
    final controller = _DeferredTabRootController();
    final live = idx(controller, RootTabId.live);
    final shortplay = idx(controller, RootTabId.shortplay);
    controller.currentIndex.value = live;
    controller.selectedIndex.value = live;
    final toCatalog = controller.onTap(shortplay);
    await tester.pump();
    expect(controller.currentIndex.value, shortplay);
    expect(controller.retainedMediaIndex.value, live);
    final back = controller.onTap(live);
    await tester.pump();
    await back;
    controller.release.complete();
    await toCatalog;
    expect(controller.currentIndex.value, live);
    expect(controller.reactivatedIndex, live);
    expect(controller.retainedMediaIndex.value, isNull);
  });

  for (final id in [RootTabId.shortplay, RootTabId.media, RootTabId.profile]) {
    testWidgets('$id 系统返回先切回影视', (tester) async {
      addTearDown(Get.reset);
      final controller = _TestRootController(nextVipStatus: false);
      final target = idx(controller, id);
      final enter = controller.onTap(target);
      await tester.pump();
      await enter;
      expect(controller.handleBackPressed(), isFalse);
      await tester.pump();
      expect(controller.currentIndex.value, idx(controller, RootTabId.movies));
      expect(controller.visitedNonMediaTabs, contains(target));
    });
  }

  test('影视 Tab 在非 Android 平台系统返回直接放行', () {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final controller = _TestRootController(nextVipStatus: false);
    expect(controller.handleBackPressed(), isTrue);
  });

  testWidgets('openMusicFullPlayer 切到文音音乐分段并展开全屏', (tester) async {
    addTearDown(Get.reset);
    final media = MediaHomeController(
      isVip: () => true,
      showVipEntry: () => true,
      onRequireVip: () {},
    );
    Get.put(media);
    final player = Get.put<MusicPlayerController>(_FakeMusicPlayer());
    final controller = _TestRootController(nextVipStatus: false);
    media.select(MediaSegment.reading);

    controller.openMusicFullPlayer();
    await tester.pump();
    await tester.pump();

    expect(controller.currentIndex.value, idx(controller, RootTabId.media));
    expect(media.segment.value, MediaSegment.music);
    expect(player.showFullPlayer.value, isTrue);
  });

  testWidgets('切离文音后音乐控制器仍保留', (tester) async {
    addTearDown(Get.reset);
    Get.put<MusicPlayerController>(_FakeMusicPlayer());
    final controller = _TestRootController(nextVipStatus: false);
    final toMedia = controller.onTap(idx(controller, RootTabId.media));
    await tester.pump();
    await toMedia;
    final toMovies = controller.onTap(idx(controller, RootTabId.movies));
    await tester.pump();
    await toMovies;
    expect(Get.isRegistered<MusicPlayerController>(), isTrue);
    expect(
      (Get.find<MusicPlayerController>() as _FakeMusicPlayer).stopped,
      isFalse,
    );
  });

  for (final width in [390.0, 820.0]) {
    testWidgets('宽度$width切换短剧与影视保留页面状态', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final controller = _TestRootController(nextVipStatus: false);
      controller.widgets = fiveTabs(movies: const Text('原影视内容'));
      Get.put<RootController>(controller);
      addTearDown(Get.reset);
      final movies = idx(controller, RootTabId.movies);
      final shortplay = idx(controller, RootTabId.shortplay);
      await tester.pumpWidget(const GetMaterialApp(home: RootView()));
      final enter = controller.onTap(shortplay);
      await tester.pump();
      await enter;
      await tester.pump();
      expect(find.text('短剧目录内容'), findsOneWidget);
      expect(Get.isRegistered<ShortVideoController>(), isFalse);
      final home = controller.onTap(movies);
      await tester.pump();
      await home;
      await tester.pump();
      expect(find.text('原影视内容'), findsOneWidget);
      expect(controller.visitedNonMediaTabs, containsAll([movies, shortplay]));
      final enterAgain = controller.onTap(shortplay);
      await tester.pump();
      await enterAgain;
      await tester.pump();
      expect(find.text('短剧目录内容'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('切换到我的 Tab 后刷新用户状态，VIP 用户同步刷新会员资源', (tester) async {
    final controller = _TestRootController(nextVipStatus: true);
    final profile = idx(controller, RootTabId.profile);

    final switching = controller.onTap(profile);
    expect(controller.selectedIndex.value, profile);
    expect(controller.currentIndex.value, 0);
    await tester.pump();
    await switching;

    expect(controller.currentIndex.value, profile);
    expect(controller.vipRefreshCount, 1);
    expect(controller.profileRefreshCount, 1);
    expect(controller.resourceRefreshCount, 1);
  });

  test('普通用户重复刷新状态时不重复拉取会员资源', () async {
    final controller = _TestRootController(nextVipStatus: false);

    await controller.refreshProfileTab();

    expect(controller.vipRefreshCount, 1);
    expect(controller.profileRefreshCount, 1);
    expect(controller.resourceRefreshCount, 0);
  });

  test('VIP 到期后刷新资源，移除已加载的会员源', () async {
    app.isVipUser.value = true;
    final controller = _TestRootController(nextVipStatus: false);

    await controller.refreshProfileTab();

    expect(controller.resourceRefreshCount, 1);
  });

  testWidgets('媒体 Tab 点击先反馈，下一帧显示目标页并保留旧画面', (tester) async {
    final controller = _DeferredTabRootController();
    final live = idx(controller, RootTabId.live);
    controller.currentIndex.value = live;
    controller.selectedIndex.value = live;

    final switching = controller.onTap(0);
    expect(controller.selectedIndex.value, 0);
    expect(controller.currentIndex.value, live);
    await tester.pump();
    expect(controller.currentIndex.value, 0);
    expect(controller.retainedMediaIndex.value, live);
    expect(controller.leavingIndex, live);

    controller.release.complete();
    await switching;
    expect(controller.currentIndex.value, 0);
    expect(controller.retainedMediaIndex.value, isNull);
  });

  testWidgets('媒体清理期间普通页面可继续切换，重返媒体等待资源退出', (tester) async {
    final controller = _DeferredTabRootController();
    final live = idx(controller, RootTabId.live);
    final profile = idx(controller, RootTabId.profile);
    controller.currentIndex.value = live;
    controller.selectedIndex.value = live;

    final switching = controller.onTap(0);
    await tester.pump();
    final toProfile = controller.onTap(profile);
    await tester.pump();
    await toProfile;
    expect(controller.currentIndex.value, profile);
    final toLive = controller.onTap(live);
    expect(controller.selectedIndex.value, live);
    await tester.pump();
    await toLive;
    expect(controller.currentIndex.value, profile);
    controller.release.complete();
    await switching;
    await tester.pump();
    expect(controller.currentIndex.value, live);
    expect(controller.retainedMediaIndex.value, isNull);
  });

  testWidgets('媒体清理失败时保留旧画面并阻止新的媒体页装载', (tester) async {
    final controller = _DeferredTabRootController();
    final live = idx(controller, RootTabId.live);
    controller.currentIndex.value = live;
    controller.selectedIndex.value = live;

    final switching = controller.onTap(0);
    await tester.pump();
    controller.release.completeError(StateError('dispose failed'));
    await switching;

    expect(controller.currentIndex.value, 0);
    expect(controller.retainedMediaIndex.value, live);
    final toLive = controller.onTap(live);
    await tester.pump();
    await toLive;
    expect(controller.currentIndex.value, 0);
    expect(controller.retainedMediaIndex.value, live);
  });

  testWidgets('反复切换普通 Tab 不重新挂载已访问页面', (tester) async {
    final mounts = <int, int>{};
    final controller = _DeferredTabRootController();
    final profile = idx(controller, RootTabId.profile);
    controller.widgets = fiveTabs(
      movies: _MountProbe(index: 0, mounts: mounts),
      profile: _MountProbe(index: profile, mounts: mounts),
    );
    Get.put<RootController>(controller);
    addTearDown(Get.reset);

    await tester.pumpWidget(const GetMaterialApp(home: RootView()));
    final toProfile = controller.onTap(profile);
    await tester.pump();
    await toProfile;
    await tester.pump();
    final toHome = controller.onTap(0);
    await tester.pump();
    await toHome;
    await tester.pump();
    final toProfileAgain = controller.onTap(profile);
    await tester.pump();
    await toProfileAgain;
    await tester.pump();

    expect(mounts[0], 1);
    expect(mounts[profile], 1);
    await tester.pump();
  });

  testWidgets('同一帧快速连点只装载最后选中的页面', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final mounts = <int, int>{};
    final controller = _DeferredTabRootController();
    final profile = idx(controller, RootTabId.profile);
    controller.widgets = fiveTabs(
      movies: _MountProbe(index: 0, mounts: mounts),
      profile: _MountProbe(index: profile, mounts: mounts),
    );
    Get.put<RootController>(controller);
    addTearDown(Get.reset);
    await tester.pumpWidget(const GetMaterialApp(home: RootView()));

    final first = controller.onTap(profile);
    final second = controller.onTap(0);
    final last = controller.onTap(profile);
    expect(controller.selectedIndex.value, profile);
    expect(controller.currentIndex.value, 0);
    await tester.pump();
    expect(mounts[profile], isNull);
    await Future.wait([first, second, last]);
    await tester.pump();

    expect(controller.currentIndex.value, profile);
    expect(mounts[profile], 1);
  });

  testWidgets('媒体退出途中选回原 Tab 会重新启动播放器', (tester) async {
    final controller = _DeferredTabRootController();
    final live = idx(controller, RootTabId.live);
    controller.currentIndex.value = live;
    controller.selectedIndex.value = live;

    final leave = controller.onTap(0);
    await tester.pump();
    final returnToLive = controller.onTap(live);
    await tester.pump();
    await returnToLive;
    controller.release.complete();
    await leave;

    expect(controller.currentIndex.value, live);
    expect(controller.reactivatedIndex, live);
    expect(controller.retainedMediaIndex.value, isNull);
  });
}

class _FakeMusicPlayer extends MusicPlayerController {
  bool stopped = false;

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  // ignore: must_call_super
  void onClose() {
    stopped = true;
  }
}

class _MountProbe extends StatefulWidget {
  const _MountProbe({required this.index, required this.mounts});

  final int index;
  final Map<int, int> mounts;

  @override
  State<_MountProbe> createState() => _MountProbeState();
}

class _MountProbeState extends State<_MountProbe> {
  @override
  void initState() {
    super.initState();
    widget.mounts.update(widget.index, (count) => count + 1, ifAbsent: () => 1);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

class _DeferredTabRootController extends RootController {
  _DeferredTabRootController() : super(tabs: buildRootTabIds());
  final release = Completer<void>();
  int? leavingIndex;
  int? reactivatedIndex;

  @override
  bool get canRefreshProfileTab => false;

  @override
  Future<void> prepareToLeaveMediaTab(int index) {
    leavingIndex = index;
    return release.future;
  }

  @override
  void resumeMediaTabAfterCleanup(int index) {
    reactivatedIndex = index;
  }
}

class _TestRootController extends RootController {
  _TestRootController({required this.nextVipStatus})
    : super(tabs: buildRootTabIds());

  final bool nextVipStatus;
  int vipRefreshCount = 0;
  int profileRefreshCount = 0;
  int resourceRefreshCount = 0;

  @override
  bool get canRefreshProfileTab => true;

  @override
  Future<bool> refreshVipStatusForProfileTab() async {
    vipRefreshCount++;
    app.isVipUser.value = nextVipStatus;
    return nextVipStatus;
  }

  @override
  Future<void> refreshProfileStateForProfileTab() async {
    profileRefreshCount++;
  }

  @override
  Future<void> refreshResourcesForProfileTab() async {
    resourceRefreshCount++;
  }
}
