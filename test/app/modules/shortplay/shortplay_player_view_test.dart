import 'dart:async';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_player_route_controller.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_player_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class ClosingPlayer extends ShortplayPlayerRouteController {
  ClosingPlayer()
    : super(
        series: const ShortplaySeries(id: 'test', title: '测试剧'),
      );
  final stopped = Completer<void>();
  int closeCalls = 0;
  bool failFirstClose = false;
  @override
  void onReady() {}
  @override
  Future<void> close() {
    closeCalls++;
    if (failFirstClose && closeCalls == 1) {
      return Future.error(StateError('cleanup'));
    }
    return stopped.future;
  }
}

void main() {
  tearDown(Get.reset);
  testWidgets('首次加载中退出失败显示重试退出，不能退化成无效播放按钮', (tester) async {
    final c = ClosingPlayer()
      ..failFirstClose = true
      ..opening.value = true;
    Get.put<ShortplayPlayerRouteController>(c);
    await tester.pumpWidget(
      GetMaterialApp(home: const Scaffold(body: Text('目录'))),
    );
    unawaited(Get.to<void>(() => const ShortplayPlayerView()));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('正在准备剧集'), findsNothing);
    expect(find.text('正在准备画面'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('播放资源释放失败，请再次点击返回'), findsOneWidget);
    expect(find.text('重新播放'), findsNothing);
    await tester.tap(find.text('重试返回'));
    await tester.pump();
    expect(c.closeCalls, 2);
    c.stopped.complete();
    await tester.pumpAndSettle();
    expect(find.text('目录'), findsOneWidget);
  });
  testWidgets('系统返回等待播放器释放，重复返回不重复清理', (tester) async {
    final c =
        Get.put<ShortplayPlayerRouteController>(ClosingPlayer())
            as ClosingPlayer;
    await tester.pumpWidget(
      GetMaterialApp(home: const Scaffold(body: Text('目录'))),
    );
    unawaited(Get.to<void>(() => const ShortplayPlayerView()));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('正在停止播放'), findsNothing);
    expect(c.closeCalls, 1);
    expect(find.text('测试剧'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(c.closeCalls, 1);
    c.stopped.complete();
    await tester.pumpAndSettle();
    expect(find.text('目录'), findsOneWidget);
    expect(find.text('测试剧'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
