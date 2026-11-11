import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:zhenhe/app/services/capability/app_capability.dart';
import 'package:zhenhe/app/services/capability/capability_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory storageDirectory;

  setUpAll(() async {
    storageDirectory = await Directory.systemTemp.createTemp('capability_');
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

  CapabilityService buildService({
    required Future<Map<String, dynamic>> Function() loader,
    Duration firstLaunchTimeout = const Duration(milliseconds: 50),
  }) => CapabilityService(
    loader: loader,
    firstLaunchTimeout: firstLaunchTimeout,
    queryTimeout: const Duration(milliseconds: 200),
    storage: GetStorage(),
  );

  test('读取审核面预设后隐藏内容能力', () async {
    final service = buildService(
      loader: () async => {'capability_preset': 'review'},
    );
    addTearDown(service.onClose);

    await service.refresh();

    expect(service.isReviewSurface, isTrue);
    expect(service.allows(AppCapability.localPlayer), isTrue);
    expect(service.allows(AppCapability.live), isFalse);
    expect(service.allows(AppCapability.moviesHome), isFalse);
  });

  test('读取完整面预设后恢复内容能力', () async {
    final service = buildService(
      loader: () async => {'capability_preset': 'full'},
    );
    addTearDown(service.onClose);

    await service.refresh();

    expect(service.isReviewSurface, isFalse);
    expect(service.allows(AppCapability.live), isTrue);
  });

  test('读取失败时保留上一次结果', () async {
    var shouldFail = false;
    final service = buildService(
      loader: () async {
        if (shouldFail) throw StateError('boom');
        return {'capability_preset': 'full'};
      },
    );
    addTearDown(service.onClose);

    await service.refresh();
    expect(service.isReviewSurface, isFalse);

    shouldFail = true;
    await service.refresh();
    expect(service.isReviewSurface, isFalse);
    expect(service.allows(AppCapability.live), isTrue);
  });

  test('超时保留当前结果且不阻塞启动', () async {
    final service = buildService(
      loader: () => Completer<Map<String, dynamic>>().future,
    );
    addTearDown(service.onClose);

    await service.refresh(timeout: const Duration(milliseconds: 30));

    expect(service.isReviewSurface, isTrue);
    expect(service.allows(AppCapability.localPlayer), isTrue);
  });

  test('只有最后一次发起的刷新结果生效', () async {
    final first = Completer<Map<String, dynamic>>();
    final second = Completer<Map<String, dynamic>>();
    var calls = 0;
    final service = buildService(
      loader: () {
        calls++;
        return calls == 1 ? first.future : second.future;
      },
    );
    addTearDown(service.onClose);

    final firstRun = service.refresh(timeout: const Duration(seconds: 1));
    final secondRun = service.refresh(timeout: const Duration(seconds: 1));

    second.complete({'capability_preset': 'full'});
    await secondRun;
    first.complete({'capability_preset': 'review'});
    await firstRun;

    expect(service.isReviewSurface, isFalse);
    expect(service.allows(AppCapability.live), isTrue);
  });

  test('覆盖项在预设之上生效', () async {
    final service = buildService(
      loader: () async => {
        'capability_preset': 'review',
        'capability_overrides': {'movies_home': true},
      },
    );
    addTearDown(service.onClose);

    await service.refresh();

    expect(service.allows(AppCapability.moviesHome), isTrue);
    expect(service.allows(AppCapability.live), isFalse);
  });

  test('未确认配置时按审核面兜底', () {
    final service = buildService(
      loader: () async => {'capability_preset': 'review'},
    );
    addTearDown(service.onClose);

    expect(service.isReviewSurface, isTrue);
    expect(service.allows(AppCapability.localPlayer), isTrue);
  });

  test('生命周期间隔可停止与恢复刷新', () async {
    final service = buildService(
      loader: () async => {'capability_preset': 'full'},
      firstLaunchTimeout: const Duration(milliseconds: 1),
    );
    addTearDown(service.onClose);

    service.setForegroundActive(false);
    expect(service.hasActiveRefreshTimer, isFalse);

    service.setForegroundActive(true);
    expect(service.hasActiveRefreshTimer, isTrue);
  });
}
