import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:zhenhe/app/modules/local_player/controllers/local_player_home_controller.dart';
import 'package:zhenhe/app/modules/local_player/models/local_play_item.dart';
import 'package:zhenhe/app/modules/local_player/views/local_player_home_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory directory;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp(
      'local_player_home_view_',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => directory.path);
    await GetStorage.init('local_player_home_view_test');
  });

  setUp(() async {
    Get.testMode = true;
    await GetStorage('local_player_home_view_test').erase();
  });

  tearDown(Get.reset);
  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await directory.delete(recursive: true);
  });

  for (final brightness in Brightness.values) {
    testWidgets('${brightness.name} 窄屏大字体可打开链接输入且无布局溢出', (tester) async {
      final controller = Get.put<LocalPlayerHomeController>(
        LocalPlayerHomeController(
          storage: GetStorage('local_player_home_view_test'),
        ),
      );
      await _pumpHome(tester, brightness: brightness);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('粘贴播放链接'));
      await tester.tap(find.text('粘贴播放链接'));
      await tester.pumpAndSettle();
      expect(find.text('播放网络链接'), findsOneWidget);
      expect(controller.recent, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
    });
  }

  testWidgets('最近播放保持真实文件与链接条目并传递断点', (tester) async {
    final storage = GetStorage('local_player_home_view_test');
    await storage.write(LocalPlayerHomeController.storageKey, [
      const LocalPlayItem(
        isFile: true,
        target: '/tmp/my_video.mp4',
        title: '我的本机视频',
        positionMs: 123000,
      ).toJson(),
      const LocalPlayItem(
        isFile: false,
        target: 'https://example.com/movie.m3u8',
        title: '网络视频',
        positionMs: 456000,
      ).toJson(),
    ]);
    final controller = _RecordingPlayerHome(storage: storage);
    Get.put<LocalPlayerHomeController>(controller);
    await _pumpHome(tester, brightness: Brightness.light);
    await tester.ensureVisible(find.text('我的本机视频'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('我的本机视频'));
    expect(controller.opened?.target, '/tmp/my_video.mp4');
    expect(controller.opened?.positionMs, 123000);
    expect(controller.opened?.isFile, isTrue);
    await tester.ensureVisible(find.text('网络视频'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('网络视频'));
    expect(controller.opened?.target, 'https://example.com/movie.m3u8');
    expect(controller.opened?.positionMs, 456000);
    expect(controller.opened?.isFile, isFalse);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpHome(
  WidgetTester tester, {
  required Brightness brightness,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 900);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    GetMaterialApp(
      theme: ThemeData(brightness: brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: const TextScaler.linear(2)),
        child: child!,
      ),
      home: const LocalPlayerHomeView(),
    ),
  );
  await tester.pumpAndSettle();
}

// 只替换原生播放导航边界，文件/链接分类与断点构造使用真实控制器。
class _RecordingPlayerHome extends LocalPlayerHomeController {
  _RecordingPlayerHome({required super.storage});
  LocalPlayRequest? opened;

  @override
  void openPlayback(LocalPlayRequest request) => opened = request;
}
