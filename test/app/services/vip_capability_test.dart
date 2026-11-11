import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:zhenhe/app/services/capability/capability_service.dart';
import 'package:zhenhe/app/services/vip_service.dart';
import 'package:zhenhe/app_session.dart';

/// 会员与充值属于可关闭业务面：审核面下入口、状态与引导都必须消失。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory storageDirectory;

  setUpAll(() async {
    storageDirectory = await Directory.systemTemp.createTemp('vip_capability_');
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

  VipService buildService() => VipService(
    publicAccessLoader: () async => <String, dynamic>{
      'vip_public_enabled': true,
    },
  );

  Future<CapabilityService> usePreset(String preset) async {
    final capability = Get.put(
      CapabilityService(
        loader: () async => {'capability_preset': preset},
        storage: GetStorage(),
      ),
    );
    addTearDown(capability.onClose);
    await capability.refresh();
    return capability;
  }

  test('完整面下按后台开关展示会员入口', () async {
    await usePreset('full');
    final service = buildService();
    addTearDown(service.onClose);

    await service.refreshVipPublicAccess(force: true);

    expect(service.capabilityAllowsVip, isTrue);
    expect(service.showVipCenterEntry, isTrue);
    expect(service.showVipPromotion, isTrue);
    expect(service.shouldPromptForVip, isTrue);
  });

  test('审核面下即使后台开关打开也不展示会员入口', () async {
    await usePreset('review');
    final service = buildService();
    addTearDown(service.onClose);

    await service.refreshVipPublicAccess(force: true);

    expect(service.capabilityAllowsVip, isFalse);
    expect(service.showVipCenterEntry, isFalse);
    expect(service.showVipPromotion, isFalse);
    expect(service.shouldPromptForVip, isFalse);
    expect(service.showVipProtectedFeatureEntry, isFalse);
  });

  test('审核面下会员功能引导不弹会员页', () async {
    await usePreset('review');
    final service = buildService();
    addTearDown(service.onClose);

    final granted = await service.requireVip(feature: '音乐');

    expect(granted, isFalse);
    expect(Get.currentRoute, isNot('/vip'));
  });

  test('未注册能力服务时保持原有会员行为', () async {
    final service = buildService();
    addTearDown(service.onClose);

    await service.refreshVipPublicAccess(force: true);

    expect(service.capabilityAllowsVip, isTrue);
    expect(service.showVipCenterEntry, isTrue);
  });
}
