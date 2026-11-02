import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/design/components/zh_bottom_bar.dart';
import 'package:zhenhe/app/design/components/zh_loading.dart';
import 'package:zhenhe/app/design/components/zh_side_rail.dart';
import 'package:zhenhe/app/modules/media/controllers/media_home_controller.dart';
import 'package:zhenhe/app/modules/music_player/controllers/music_player_controller.dart';
import 'package:zhenhe/app/modules/music_player/models/track_model.dart';
import 'package:zhenhe/app/modules/music_player/views/mini_player_widget.dart';
import 'package:zhenhe/app/modules/root/controllers/root_controller.dart';
import 'package:zhenhe/app/modules/root/models/root_tab_destination.dart';
import 'package:zhenhe/app/modules/root/views/root_view.dart';
import 'package:zhenhe/app_session.dart';

/// T20 验收：底栏 / 侧栏断点、迷你播放条与媒体切换遮罩。
void main() {
  late _ViewRootController controller;

  setUp(() {
    Get.testMode = true;
    Get.reset();
    app = AppSession();
    controller = _ViewRootController();
    controller.widgets = const [
      Text('影视内容'),
      Text('短剧内容'),
      SizedBox(),
      Text('文音内容'),
      Text('我的内容'),
    ];
    Get.put<RootController>(controller);
  });

  tearDown(Get.reset);

  int idx(RootTabId id) => controller.tabIds.indexOf(id);

  Future<void> pump(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const GetMaterialApp(home: RootView()));
    await tester.pump();
  }

  testWidgets('窄屏显示五项底栏，不显示侧栏', (tester) async {
    await pump(tester, 390);
    expect(find.byType(ZhBottomBar), findsOneWidget);
    expect(find.byType(ZhSideRail), findsNothing);
    final bar = tester.widget<ZhBottomBar>(find.byType(ZhBottomBar));
    expect(bar.items.map((e) => e.label), ['影视', '短剧', '直播', '文音', '我的']);
    expect(bar.currentIndex, 0);
  });

  testWidgets('点击底栏切换 Tab', (tester) async {
    await pump(tester, 390);
    await tester.tap(
      find.descendant(of: find.byType(ZhBottomBar), matching: find.text('我的')),
    );
    await tester.pump();
    await tester.pump();
    expect(controller.selectedIndex.value, idx(RootTabId.profile));
    expect(find.text('我的内容'), findsOneWidget);
  });

  testWidgets('600 宽显示收起侧栏与系统通知 logo', (tester) async {
    await pump(tester, 700);
    expect(find.byType(ZhBottomBar), findsNothing);
    final rail = tester.widget<ZhSideRail>(find.byType(ZhSideRail));
    expect(rail.extended, isFalse);
    expect(rail.items.length, 5);
    expect(find.byTooltip('系统通知'), findsOneWidget);
  });

  testWidgets('900 宽展开侧栏', (tester) async {
    await pump(tester, 1000);
    expect(tester.widget<ZhSideRail>(find.byType(ZhSideRail)).extended, isTrue);
  });

  group('迷你播放条', () {
    late _FakeMusicPlayer player;

    setUp(() {
      player =
          Get.put<MusicPlayerController>(_FakeMusicPlayer())
              as _FakeMusicPlayer;
    });

    testWidgets('无曲目时不显示', (tester) async {
      await pump(tester, 390);
      expect(find.byType(MiniPlayerWidget), findsNothing);
    });

    testWidgets('有曲目时在影视 Tab 显示，点击切到文音并展开全屏', (tester) async {
      final media = Get.put(
        MediaHomeController(
          isVip: () => true,
          showVipEntry: () => true,
          onRequireVip: () {},
        ),
      );
      media.select(MediaSegment.reading);
      player.showTrack();
      await pump(tester, 390);
      expect(find.byType(MiniPlayerWidget), findsOneWidget);
      final barTop = tester.getTopLeft(find.byType(ZhBottomBar)).dy;
      expect(
        tester.getBottomLeft(find.byType(MiniPlayerWidget)).dy,
        lessThanOrEqualTo(barTop),
      );

      await tester.tap(find.text('正在播放的歌曲'));
      await tester.pump();
      await tester.pump();
      expect(controller.currentIndex.value, idx(RootTabId.media));
      expect(media.segment.value, MediaSegment.music);
      expect(player.showFullPlayer.value, isTrue);
    });

    testWidgets('文音音乐分段内不重复显示，阅读分段内显示', (tester) async {
      final media = Get.put(
        MediaHomeController(
          isVip: () => true,
          showVipEntry: () => true,
          onRequireVip: () {},
        ),
      );
      player.showTrack();
      await pump(tester, 390);
      final toMedia = controller.onTap(idx(RootTabId.media));
      await tester.pump();
      await toMedia;
      await tester.pump();
      expect(media.segment.value, MediaSegment.music);
      expect(find.byType(MiniPlayerWidget), findsNothing);

      media.select(MediaSegment.reading);
      await tester.pump();
      expect(find.byType(MiniPlayerWidget), findsOneWidget);
    });

    testWidgets('宽屏在内容区底部显示', (tester) async {
      player.showTrack();
      await pump(tester, 1000);
      expect(find.byType(MiniPlayerWidget), findsOneWidget);
      expect(
        tester.getTopLeft(find.byType(MiniPlayerWidget)).dx,
        greaterThanOrEqualTo(tester.getTopRight(find.byType(ZhSideRail)).dx),
      );
    });
  });

  testWidgets('直播清理期间重返直播显示切换遮罩', (tester) async {
    controller.release = Completer<void>();
    final live = idx(RootTabId.live);
    controller.currentIndex.value = live;
    controller.selectedIndex.value = live;
    await pump(tester, 390);

    unawaited(controller.onTap(0));
    await tester.pump();
    // 重返直播要等清理完成才会结束，先检查遮罩，再放行清理。
    unawaited(controller.onTap(live));
    await tester.pump();
    await tester.pump();
    expect(find.byType(ZhLoading), findsOneWidget);
    expect(find.text('正在切换页面…'), findsOneWidget);

    // 切换流程内部等待帧结束，用推进帧代替直接 await。
    controller.release.complete();
    for (var i = 0; i < 5; i++) {
      await tester.pump();
    }
    expect(controller.currentIndex.value, live);
    expect(find.byType(ZhLoading), findsNothing);
  });
}

class _ViewRootController extends RootController {
  _ViewRootController() : super(tabs: buildRootTabIds());

  /// 须在 testWidgets 内部创建，否则完成回调落在真实异步区而无法被推进。
  Completer<void> release = Completer<void>();

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  bool get canRefreshProfileTab => false;

  @override
  Future<void> prepareToLeaveMediaTab(int index) => release.future;

  @override
  void resumeMediaTabAfterCleanup(int index) {}
}

class _FakeMusicPlayer extends MusicPlayerController {
  final Rx<Track?> _track = Rx<Track?>(null);

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Track? get currentTrack => _track.value;

  @override
  bool get isPlaying => true;

  @override
  bool get isLoading => false;

  @override
  double get progressPercent => 0.35;

  void showTrack() {
    _track.value = Track(
      uid: 'playing-track',
      source: 'netease',
      title: '正在播放的歌曲',
      artist: '测试歌手',
    );
  }
}
