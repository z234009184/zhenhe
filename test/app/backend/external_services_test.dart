import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zhenhe/app/data/app_config_entity.dart';
import 'package:zhenhe/app/modules/live/controllers/live_controller.dart';
import 'package:zhenhe/app/modules/profile/controllers/profile_controller.dart';
import 'package:zhenhe/app/modules/root/controllers/root_controller.dart';
import 'package:zhenhe/app/routes/app_pages.dart';
import 'package:zhenhe/app/services/capability/capability_service.dart';
import 'package:zhenhe/app_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  var config = <String, dynamic>{};
  var status = 200;
  final requests = <String>[];

  setUpAll(() async {
    const channel = MethodChannel('plugins.flutter.io/shared_preferences');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method.startsWith('getAll')) return <String, Object>{};
          return true;
        });
    await Supabase.initialize(
      url: 'https://backend-fixture.invalid',
      publishableKey: 'fixture-public-key',
      debug: false,
      authOptions: const FlutterAuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        requests.add(request.url.path);
        return http.Response(
          jsonEncode(config),
          status,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
  });
  tearDownAll(() async {
    await Supabase.instance.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/shared_preferences'),
          null,
        );
  });
  setUp(() {
    Get.testMode = true;
    config = {};
    status = 200;
    requests.clear();
    app = AppSession()..supabase = Supabase.instance;
  });
  tearDown(() async => Get.reset());

  for (final entry in ['官网', '赞助', '分享']) {
    testWidgets('$entry 空地址提示暂未开放且不跳转', (tester) async {
      // 邀请功能关闭时仍保留普通官网分享的空地址提示。
      Get.put(CapabilityService());
      final controller = ProfileController();
      await tester.pumpWidget(
        GetMaterialApp(
          navigatorObservers: [FlutterSmartDialog.observer],
          builder: FlutterSmartDialog.init(),
          getPages: [
            GetPage(
              name: Routes.SUPER_WEBVIEW,
              page: () => const Scaffold(body: Text('外链页面')),
            ),
          ],
          home: Scaffold(
            body: TextButton(
              onPressed: () {
                switch (entry) {
                  case '官网':
                    controller.onTapOfficialWeb();
                  case '赞助':
                    controller.onAifadian();
                  case '分享':
                    controller.onTapShare();
                }
              },
              child: const Text('入口'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('入口'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('暂未开放'), findsOneWidget);
      expect(find.text('外链页面'), findsNothing);
      expect(Get.isBottomSheetOpen, isNot(true));
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      controller.onClose();
    });
  }

  testWidgets('配置了官网时保留外链跳转', (tester) async {
    app.config = AppConfigEntity()..webside = 'https://example.com';
    final controller = ProfileController();
    await tester.pumpWidget(
      GetMaterialApp(
        getPages: [
          GetPage(
            name: Routes.SUPER_WEBVIEW,
            page: () => Scaffold(body: Text(Get.arguments as String)),
          ),
        ],
        home: Scaffold(
          body: TextButton(
            onPressed: controller.onTapOfficialWeb,
            child: const Text('入口'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('入口'));
    await tester.pumpAndSettle();
    expect(find.text('https://example.com'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.onClose();
  });

  test('config2 无直播地址时返回空串，加载进入无直播源状态', () async {
    expect(await app.getLiveM3uUrl(), '');
    Get.put<RootController>(_RootController());
    final controller = LiveController();
    await controller.loadData();
    expect(controller.errorMessage.value, '暂无直播源');
    expect(controller.isLoading.value, isFalse);
    expect(controller.liveMapList, isEmpty);
    expect(controller.videoController, isNull);
    expect(requests, everyElement('/rest/v1/config2'));
    controller.m3uController.dispose();
  });

  test('config2 失败时默认直播地址仍为空', () async {
    status = 400;
    config = {'message': 'fixture error', 'code': 'fixture'};
    expect(await app.getLiveM3uUrl(), '');
  });

  test('保留 config2 普通与会员直播源选择', () async {
    config = {
      'live_m3u': 'https://example.com/vip.m3u',
      'live_m3u_little': 'https://example.com/free.m3u',
    };
    expect(await app.getLiveM3uUrl(), 'https://example.com/free.m3u');
    app.isVipUser.value = true;
    expect(await app.getLiveM3uUrl(), 'https://example.com/vip.m3u');
  });

  test('空白直播地址不进入 HTTP 请求', () async {
    // 未初始化 Http.dio；若进入请求路径，该测试会失败。
    expect(await app.fetchLiveDetail(m3uUrl: '  '), isEmpty);
    expect(requests, isEmpty);
  });
}

class _RootController extends RootController {
  // 隔离根页面初始化，避免注册与本用例无关的平台服务。
  @override
  // ignore: must_call_super
  void onInit() {}
}
