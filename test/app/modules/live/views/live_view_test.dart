import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/design/theme/theme_manager.dart';
import 'package:zhenhe/app/modules/live/controllers/live_controller.dart';
import 'package:zhenhe/app/modules/live/data/live_channel.dart';
import 'package:zhenhe/app/modules/live/views/live_view.dart';
import 'package:zhenhe/app/modules/root/controllers/root_controller.dart';
import 'package:zhenhe/app/modules/root/models/root_tab_destination.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:m3u_parser_nullsafe/m3u_parser_nullsafe.dart';
import 'package:video_player/video_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Brightness originalBrightness;

  setUp(() {
    originalBrightness = ThemeManager.currentBrightness.value;
    Get.testMode = true;
  });

  tearDown(() {
    ThemeManager.currentBrightness.value = originalBrightness;
    Get.reset();
  });

  testWidgets('点播进度只刷新可见控制栏，隐藏后取消进度监听', (tester) async {
    final controller = _registerControllers();
    _setChannels(controller, {
      '央视频道': [_channel('CCTV-1')],
    });
    final video = VideoPlayerController.networkUrl(
      Uri.parse('https://example.com/test.mp4'),
    );
    video.value = const VideoPlayerValue(
      duration: Duration(minutes: 3),
      size: Size(640, 360),
      isInitialized: true,
    );
    controller.videoController = video;
    controller.isCurrentSourceVod.value = true;
    await _pumpLiveView(
      tester,
      presentation: LiveViewPresentation.tab,
      size: const Size(390, 844),
    );
    final frame = tester.widget<VideoPlayer>(find.byType(VideoPlayer));
    video.value = video.value.copyWith(position: const Duration(seconds: 42));
    await tester.pump();
    expect(find.text('00:42'), findsOneWidget);
    expect(
      identical(tester.widget<VideoPlayer>(find.byType(VideoPlayer)), frame),
      isTrue,
    );
    expect(
      find.byType(ValueListenableBuilder<VideoPlayerValue>),
      findsOneWidget,
    );

    controller.showControls.value = false;
    await tester.pump();
    expect(find.byType(ValueListenableBuilder<VideoPlayerValue>), findsNothing);
    video.value = video.value.copyWith(position: const Duration(seconds: 48));
    controller.showControls.value = true;
    await tester.pump();
    expect(find.text('00:48'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await video.dispose();
  });

  testWidgets('Tab 模式使用手机上播下选且无返回按钮', (tester) async {
    final controller = _registerControllers();
    _setChannels(controller, {
      '央视频道': [_channel('CCTV-1')],
    });
    await _pumpLiveView(
      tester,
      presentation: LiveViewPresentation.tab,
      size: const Size(390, 844),
    );

    expect(find.byKey(const ValueKey('live-mobile-layout')), findsOneWidget);
    expect(find.byKey(const ValueKey('live-back-button')), findsNothing);
    expect(
      find.byKey(const ValueKey('live-channel-directory')),
      findsOneWidget,
    );

    final safePadding = tester.widget<Padding>(
      find.byKey(const ValueKey('live-tab-safe-padding')),
    );
    expect(safePadding.padding, const EdgeInsets.only(bottom: 92));
  });

  testWidgets('独立路由显示返回按钮', (tester) async {
    final controller = _registerControllers();
    _setChannels(controller, {
      '央视频道': [_channel('CCTV-1')],
    });
    await _pumpLiveView(
      tester,
      presentation: LiveViewPresentation.standalone,
      size: const Size(390, 844),
    );

    expect(find.byKey(const ValueKey('live-back-button')), findsOneWidget);
  });

  testWidgets('320dp 窄屏控制栏不溢出', (tester) async {
    final controller = _registerControllers();
    _setChannels(controller, {
      '央视频道': [_channel('CCTV-1')],
    });
    await _pumpLiveView(
      tester,
      presentation: LiveViewPresentation.tab,
      size: const Size(320, 700),
    );

    expect(find.byKey(const ValueKey('live-mobile-layout')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('宽屏使用播放器与频道目录双栏', (tester) async {
    final controller = _registerControllers();
    _setChannels(controller, {
      '央视频道': [_channel('CCTV-1')],
    });
    await _pumpLiveView(
      tester,
      presentation: LiveViewPresentation.tab,
      size: const Size(1024, 768),
    );

    expect(find.byKey(const ValueKey('live-wide-layout')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('live-channel-directory')),
      findsOneWidget,
    );
  });

  testWidgets('320dp 大字体下频道分组可浏览且不触发播放', (tester) async {
    final controller = _registerControllers();
    _setChannels(controller, {
      '央视频道': [_channel('CCTV-1')],
      '地方卫视频道': [_channel('湖南卫视')],
    });
    await _pumpLiveView(
      tester,
      presentation: LiveViewPresentation.tab,
      size: const Size(320, 900),
      textScale: 1.6,
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('live-group-1')));
    await tester.pumpAndSettle();
    expect(controller.selectedGroupIndex.value, 1);
    expect(controller.currentGroupIndex.value, 0);
    expect(find.text('湖南卫视'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('播放器上滑切换下一频道，短拖动不切换', (tester) async {
    final controller = _registerControllers();
    _setChannels(controller, {
      '央视频道': [_channel('CCTV-1'), _channel('CCTV-2')],
    });
    await _pumpLiveView(
      tester,
      presentation: LiveViewPresentation.tab,
      size: const Size(390, 844),
    );

    await tester.drag(
      find.byKey(const ValueKey('live-player')),
      const Offset(0, -20),
    );
    await tester.pump();
    expect(controller.currentChannelIndex.value, 0);

    await tester.drag(
      find.byKey(const ValueKey('live-player')),
      const Offset(0, -90),
    );
    await tester.pump(const Duration(milliseconds: 20));
    expect(controller.currentChannelIndex.value, 1);
    expect(
      find.byKey(const ValueKey('live-channel-switch-hint')),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('横滑频道页只改变浏览分组', (tester) async {
    final controller = _registerControllers();
    _setChannels(controller, {
      '央视频道': [_channel('CCTV-1')],
      '卫视频道': [_channel('湖南卫视')],
    });
    await _pumpLiveView(
      tester,
      presentation: LiveViewPresentation.tab,
      size: const Size(390, 844),
    );

    await tester.drag(
      find.byKey(const ValueKey('live-group-pages')),
      const Offset(-320, 0),
    );
    await tester.pumpAndSettle();

    expect(controller.selectedGroupIndex.value, 1);
    expect(controller.currentGroupIndex.value, 0);
  });

  testWidgets('点击频道后同步播放索引', (tester) async {
    final controller = _registerControllers();
    _setChannels(controller, {
      '央视频道': [_channel('CCTV-1'), _channel('CCTV-2')],
    });
    await _pumpLiveView(
      tester,
      presentation: LiveViewPresentation.tab,
      size: const Size(390, 844),
    );

    await tester.tap(find.byKey(const ValueKey('live-channel-0-1')));
    await tester.pump();

    expect(controller.currentChannelIndex.value, 1);
    expect(controller.selectedChannelIndex.value, 1);
  });

  testWidgets('加载、空态、失败提示和 Logo 回退可见', (tester) async {
    final controller = _registerControllers();
    controller.isLoading.value = true;
    await _pumpLiveView(
      tester,
      presentation: LiveViewPresentation.tab,
      size: const Size(390, 844),
    );
    expect(find.byKey(const ValueKey('live-loading-state')), findsOneWidget);

    controller.isLoading.value = false;
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('live-empty-state')), findsOneWidget);

    _setChannels(controller, {
      '央视频道': [_channel('CCTV-1')],
    });
    controller.errorMessage.value = '频道加载失败，请稍后重试';
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('live-error-banner')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('live-logo-placeholder-CCTV-1')),
      findsWidgets,
    );
  });

  testWidgets('白天和黑夜模式均使用应用主题背景', (tester) async {
    final controller = _registerControllers();
    _setChannels(controller, {
      '央视频道': [_channel('CCTV-1')],
    });

    ThemeManager.currentBrightness.value = Brightness.light;
    await _pumpLiveView(
      tester,
      presentation: LiveViewPresentation.tab,
      size: const Size(390, 844),
    );
    expect(
      tester.widgetList<Scaffold>(find.byType(Scaffold)).last.backgroundColor,
      AppColors.background,
    );

    ThemeManager.currentBrightness.value = Brightness.dark;
    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpLiveView(
      tester,
      presentation: LiveViewPresentation.tab,
      size: const Size(390, 844),
    );
    expect(
      tester.widgetList<Scaffold>(find.byType(Scaffold)).last.backgroundColor,
      AppColors.background,
    );
  });
}

_TestLiveController _registerControllers() {
  Get.put<RootController>(_TestRootController());
  final rootController = Get.find<RootController>();
  rootController.currentIndex.value = 1;
  return Get.put<LiveController>(_TestLiveController()) as _TestLiveController;
}

void _setChannels(
  _TestLiveController controller,
  Map<String, List<LiveChannel>> channels,
) {
  controller.liveMapList.value = channels;
  controller.isLoading.value = false;
  controller.errorMessage.value = '';
}

Future<void> _pumpLiveView(
  WidgetTester tester, {
  required LiveViewPresentation presentation,
  required Size size,
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    GetMaterialApp(
      theme: ThemeData(brightness: ThemeManager.currentBrightness.value),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: LiveView(presentation: presentation),
    ),
  );
  await tester.pump();
}

LiveChannel _channel(String name, {String? logo}) {
  return LiveChannel.fromM3uItems([
    M3uItem(
      duration: -1,
      title: name,
      groupTitle: '测试分组',
      attributes: {
        'tvg-id': name,
        'tvg-name': name,
        if (logo != null) 'tvg-logo': logo,
      },
      link: 'https://example.com/$name.m3u8',
    ),
  ]);
}

class _TestRootController extends RootController {
  _TestRootController() : super(tabs: buildRootTabIds());

  // 测试替身不启动真实 AppSession、隐私锁和页面绑定。
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _TestLiveController extends LiveController {
  // 测试替身不拉取真实 M3U，也不创建播放器动画控制器。
  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<void> switchChannel(int groupIndex, int index) async {
    currentGroupIndex.value = groupIndex;
    currentChannelIndex.value = index;
    selectedGroupIndex.value = groupIndex;
    selectedChannelIndex.value = index;
    update(['groupList']);
  }

  // 未初始化真实动画与网络资源，因此不调用生产控制器的清理逻辑。
  @override
  // ignore: must_call_super
  void onClose() {}
}
