import 'dart:io';

import 'package:zhenhe/app/services/douban_content_cache.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late GetStorage storage;
  late DoubanContentCache cache;
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('douban_cache_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          return tempDir.path;
        });
    storage = GetStorage('douban_content_cache_test', tempDir.path);
    await storage.initStorage;
    cache = DoubanContentCache(storage: storage);
  });

  tearDown(() async {
    await storage.erase();
    // GetStorage 的备份写入是未等待的 Future，给它机会在移除
    // path_provider mock 前完成，避免用例结束后出现 MissingPluginException。
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });

  tearDownAll(() async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('读取新鲜缓存', () async {
    await cache.write('movie', {'title': '测试影片'});

    final hit = cache.read<Map<String, dynamic>>(
      key: 'movie',
      freshFor: const Duration(days: 7),
      staleFor: const Duration(days: 30),
      decode: (data) => Map<String, dynamic>.from(data as Map),
    );

    expect(hit, isNotNull);
    expect(hit!.data['title'], '测试影片');
    expect(hit.isStale, isFalse);
  });

  test('超过新鲜期但仍在回退期的缓存标记为 stale', () async {
    await storage.write('movie', {
      'timestamp': DateTime.now()
          .subtract(const Duration(days: 8))
          .millisecondsSinceEpoch,
      'data': {'title': '旧缓存'},
    });

    final hit = cache.read<Map<String, dynamic>>(
      key: 'movie',
      freshFor: const Duration(days: 7),
      staleFor: const Duration(days: 30),
      decode: (data) => Map<String, dynamic>.from(data as Map),
    );

    expect(hit, isNotNull);
    expect(hit!.isStale, isTrue);
  });

  test('超过回退期的缓存被忽略', () async {
    await storage.write('movie', {
      'timestamp': DateTime.now()
          .subtract(const Duration(days: 31))
          .millisecondsSinceEpoch,
      'data': {'title': '过期缓存'},
    });

    final hit = cache.read<Map<String, dynamic>>(
      key: 'movie',
      freshFor: const Duration(days: 7),
      staleFor: const Duration(days: 30),
      decode: (data) => Map<String, dynamic>.from(data as Map),
    );

    expect(hit, isNull);
  });
}
