import 'dart:async';
import 'dart:io';

import 'package:zhenhe/app/modules/root/controllers/root_controller.dart';
import 'package:zhenhe/app/modules/root/models/root_tab_destination.dart';
import 'package:zhenhe/app/modules/root/views/root_view.dart';
import 'package:zhenhe/app/modules/short_video/controllers/short_video_controller.dart';
import 'package:zhenhe/app_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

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

  test('真实根导航在五个原生平台显示短剧，审核模式固定两项', () {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    for (final platform in TargetPlatform.values) {
      debugDefaultTargetPlatformOverride = platform;
      app.isReviewing.value = false;
      // 五个受支持的原生平台均开放，保留原审核导航身份。
      final expectedShortplay = platform != TargetPlatform.fuchsia;
      expect(
        RootController().tabIds,
        buildRootTabIds(reviewMode: false, showShortplay: expectedShortplay),
      );
      app.isReviewing.value = true;
      expect(RootController().tabIds, [RootTabId.tool, RootTabId.profile]);
    }
  });

  testWidgets('移动端验证导航同时保留首页并增加独立短剧入口', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final controller = _DeferredTabRootController(showShortplay: true);
    controller.widgets = const [
      Text('首页内容'),
      SizedBox(),
      Text('新短剧内容'),
      Text('我的内容'),
    ];
    Get.put<RootController>(controller);
    addTearDown(Get.reset);
    await tester.pumpWidget(const GetMaterialApp(home: RootView()));

    expect(find.text('首页内容'), findsOneWidget);
    expect(find.text('短剧'), findsOneWidget);
    expect(tester.widget<GlassTabBar>(find.byType(GlassTabBar)).tabs.length, 4);
  });

  testWidgets('新增短剧后我的仍刷新，短剧不触发个人页刷新', (tester) async {
    final controller = _TestRootController(
      nextVipStatus: false,
      showShortplay: true,
    );
    addTearDown(Get.reset);
    final toDrama = controller.onTap(2);
    await tester.pump();
    await toDrama;
    expect(controller.currentIndex.value, 2);
    expect(controller.profileRefreshCount, 0);
    expect(controller.isMediaTab(2), isFalse);
    final toProfile = controller.onTap(3);
    await tester.pump();
    await toProfile;
    expect(controller.currentIndex.value, 3);
    expect(controller.profileRefreshCount, 1);
    expect(controller.visitedNonMediaTabs, contains(2));
    expect(Get.isRegistered<ShortVideoController>(), isFalse);
  });

  testWidgets('电视退出到短剧目录不阻塞，点回电视仍等待清理', (tester) async {
    final controller = _DeferredTabRootController(showShortplay: true);
    controller.currentIndex.value = 1;
    controller.selectedIndex.value = 1;
    final toCatalog = controller.onTap(2);
    await tester.pump();
    expect(controller.currentIndex.value, 2);
    expect(controller.retainedMediaIndex.value, 1);
    final back = controller.onTap(1);
    await tester.pump();
    await back;
    controller.release.complete();
    await toCatalog;
    expect(controller.currentIndex.value, 1);
    expect(controller.reactivatedIndex, 1);
    expect(controller.retainedMediaIndex.value, isNull);
  });

  testWidgets('短剧目录系统返回切回首页', (tester) async {
    addTearDown(Get.reset);
    final controller = _TestRootController(
      nextVipStatus: false,
      showShortplay: true,
    );
    final enter = controller.onTap(2);
    await tester.pump();
    await enter;
    expect(controller.handleBackPressed(), isFalse);
    await tester.pump();
    expect(controller.currentIndex.value, 0);
    expect(controller.visitedNonMediaTabs, contains(2));
  });

  for (final width in [390.0, 820.0]) {
    testWidgets('新Tab在宽度$width保留目录和首页状态', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final controller = _TestRootController(
        nextVipStatus: false,
        showShortplay: true,
      );
      controller.widgets = const [
        Text('原首页内容'),
        SizedBox(),
        Text('短剧目录内容'),
        Text('个人页内容'),
      ];
      Get.put<RootController>(controller);
      addTearDown(Get.reset);
      await tester.pumpWidget(const GetMaterialApp(home: RootView()));
      await tester.tap(find.text('短剧'));
      await tester.pump();
      await tester.pump();
      expect(find.text('短剧目录内容'), findsOneWidget);
      expect(Get.isRegistered<ShortVideoController>(), isFalse);
      final home = controller.onTap(0);
      await tester.pump();
      await home;
      await tester.pump();
      expect(find.text('原首页内容'), findsOneWidget);
      expect(controller.visitedNonMediaTabs, containsAll([0, 2]));
      final enterAgain = controller.onTap(2);
      await tester.pump();
      await enterAgain;
      await tester.pump();
      expect(find.text('短剧目录内容'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('切换到我的 Tab 后刷新用户状态，VIP 用户同步刷新会员资源', (tester) async {
    final controller = _TestRootController(nextVipStatus: true);

    final switching = controller.onTap(2);
    expect(controller.selectedIndex.value, 2);
    expect(controller.currentIndex.value, 0);
    await tester.pump();
    await switching;

    expect(controller.currentIndex.value, 2);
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
    controller.currentIndex.value = 1;
    controller.selectedIndex.value = 1;

    final switching = controller.onTap(0);
    expect(controller.selectedIndex.value, 0);
    expect(controller.currentIndex.value, 1);
    await tester.pump();
    expect(controller.currentIndex.value, 0);
    expect(controller.retainedMediaIndex.value, 1);
    expect(controller.leavingIndex, 1);

    controller.release.complete();
    await switching;
    expect(controller.currentIndex.value, 0);
    expect(controller.retainedMediaIndex.value, isNull);
  });

  testWidgets('媒体清理期间普通页面可继续切换，重返媒体等待资源退出', (tester) async {
    final controller = _DeferredTabRootController();
    controller.currentIndex.value = 1;
    controller.selectedIndex.value = 1;

    final switching = controller.onTap(0);
    await tester.pump();
    final toProfile = controller.onTap(2);
    await tester.pump();
    await toProfile;
    expect(controller.currentIndex.value, 2);
    final toLive = controller.onTap(1);
    expect(controller.selectedIndex.value, 1);
    await tester.pump();
    await toLive;
    expect(controller.currentIndex.value, 2);
    controller.release.complete();
    await switching;
    await tester.pump();
    expect(controller.currentIndex.value, 1);
    expect(controller.retainedMediaIndex.value, isNull);
  });

  testWidgets('媒体清理失败时保留旧画面并阻止新的媒体页装载', (tester) async {
    final controller = _DeferredTabRootController();
    controller.currentIndex.value = 1;
    controller.selectedIndex.value = 1;

    final switching = controller.onTap(0);
    await tester.pump();
    controller.release.completeError(StateError('dispose failed'));
    await switching;

    expect(controller.currentIndex.value, 0);
    expect(controller.retainedMediaIndex.value, 1);
    final toLive = controller.onTap(1);
    await tester.pump();
    await toLive;
    expect(controller.currentIndex.value, 0);
    expect(controller.retainedMediaIndex.value, 1);
  });

  testWidgets('反复切换普通 Tab 不重新挂载已访问页面', (tester) async {
    final mounts = <int, int>{};
    final controller = _DeferredTabRootController();
    controller.widgets = [
      _MountProbe(index: 0, mounts: mounts),
      const SizedBox(),
      _MountProbe(index: 2, mounts: mounts),
    ];
    Get.put<RootController>(controller);
    addTearDown(Get.reset);

    await tester.pumpWidget(const GetMaterialApp(home: RootView()));
    final toProfile = controller.onTap(2);
    await tester.pump();
    await toProfile;
    await tester.pump();
    final toHome = controller.onTap(0);
    await tester.pump();
    await toHome;
    await tester.pump();
    final toProfileAgain = controller.onTap(2);
    await tester.pump();
    await toProfileAgain;
    await tester.pump();

    expect(mounts[0], 1);
    expect(mounts[2], 1);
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
    controller.widgets = [
      _MountProbe(index: 0, mounts: mounts),
      const SizedBox(),
      _MountProbe(index: 2, mounts: mounts),
    ];
    Get.put<RootController>(controller);
    addTearDown(Get.reset);
    await tester.pumpWidget(const GetMaterialApp(home: RootView()));

    final first = controller.onTap(2);
    final second = controller.onTap(0);
    final last = controller.onTap(2);
    expect(controller.selectedIndex.value, 2);
    expect(controller.currentIndex.value, 0);
    await tester.pump();
    expect(
      tester.widget<GlassTabBar>(find.byType(GlassTabBar)).selectedIndex,
      2,
    );
    expect(mounts[2], isNull);
    await Future.wait([first, second, last]);
    await tester.pump();

    expect(controller.currentIndex.value, 2);
    expect(mounts[2], 1);
  });

  testWidgets('媒体退出途中选回原 Tab 会重新启动播放器', (tester) async {
    final controller = _DeferredTabRootController();
    controller.currentIndex.value = 1;
    controller.selectedIndex.value = 1;

    final leave = controller.onTap(0);
    await tester.pump();
    final returnToLive = controller.onTap(1);
    await tester.pump();
    await returnToLive;
    controller.release.complete();
    await leave;

    expect(controller.currentIndex.value, 1);
    expect(controller.reactivatedIndex, 1);
    expect(controller.retainedMediaIndex.value, isNull);
  });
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
  _DeferredTabRootController({bool showShortplay = false})
    : super(
        tabs: buildRootTabIds(reviewMode: false, showShortplay: showShortplay),
      );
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
  _TestRootController({required this.nextVipStatus, bool showShortplay = false})
    : super(
        tabs: buildRootTabIds(reviewMode: false, showShortplay: showShortplay),
      );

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
