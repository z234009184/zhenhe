import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:zhenhe/app/modules/local_player/controllers/local_player_home_controller.dart';
import 'package:zhenhe/app/modules/local_player/models/local_play_item.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory storageDirectory;

  setUpAll(() async {
    storageDirectory = await Directory.systemTemp.createTemp('local_player_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          return storageDirectory.path;
        });
    await GetStorage.init();
  });

  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    await storageDirectory.delete(recursive: true);
  });

  setUp(() {
    Get.testMode = true;
    GetStorage().erase();
  });

  tearDown(Get.reset);

  group('链接校验', () {
    test('接受 http 与 https', () {
      expect(
        LocalPlayerHomeController.validateHttpUrl(
          ' https://example.com/a.m3u8 ',
        ),
        isNull,
      );
      expect(
        LocalPlayerHomeController.validateHttpUrl('http://example.com/a.mp4'),
        isNull,
      );
    });

    test('拒绝空值、非 http 协议与缺失主机', () {
      expect(LocalPlayerHomeController.validateHttpUrl('  '), isNotNull);
      expect(
        LocalPlayerHomeController.validateHttpUrl('ftp://example.com/a.mp4'),
        isNotNull,
      );
      expect(
        LocalPlayerHomeController.validateHttpUrl('file:///tmp/a.mp4'),
        isNotNull,
      );
      expect(
        LocalPlayerHomeController.validateHttpUrl('example.com'),
        isNotNull,
      );
      expect(LocalPlayerHomeController.validateHttpUrl('https://'), isNotNull);
    });
  });

  group('最近播放', () {
    test('写入、去重与上限', () {
      final controller = LocalPlayerHomeController(storage: GetStorage());
      addTearDown(controller.onClose);

      for (var index = 0; index < 35; index++) {
        controller.rememberPlayback(
          LocalPlayRequest(
            isFile: false,
            target: 'https://example.com/$index.m3u8',
            title: '视频$index',
          ),
          const Duration(seconds: 10),
        );
      }

      expect(
        controller.recent.length,
        LocalPlayerHomeController.maxRecentItems,
      );
      expect(controller.recent.first.title, '视频34');

      controller.rememberPlayback(
        const LocalPlayRequest(
          isFile: false,
          target: 'https://example.com/34.m3u8',
          title: '视频34-更新',
        ),
        const Duration(seconds: 30),
      );

      expect(
        controller.recent.length,
        LocalPlayerHomeController.maxRecentItems,
      );
      expect(controller.recent.first.title, '视频34-更新');
      expect(controller.recent.first.positionMs, 30000);
    });

    test('按条目删除与清空', () {
      final controller = LocalPlayerHomeController(storage: GetStorage());
      addTearDown(controller.onClose);

      controller.rememberPlayback(
        const LocalPlayRequest(
          isFile: true,
          target: '/tmp/a.mp4',
          title: 'a.mp4',
        ),
        const Duration(seconds: 5),
      );
      controller.rememberPlayback(
        const LocalPlayRequest(
          isFile: false,
          target: 'https://example.com/b.m3u8',
          title: 'b',
        ),
        const Duration(seconds: 5),
      );

      expect(controller.recent.length, 2);
      controller.removeItem(controller.recent.first);
      expect(controller.recent.length, 1);
      expect(controller.recent.first.title, 'a.mp4');

      controller.clearRecent();
      expect(controller.recent, isEmpty);
    });
  });

  group('模型解析', () {
    test('非法条目被丢弃', () {
      expect(LocalPlayItem.fromJson(null), isNull);
      expect(LocalPlayItem.fromJson({'title': 'x'}), isNull);
      expect(
        LocalPlayItem.fromJson({'target': '/tmp/a.mp4', 'title': 'a'}),
        isNotNull,
      );
    });

    test('请求可从条目构造', () {
      final request = LocalPlayRequest.fromArguments(
        const LocalPlayItem(
          isFile: true,
          target: '/tmp/a.mp4',
          title: 'a',
          positionMs: 1200,
        ),
      );
      expect(request?.isFile, isTrue);
      expect(request?.positionMs, 1200);
      expect(LocalPlayRequest.fromArguments('bad'), isNull);
    });
  });
}
