import 'dart:async';

import 'package:zhenhe/app/services/playback/playback_resume_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class _Player extends GetxController {
  bool closed = false;

  @override
  void onClose() {
    closed = true;
    super.onClose();
  }
}

class _Detail extends GetxController {
  final player = Get.put(_Player());
  bool closed = false;

  @override
  void onClose() {
    closed = true;
    super.onClose();
  }
}

void main() {
  final created = <_Detail>[];

  setUp(created.clear);
  tearDown(Get.reset);

  Future<void> mount(WidgetTester tester, {bool firstPlayer = false}) async {
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: firstPlayer ? '/player' : '/root',
        getPages: [
          GetPage(
            name: '/root',
            page: () => const Scaffold(body: Text('首页')),
          ),
          GetPage(
            name: '/player',
            binding: BindingsBuilder(() {
              Get.lazyPut<_Detail>(() {
                final detail = _Detail();
                created.add(detail);
                return detail;
              });
            }),
            page: () {
              Get.find<_Detail>();
              return const PopScope(
                canPop: false,
                child: Scaffold(body: Text('播放页')),
              );
            },
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    if (!firstPlayer) {
      unawaited(Get.toNamed<void>('/player'));
      await tester.pumpAndSettle();
    }
  }

  testWidgets('同名恢复必须在旧路由释放后创建仍有效的详情和播放器', (tester) async {
    await mount(tester);
    final old = created.single;
    final navigating = () async {
      final allowed = await PlaybackResumeNavigation.leaveCurrentPlayer(
        playerRoutes: const {'/player'},
        fallbackRoute: '/root',
        isCurrent: () => true,
      );
      expectSync(allowed, true);
      expectSync(old.closed, true);
      expectSync(old.player.closed, true);
      unawaited(Get.toNamed<void>('/player'));
    }();
    await tester.pumpAndSettle();
    await navigating;
    await tester.pumpAndSettle();
    expect(created, hasLength(2));
    expect(old.closed, true);
    expect(created.last.closed, false);
    expect(created.last.player.closed, false);
    expect(Get.find<_Detail>(), same(created.last));
    expect(Get.find<_Player>(), same(created.last.player));
  });

  testWidgets('离开期间恢复失效时不推入新播放页', (tester) async {
    await mount(tester);
    final old = created.single;
    var current = true;
    final navigating = () async {
      final allowed = await PlaybackResumeNavigation.leaveCurrentPlayer(
        playerRoutes: const {'/player'},
        fallbackRoute: '/root',
        isCurrent: () => current,
      );
      if (allowed) unawaited(Get.toNamed<void>('/player'));
      return allowed;
    }();
    current = false;
    await tester.pumpAndSettle();
    expect(await navigating, false);
    expect(Get.currentRoute, '/root');
    expect(created, hasLength(1));
    expect(old.closed, true);
    expect(Get.isRegistered<_Detail>(), false);
    expect(Get.isRegistered<_Player>(), false);
  });

  testWidgets('播放页为首路由时先落到首页再创建有效新实例', (tester) async {
    await mount(tester, firstPlayer: true);
    final old = created.single;
    expect(Get.rawRoute!.isFirst, true);
    final navigating = () async {
      expectSync(
        await PlaybackResumeNavigation.leaveCurrentPlayer(
          playerRoutes: const {'/player'},
          fallbackRoute: '/root',
          isCurrent: () => true,
        ),
        true,
      );
      expectSync(Get.currentRoute, '/root');
      expectSync(old.closed, true);
      expectSync(Get.isRegistered<_Detail>(), false);
      unawaited(Get.toNamed<void>('/player'));
    }();
    await tester.pumpAndSettle();
    await navigating;
    await tester.pumpAndSettle();
    expect(created, hasLength(2));
    expect(created.last.closed, false);
    expect(created.last.player.closed, false);
    expect(Get.find<_Detail>(), same(created.last));
    Get.back<void>();
    await tester.pumpAndSettle();
    expect(Get.currentRoute, '/root');
  });

  testWidgets('已失效的请求不改变当前播放页', (tester) async {
    await mount(tester);
    expect(
      await PlaybackResumeNavigation.leaveCurrentPlayer(
        playerRoutes: const {'/player'},
        fallbackRoute: '/root',
        isCurrent: () => false,
      ),
      false,
    );
    expect(Get.currentRoute, '/player');
    expect(created.single.closed, false);
  });
}
