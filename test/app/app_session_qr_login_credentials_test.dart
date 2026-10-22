import 'dart:io';

import 'package:zhenhe/app_session.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late GetStorage storage;
  late AppSession session;
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp(
      'qr_login_credentials_test_',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          return tempDir.path;
        });
    storage = GetStorage('qr_login_credentials_test', tempDir.path);
    await storage.initStorage;
  });

  setUp(() async {
    await storage.erase();
    session = AppSession()..storage = storage;
  });

  tearDownAll(() async {
    await storage.erase();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('保存后仅允许当前用户读取扫码登录凭据', () async {
    await session.saveQrLoginCredentials(
      userId: 'user-a',
      email: 'user@example.com',
      password: 'password-123',
    );

    expect(session.readQrLoginCredentials(userId: 'user-a'), (
      email: 'user@example.com',
      password: 'password-123',
    ));
    expect(session.readQrLoginCredentials(userId: 'user-b'), isNull);
  });

  test('空字段不会覆盖已有扫码登录凭据', () async {
    await session.saveQrLoginCredentials(
      userId: 'user-a',
      email: 'user@example.com',
      password: 'password-123',
    );
    await session.saveQrLoginCredentials(
      userId: 'user-a',
      email: 'user@example.com',
      password: '',
    );

    expect(session.readQrLoginCredentials(userId: 'user-a'), (
      email: 'user@example.com',
      password: 'password-123',
    ));
  });

  test('退出登录时清除扫码登录凭据', () async {
    await session.saveQrLoginCredentials(
      userId: 'user-a',
      email: 'user@example.com',
      password: 'password-123',
    );

    await session.clearQrLoginCredentials();

    expect(session.readQrLoginCredentials(userId: 'user-a'), isNull);
  });
}
