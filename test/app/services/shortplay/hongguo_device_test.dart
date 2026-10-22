import 'dart:io';
import 'dart:math';

import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_device.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late Directory dir;
  late GetStorage box;

  setUpAll(() async {
    root = await Directory.systemTemp.createTemp('hongguo_device_tests_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => root.path,
        );
  });
  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
    await root.delete(recursive: true);
  });
  setUp(() async {
    dir = await Directory(
      '${root.path}/case_${DateTime.now().microsecondsSinceEpoch}',
    ).create(recursive: true);
    box = GetStorage('device_${dir.path.split('/').last}', dir.path);
    await box.initStorage;
  });
  tearDown(() async {
    await box.erase();
    await box.queue.add(() async {});
  });

  test('首次生成 19 位设备标识并持久化', () async {
    final device = HongguoDevice(storage: box, random: Random(3));
    final identity = await device.resolve();
    expect(identity.deviceId, matches(r'^[1-9][0-9]{18}$'));
    expect(identity.installId, matches(r'^[1-9][0-9]{18}$'));
    expect(identity.deviceId, isNot(identity.installId));
    final stored = box.read(HongguoDevice.storageKey) as Map;
    expect(stored['deviceId'], identity.deviceId);
    expect(stored['installId'], identity.installId);
  });

  test('重启后复用同一标识', () async {
    final first = await HongguoDevice(
      storage: box,
      random: Random(1),
    ).resolve();
    final second = await HongguoDevice(
      storage: box,
      random: Random(9),
    ).resolve();
    expect(second.deviceId, first.deviceId);
    expect(second.installId, first.installId);
  });

  test('非法存储值会被重建，不阻塞请求', () async {
    box.write(HongguoDevice.storageKey, {
      'deviceId': 'abc',
      'installId': '123',
    });
    final identity = await HongguoDevice(
      storage: box,
      random: Random(5),
    ).resolve();
    expect(identity.deviceId, matches(r'^[1-9][0-9]{18}$'));
    expect(identity.installId, matches(r'^[1-9][0-9]{18}$'));
  });

  test('并发解析只生成一次', () async {
    final device = HongguoDevice(storage: box, random: Random(2));
    final values = await Future.wait([
      device.resolve(),
      device.resolve(),
      device.resolve(),
    ]);
    expect(values.map((value) => value.deviceId).toSet(), hasLength(1));
  });
}
