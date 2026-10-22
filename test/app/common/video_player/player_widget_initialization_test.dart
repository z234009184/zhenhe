import 'package:zhenhe/app/common/error_widget.dart';
import 'package:zhenhe/app/common/video_player/player_controller.dart';
import 'package:zhenhe/app/common/video_player/player_widget.dart';
import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:video_player/video_player.dart';

void main() {
  late _WidgetPlayerController controller;

  setUp(() {
    Get.testMode = true;
    controller = _WidgetPlayerController()
      ..movieEntity = MovieDetailEntity()
      ..isLock = true
      ..episodes = [MovieEpisodeEntity()];
    Get.put<PlayerController>(controller);
  });

  tearDown(() {
    Get.reset();
    Get.testMode = false;
  });

  Future<void> mount(WidgetTester tester, {VoidCallback? beforeLayout}) async {
    await tester.pumpWidget(
      MaterialApp(
        home: _BeforeLayout(
          callback: beforeLayout ?? () {},
          child: const PlayerWidget(),
        ),
      ),
    );
  }

  for (final state in [
    PlayerState.playing,
    PlayerState.paused,
    PlayerState.completed,
  ]) {
    testWidgets('$state 状态但控制器为空时显示加载提示，不创建视频组件', (tester) async {
      controller.playerState.value = state;
      await mount(tester);

      expect(tester.takeException(), isNull);
      expect(find.byType(VideoPlayer), findsNothing);
      expect(find.textContaining('视频加载中'), findsOneWidget);
    });
  }

  testWidgets('构建后、布局前状态变为播放，但控制器仍为空时不红屏', (tester) async {
    controller.playerState.value = PlayerState.loading;
    await mount(
      tester,
      beforeLayout: () => controller.playerState.value = PlayerState.playing,
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(VideoPlayer), findsNothing);
    expect(find.textContaining('视频加载中'), findsOneWidget);
  });

  testWidgets('控制器未初始化时保持加载提示', (tester) async {
    final player = VideoPlayerController.asset('test.mp4');
    addTearDown(player.dispose);
    controller.vodController = player;
    controller.playerState.value = PlayerState.playing;
    await mount(tester);

    expect(tester.takeException(), isNull);
    expect(find.byType(VideoPlayer), findsNothing);
    expect(find.textContaining('视频加载中'), findsOneWidget);
  });

  testWidgets('布局前替换控制器后只渲染当前实例', (tester) async {
    final oldPlayer = VideoPlayerController.asset('old.mp4');
    final currentPlayer = VideoPlayerController.asset('current.mp4');
    for (final player in [oldPlayer, currentPlayer]) {
      player.value = const VideoPlayerValue(
        duration: Duration(minutes: 1),
        isInitialized: true,
        size: Size(1920, 1080),
      );
      addTearDown(player.dispose);
    }
    controller.vodController = oldPlayer;
    controller.playerState.value = PlayerState.paused;
    await mount(
      tester,
      beforeLayout: () => controller.vodController = currentPlayer,
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(VideoPlayer), findsOneWidget);
    expect(
      tester.widget<VideoPlayer>(find.byType(VideoPlayer)).controller,
      same(currentPlayer),
    );
  });

  testWidgets('初始化失败且控制器为空时保留错误重试入口', (tester) async {
    controller.playerState.value = PlayerState.error;
    await mount(tester);

    expect(tester.takeException(), isNull);
    expect(find.byType(VideoPlayer), findsNothing);
    expect(find.byType(ErrorAnimateWidget), findsOneWidget);
    await tester.tap(find.textContaining('点击重试'));
    expect(controller.retryCount, 1);
  });
}

// 只隔离系统服务与其他控制层；实际 PlayerWidget 和视频组件参与测试。
class _WidgetPlayerController extends PlayerController {
  _WidgetPlayerController() : super(playerTypeProvider: () => 0);

  int retryCount = 0;

  @override
  // 隔离原生服务初始化，保留真实的播放器状态和界面构建。
  // ignore: must_call_super
  void onInit() {}

  @override
  void onClose() => sleepTimer.dispose();

  @override
  bool get isInitialized => false;

  @override
  void replay() => retryCount++;
}

// 模拟 GetBuilder 构建结束后、内层 LayoutBuilder 执行前的状态切换。
class _BeforeLayout extends SingleChildRenderObjectWidget {
  const _BeforeLayout({required this.callback, required super.child});

  final VoidCallback callback;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _BeforeLayoutRenderObject(callback);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _BeforeLayoutRenderObject renderObject,
  ) => renderObject.callback = callback;
}

class _BeforeLayoutRenderObject extends RenderProxyBox {
  _BeforeLayoutRenderObject(this.callback);

  VoidCallback callback;

  @override
  void performLayout() {
    callback();
    super.performLayout();
  }
}
