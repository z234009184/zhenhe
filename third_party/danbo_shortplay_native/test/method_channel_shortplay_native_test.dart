import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('danbo/shortplay_native');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('缺失平台实现返回不可用，错误不泄露原生细节', () async {
    final result = await MethodChannelShortplayNative().probe();
    expect(result.isAvailable, isFalse);
    expect(result.reason, contains('未接入'));
  });
  test('probe 错误映射中文且丢弃原生敏感详情', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw PlatformException(
        code: 'load_failed',
        message: 'sensitive-native-detail',
      ),
    );
    final result = await MethodChannelShortplayNative().probe();
    expect(result.reason, contains('失败'));
    expect(result.reason, isNot(contains('sensitive-native-detail')));
  });
  test('iOS capability 保留 16 KB 页面大小且不套用 Android 门禁', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => {
        'platform': 'ios',
        'abi': 'arm64',
        'pageSize': 16384,
        'cryptoAvailable': true,
        'reason': '',
      },
    );
    final result = await MethodChannelShortplayNative().probe();
    expect(result.isAvailable, isTrue);
    expect(result.platform, 'ios');
    expect(result.pageSize, 16384);
  });
  test('解密库缺失时不可用并给出中文原因', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => {
        'platform': 'android',
        'abi': 'arm64-v8a',
        'pageSize': 4096,
        'cryptoAvailable': false,
        'reason': 'crypto_unavailable',
      },
    );
    final result = await MethodChannelShortplayNative().probe();
    expect(result.isAvailable, isFalse);
    expect(result.reason, contains('解密库'));
  });
}
