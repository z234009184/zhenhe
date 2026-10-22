import 'dart:async';

import 'package:zhenhe/app/modules/short_video/controllers/short_video_controller.dart';
import 'package:zhenhe/app/modules/short_video/controllers/short_drama_player_controller.dart';
import 'package:zhenhe/app/services/short_drama_repository.dart';
import 'package:zhenhe/app/services/short_drama_follow_service.dart';
import 'package:zhenhe/app/modules/short_video/views/short_video_view.dart';
import 'package:zhenhe/app_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final systemBack in [false, true]) {
    testWidgets('短剧页${systemBack ? '系统' : '按钮'}返回停止播放', (tester) async {
      app = AppSession();
      final controller = _PageController();
      Get.put<ShortVideoController>(controller);
      addTearDown(Get.reset);
      final player = _DeferredPlayer();
      addTearDown(player.sleepTimer.dispose);
      await tester.pumpWidget(
        GetMaterialApp(
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ShortVideoView(),
                    ),
                  ),
                  child: const Text('首页入口'),
                ),
              );
            },
          ),
        ),
      );
      await tester.tap(find.text('首页入口'));
      await tester.pumpAndSettle();
      controller.registerPlayerController(player);
      expect(find.text('推荐'), findsOneWidget);
      expect(find.text('剧场'), findsOneWidget);
      expect(find.text('追剧'), findsOneWidget);
      if (systemBack) {
        await tester.binding.handlePopRoute();
      } else {
        await tester.tap(find.byTooltip('返回'));
      }
      await tester.pump();
      expect(controller.isPageVisible.value, isFalse);
      expect(player.cleanupCount, 1);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(ShortVideoView), findsOneWidget);
      player.release.complete();
      await tester.pumpAndSettle();
      expect(find.byType(ShortVideoView), findsNothing);
      expect(find.text('首页入口'), findsOneWidget);
      expect(player.cleanupCount, 1);
      expect(tester.takeException(), isNull);
    });
  }

  test('退出短剧页立即隐藏播放，重复退出共用一次资源清理', () async {
    final controller = ShortVideoController(
      repository: ShortDramaRepository(),
      followService: ShortDramaFollowService(),
    );
    final player = _DeferredPlayer();
    addTearDown(player.sleepTimer.dispose);
    controller.registerPlayerController(player);

    var finished = false;
    final first = controller.prepareToLeavePage().then((_) => finished = true);
    final second = controller.prepareToLeavePage();
    expect(controller.isPageVisible.value, isFalse);
    expect(player.cleanupCount, 1);
    expect(finished, isFalse);
    controller.setPageVisible(true);
    expect(controller.isPageVisible.value, isFalse);

    player.release.complete();
    await Future.wait([first, second]);
    expect(finished, isTrue);
    expect(player.cleanupCount, 1);
  });
}

class _PageController extends ShortVideoController {
  _PageController()
    : super(
        repository: ShortDramaRepository(),
        followService: ShortDramaFollowService(),
      );

  // 页面测试仅隔离初始化时的真实存储与网络请求。
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _DeferredPlayer extends ShortDramaPlayerController {
  final release = Completer<void>();
  int cleanupCount = 0;

  @override
  Future<void> prepareToLeaveTab() {
    cleanupCount++;
    return release.future;
  }
}
