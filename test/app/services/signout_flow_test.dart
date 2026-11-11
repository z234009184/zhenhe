import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:zhenhe/app/modules/profile/controllers/profile_controller.dart';
import 'package:zhenhe/app/routes/app_pages.dart';
import 'package:zhenhe/app/services/capability/capability_service.dart';
import 'package:zhenhe/app_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory storageDirectory;

  setUpAll(() async {
    storageDirectory = await Directory.systemTemp.createTemp('signout_flow_');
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
    app = AppSession();
    Get.testMode = true;
    GetStorage().erase();
  });

  tearDown(Get.reset);

  test('审核面登出后回到根页（游客可用）', () async {
    final capability = Get.put(
      CapabilityService(
        loader: () async => {'capability_preset': 'review'},
        storage: GetStorage(),
      ),
    );
    addTearDown(capability.onClose);
    await capability.refresh();

    expect(app.signOutLandingRoute, Routes.ROOT);
  });

  test('完整面登出后回到登录页', () async {
    final capability = Get.put(
      CapabilityService(
        loader: () async => {'capability_preset': 'full'},
        storage: GetStorage(),
      ),
    );
    addTearDown(capability.onClose);
    await capability.refresh();

    expect(app.signOutLandingRoute, Routes.LOGIN);
  });

  test('未注册能力服务时按完整面处理', () {
    expect(app.signOutLandingRoute, Routes.LOGIN);
  });

  test('登出后清空账号展示，不残留上一个账号', () async {
    app.isVipUser.value = true;
    final controller = ProfileController()
      ..userId = 'user-1'
      ..userName = '旧账号'
      ..avatar = 'https://example.com/a.png'
      ..desc = '旧签名'
      ..authEmail = 'old@example.com'
      ..favoriteCount = 9
      ..unfinishedHistoryCount = 3;

    controller.resetSignedOutState();

    expect(controller.userId, '0');
    expect(controller.userName, isNot('旧账号'));
    expect(controller.authEmail, isEmpty);
    expect(controller.favoriteCount, 0);
    expect(controller.unfinishedHistoryCount, 0);
    expect(controller.isLoading, isFalse);
    expect(controller.isSummaryLoading, isFalse);
  });
}
