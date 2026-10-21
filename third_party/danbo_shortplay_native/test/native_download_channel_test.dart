import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('danbo/shortplay_download');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));
  test('磁盘空间保留真实零值，无效结果不伪造可用容量', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'availableBytes');
      return 0;
    });
    expect(await MethodChannelShortplayDownloadReader().availableBytes(), 0);
    messenger.setMockMethodCallHandler(channel, (call) async => -1);
    await expectLater(
      MethodChannelShortplayDownloadReader().availableBytes(),
      throwsA(isA<ShortplayNativeException>()),
    );
  });
  test('空间查询错误不暴露原生详情或路径', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => throw PlatformException(
        code: 'capacity',
        details: 'private-path-secret',
      ),
    );
    try {
      await MethodChannelShortplayDownloadReader().availableBytes();
      fail('应失败');
    } catch (e) {
      expect('$e', isNot(contains('private-path-secret')));
    }
  });
}
