import 'package:adaptive_platform_ui/src/toolbar/toolbar_chrome_scope.dart';
import 'package:adaptive_platform_ui/src/widgets/ios26/ios26_scaffold.dart';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/design/glass/app_glass_navigation_scaffold.dart';
import 'package:zhenhe/app/data/shortplay/shortplay_playback_record.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_share_controller.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_share_view.dart';
import 'package:zhenhe/app/routes/app_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'controllers/shortplay_share_controller_test.dart' show ShareApi;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ShareApi api;
  String? clipboard;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUp(() {
    api = ShareApi();
    clipboard = '《剪贴板短剧》https://example.invalid/share';
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') {
        return clipboard == null ? null : {'text': clipboard};
      }
      return null;
    });
  });
  tearDown(() {
    Get.reset();
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });
  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      GetMaterialApp(
        home: Scaffold(
          body: TextButton(
            onPressed: () => Get.toNamed(Routes.SHORTPLAY_SHARE),
            child: const Text('打开识别'),
          ),
        ),
        getPages: [
          GetPage(
            name: Routes.SHORTPLAY_SHARE,
            page: () => const ShortplayShareView(),
            binding: BindingsBuilder(
              () => Get.lazyPut(() => ShortplayShareController(api: api)),
            ),
          ),
          GetPage(
            name: Routes.SHORTPLAY_PLAYER,
            page: () {
              final request = Get.arguments as ShortplayPlayerRequest;
              return Scaffold(
                body: Column(
                  children: [
                    Text(
                      '播放：${request.series.title} ${request.episodeIndex}:${request.initialPositionMs}',
                    ),
                    TextButton(
                      onPressed: () => Get.back<void>(),
                      child: const Text('返回识别'),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
    await tester.tap(find.text('打开识别'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('进入自动读剪贴板，成功直接首集播放，返回不再识别', (tester) async {
    await open(tester);
    expect(api.requests.single.text, clipboard);
    expect(tester.widget<TextField>(find.byType(TextField)).readOnly, isTrue);
    api.requests.single.result.complete(
      const ShortplayShareInfo(videoId: '123'),
    );
    await tester.pumpAndSettle();
    expect(find.text('播放：剪贴板短剧 0:0'), findsOneWidget);
    await tester.tap(find.text('返回识别'));
    await tester.pumpAndSettle();
    expect(find.byType(ShortplayShareView), findsOneWidget);
    expect(api.requests.length, 1);
    expect(tester.widget<TextField>(find.byType(TextField)).readOnly, isFalse);
  });

  testWidgets('空剪贴板可手输、重试、清空和重新粘贴', (tester) async {
    clipboard = null;
    await open(tester);
    await tester.pumpAndSettle();
    expect(find.textContaining('剪贴板暂无文字'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '手动口令');
    await tester.tap(find.text('开始识别'));
    await tester.pump();
    api.requests.single.result.completeError(StateError('网络失败'));
    await tester.pumpAndSettle();
    expect(find.text('识别失败，请检查网络后重试'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '手动口令',
    );
    await tester.tap(find.text('清空'));
    await tester.pump();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    clipboard = '《新短剧》分享内容';
    await tester.tap(find.text('粘贴并识别'));
    await tester.pump();
    expect(api.requests.last.text, clipboard);
    api.requests.last.result.complete(const ShortplayShareInfo(videoId: '456'));
    await tester.pumpAndSettle();
    expect(find.text('播放：新短剧 0:0'), findsOneWidget);
  });

  testWidgets('返回动画尚未结束的识别结果不能重新打开页面', (tester) async {
    await open(tester);
    Get.back<void>();
    api.requests.single.result.complete(
      const ShortplayShareInfo(videoId: '123'),
    );
    await tester.pumpAndSettle();
    expect(find.text('打开识别'), findsOneWidget);
    expect(find.textContaining('播放：'), findsNothing);
    expect(api.requests.single.cancel.isCancelled, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('返回手势尚未提交时取消识别，取消手势后可主动重试', (tester) async {
    await open(tester);
    final navigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );
    navigator.didStartUserGesture();
    expect(
      ModalRoute.of(tester.element(find.byType(ShortplayShareView)))!.isCurrent,
      isTrue,
    );
    api.requests.single.result.complete(
      const ShortplayShareInfo(videoId: '123'),
    );
    await tester.pump();
    if (navigator.userGestureInProgress) navigator.didStopUserGesture();
    await tester.pumpAndSettle();
    expect(api.requests.single.cancel.isCancelled, isTrue);
    expect(find.byType(ShortplayShareView), findsOneWidget);
    expect(find.textContaining('播放：'), findsNothing);
    await tester.tap(find.text('开始识别'));
    await tester.pump();
    api.requests.last.result.complete(const ShortplayShareInfo(videoId: '456'));
    await tester.pumpAndSettle();
    expect(find.text('播放：剪贴板短剧 0:0'), findsOneWidget);
  });

  for (final native in [false, true]) {
    testWidgets('${native ? '原生' : 'Flutter'}导航下正文仅避让一次顶部安全区', (tester) async {
      clipboard = null;
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const media = MediaQueryData(
        size: Size(393, 852),
        padding: EdgeInsets.only(top: 62, bottom: 34),
        viewPadding: EdgeInsets.only(top: 62, bottom: 34),
      );
      Get.put(ShortplayShareController(api: api));
      await tester.pumpWidget(
        GetMaterialApp(
          builder: (_, child) => MediaQuery(data: media, child: child!),
          home: const ShortplayShareView(),
        ),
      );
      await tester.pumpAndSettle();
      if (native) {
        // 此用例只测正文几何；清除自动读取空剪贴板产生的错误状态。
        Get.find<ShortplayShareController>().clear();
        await tester.pump();
        final page = tester.widget<AppGlassNavigationScaffold>(
          find.byType(AppGlassNavigationScaffold),
        );
        // 使用依赖的真实原生导航布局，不在桌面宿主创建平台工具栏。
        await tester.pumpWidget(
          GetMaterialApp(
            home: MediaQuery(
              data: media,
              child: ToolbarChromeScope(
                hostsToolbar: true,
                hostsDuoControls: false,
                child: Material(
                  child: IOS26Scaffold(
                    title: page.title,
                    children: [page.body],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }
      // 状态栏 62 + 原生导航 44 / Flutter 导航 72 + 正文内边距 20。
      expect(
        tester.getTopLeft(find.text('粘贴分享内容')).dy,
        closeTo(native ? 126 : 154, 0.01),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('窄屏大字体识别页可滚动且不溢出', (tester) async {
    clipboard = null;
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Get.put(ShortplayShareController(api: api));
    await tester.pumpWidget(
      GetMaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: const ShortplayShareView(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('开始识别'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('开始识别').hitTestable(), findsOneWidget);
  });
}
