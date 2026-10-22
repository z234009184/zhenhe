import 'dart:async';

import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_validation_controller.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_validation_view.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('danbo/shortplay_native');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const available = {
    'platform': 'android',
    'abi': 'arm64-v8a',
    'pageSize': 4096,
    'cryptoAvailable': true,
    'reason': '',
  };
  void useAndroid() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
  }

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    Get.reset();
  });

  testWidgets('Android 新短剧提供可操作的原生库检查入口', (tester) async {
    useAndroid();
    Get.put(ShortplayValidationController());
    await tester.pumpWidget(
      const GetMaterialApp(home: ShortplayValidationView()),
    );
    expect(find.widgetWithText(FilledButton, '检查原生库'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('点击只做一次原生探针，显示能力但不展示签名', (tester) async {
    useAndroid();
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return call.method == 'probe' ? available : 'fixture-private-signature';
    });
    final controller = Get.put(ShortplayValidationController());
    await controller.enterTab();
    await tester.pumpWidget(
      const GetMaterialApp(home: ShortplayValidationView()),
    );
    expect(calls, isEmpty);
    await tester.tap(find.text('检查原生库'));
    await tester.pumpAndSettle();
    expect(calls, ['probe']);
    expect(find.text('解密库加载通过'), findsOneWidget);
    expect(find.textContaining('fixture-private-signature'), findsNothing);
    expect(find.textContaining('4096'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('iOS 自检展示 iOS 能力且不出现 16 KB 提示', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return call.method == 'probe'
          ? {...available, 'platform': 'ios', 'abi': 'arm64', 'pageSize': 16384}
          : 'fixture-private-signature';
    });
    final controller = Get.put(ShortplayValidationController());
    await controller.enterTab();
    await tester.pumpWidget(
      const GetMaterialApp(home: ShortplayValidationView()),
    );
    expect(calls, isEmpty);
    expect(find.text('iOS 原生库验证'), findsOneWidget);
    await tester.tap(find.text('检查原生库'));
    await tester.pumpAndSettle();
    expect(calls, ['probe']);
    expect(find.text('解密库加载通过'), findsOneWidget);
    expect(find.textContaining('16 KB 设备兼容'), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });

  test('不可见、桌面与销毁后均不加载库', () async {
    useAndroid();
    var calls = 0;
    messenger.setMockMethodCallHandler(channel, (_) async {
      calls++;
      return available;
    });
    final controller = ShortplayValidationController();
    await controller.checkNativeLibraries();
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await controller.enterTab();
    await controller.checkNativeLibraries();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await controller.close();
    await controller.checkNativeLibraries();
    expect(calls, 0);
  });

  test('自检中重复点击只调用一次，切走等待完成且迟到结果不回写', () async {
    useAndroid();
    final probe = Completer<Map<String, Object>>();
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return probe.future;
    });
    final controller = ShortplayValidationController();
    await controller.enterTab();
    final first = controller.checkNativeLibraries();
    final second = controller.checkNativeLibraries();
    var left = false;
    final leave = controller.prepareToLeaveTab().then((_) => left = true);
    await Future<void>.delayed(Duration.zero);
    expect(left, isFalse);
    probe.complete(available);
    await Future.wait([first, second, leave]);
    expect(calls, ['probe']);
    expect(controller.capabilities.value, isNull);
    expect(controller.nativeReady.value, isFalse);
    expect(controller.isChecking.value, isFalse);
    await controller.enterTab();
    expect(controller.checkMessage.value, isNot(contains('正在检查')));
  });

  test('缺解密库时不标记就绪，重新进入后可重试', () async {
    useAndroid();
    var probes = 0;
    messenger.setMockMethodCallHandler(channel, (_) async {
      probes++;
      return probes == 1
          ? {
              ...available,
              'cryptoAvailable': false,
              'reason': 'crypto_unavailable',
            }
          : available;
    });
    final controller = ShortplayValidationController();
    await controller.enterTab();
    await controller.checkNativeLibraries();
    expect(controller.nativeReady.value, isFalse);
    expect(controller.checkMessage.value, contains('解密库'));
    await controller.prepareToLeaveTab();
    await controller.enterTab();
    await controller.checkNativeLibraries();
    expect(controller.nativeReady.value, isTrue);
  });
}
