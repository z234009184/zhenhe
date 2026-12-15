// 短剧取址服务配置、缓存持久化、Supabase config 接线与工厂对象图测试。

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_shortplay_api.dart';
import 'package:zhenhe/app/services/shortplay/resolver/shortplay_resolver_api.dart';
import 'package:zhenhe/app/services/shortplay/resolver/shortplay_resolver_config.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api_factory.dart';
import 'package:zhenhe/app_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late GetStorage storage;

  setUp(() async {
    ShortplayResolverConfig.shared.clearRemote();
    tempDir = await Directory.systemTemp.createTemp(
      'shortplay_resolver_config_test_',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => tempDir.path,
        );
    storage = GetStorage(tempDir.path.split('/').last, tempDir.path);
    await storage.initStorage;
  });

  tearDown(() async {
    ShortplayResolverConfig.shared.clearRemote();
    await storage.queue.add(() async {});
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
  });

  group('ShortplayResolverConfig 字段与默认值', () {
    test('精确列名与默认值对齐服务端裁剪子集', () {
      expect(ShortplayResolverConfig.allFields, const <String>[
        'shortplay_resolver_enabled',
        'shortplay_resolver_primary',
        'shortplay_resolver_fallback_enabled',
        'shortplay_resolver_base_url',
        'shortplay_resolver_timeout_ms',
        'shortplay_resolver_ttl_sec',
        'shortplay_resolver_codecs',
        'shortplay_resolver_episodes_enabled',
        'shortplay_resolver_prefer',
      ]);

      final config = ShortplayResolverConfig();
      expect(config.enabled, isFalse);
      expect(config.primary, '');
      expect(config.fallbackEnabled, isFalse);
      expect(config.baseUrl, isNull);
      expect(config.timeoutMs, 15000);
      expect(config.ttlSec, 300);
      expect(config.codecs, const <String>['h264', 'h265']);
      expect(config.episodesEnabled, isFalse);
      expect(config.prefer, ShortplayResolverPrefer.quality);
    });

    test('base_url 仅接受 https 与回环 http 并裁剪末尾斜杠', () {
      expect(
        ShortplayResolverConfig.validBaseUrl(
          'https://sp-resolver.zhenhewenyin.top/',
        ),
        'https://sp-resolver.zhenhewenyin.top',
      );
      expect(
        ShortplayResolverConfig.validBaseUrl('http://127.0.0.1:18081/'),
        'http://127.0.0.1:18081',
      );
      expect(
        ShortplayResolverConfig.validBaseUrl('http://localhost:18081'),
        'http://localhost:18081',
      );
      expect(
        ShortplayResolverConfig.validBaseUrl('http://[::1]:18081'),
        'http://[::1]:18081',
      );
      expect(
        ShortplayResolverConfig.validBaseUrl(
          'http://sp-resolver.zhenhewenyin.top',
        ),
        isNull,
      );
      expect(ShortplayResolverConfig.validBaseUrl('ftp://127.0.0.1'), isNull);
      expect(
        ShortplayResolverConfig.validBaseUrl('https://user:pass@host'),
        isNull,
      );
      expect(ShortplayResolverConfig.validBaseUrl('  '), isNull);
      expect(ShortplayResolverConfig.validBaseUrl(123), isNull);
    });

    test('codecs 白名单别名归一、非法回落默认', () {
      final alias = ShortplayResolverConfig()
        ..applyRemoteConfig(<String, dynamic>{
          ShortplayResolverConfig.codecsField: 'HEVC, avc, h265',
        });
      expect(alias.codecs, const <String>['h265', 'h264']);

      for (final invalid in <Object?>[
        '',
        '  ',
        ',,',
        'h264;h265',
        'bad codec',
        123,
      ]) {
        final cfg = ShortplayResolverConfig()
          ..applyRemoteConfig(<String, dynamic>{
            ShortplayResolverConfig.codecsField: invalid,
          });
        expect(cfg.codecs, const <String>['h264', 'h265'], reason: '$invalid');
      }
    });

    test('prefer 解析与非法值仅记一次脱敏 warn', () {
      final logs = <String>[];
      final cfg = ShortplayResolverConfig(log: logs.add)
        ..applyRemoteConfig(<String, dynamic>{
          ShortplayResolverConfig.baseUrlField:
              'https://sp-resolver.zhenhewenyin.top',
          ShortplayResolverConfig.preferField: ' COMPAT ',
        });
      expect(cfg.prefer, ShortplayResolverPrefer.compat);
      expect(logs, isEmpty);

      cfg.applyRemoteConfig(<String, dynamic>{
        ShortplayResolverConfig.baseUrlField:
            'https://sp-resolver.zhenhewenyin.top',
        ShortplayResolverConfig.preferField: 'invalid_mode',
      });
      expect(cfg.prefer, ShortplayResolverPrefer.quality);
      expect(logs, hasLength(1));
      expect(logs.single, contains('prefer'));
      expect(logs.single, isNot(contains('zhenhewenyin.top')));
    });

    test('timeout_ms / ttl_sec 越界 clamp、非法类型回落默认', () {
      final cfg = ShortplayResolverConfig()
        ..applyRemoteConfig(<String, dynamic>{
          ShortplayResolverConfig.timeoutMsField: 50,
          ShortplayResolverConfig.ttlSecField: 999999,
          ShortplayResolverConfig.primaryField: 123,
          ShortplayResolverConfig.fallbackEnabledField: 'invalid',
          ShortplayResolverConfig.episodesEnabledField: 'invalid',
        });
      expect(cfg.timeoutMs, 200);
      expect(cfg.ttlSec, 86400);
      expect(cfg.primary, '');
      expect(cfg.fallbackEnabled, isFalse);
      expect(cfg.episodesEnabled, isFalse);
    });

    test('编译期 SHORTPLAY_RESOLVER=off 强制覆盖远程开启', () {
      final cfg =
          ShortplayResolverConfig(
            compileTimeMode: 'off',
            compileTimeBaseUrl: 'https://compile.example.com',
          )..applyRemoteConfig(<String, dynamic>{
            ShortplayResolverConfig.enabledField: true,
          });
      expect(cfg.enabled, isFalse);
      expect(cfg.baseUrl, 'https://compile.example.com');
    });
  });

  group('本地 GetStorage 缓存与 AppSession 接线', () {
    test('persistCache 只落白名单列，restoreCache 完整恢复且支持关闭覆盖', () async {
      final writer = ShortplayResolverConfig()
        ..applyRemoteConfig(<String, dynamic>{
          ShortplayResolverConfig.enabledField: true,
          ShortplayResolverConfig.primaryField: 'mydouyin',
          ShortplayResolverConfig.fallbackEnabledField: false,
          ShortplayResolverConfig.baseUrlField:
              'https://sp-resolver.zhenhewenyin.top/',
          ShortplayResolverConfig.timeoutMsField: 4500,
          ShortplayResolverConfig.ttlSecField: 600,
          ShortplayResolverConfig.codecsField: 'h264,hevc',
          ShortplayResolverConfig.episodesEnabledField: true,
          ShortplayResolverConfig.preferField: 'compat',
          'unrelated_secret': 'should_not_persist',
        });
      await writer.persistCache(storage);

      final rawCached = storage.read<dynamic>(ShortplayResolverConfig.cacheKey);
      expect(rawCached, isA<Map>());
      final map = Map<String, dynamic>.from(rawCached as Map);
      expect(map.containsKey('unrelated_secret'), isFalse);

      final reader = ShortplayResolverConfig()..restoreCache(storage);
      expect(reader.enabled, isTrue);
      expect(reader.primary, 'mydouyin');
      expect(reader.fallbackEnabled, isFalse);
      expect(reader.baseUrl, 'https://sp-resolver.zhenhewenyin.top');
      expect(reader.timeoutMs, 4500);
      expect(reader.ttlSec, 600);
      expect(reader.codecs, const <String>['h264', 'h265']);
      expect(reader.episodesEnabled, isTrue);
      expect(reader.prefer, ShortplayResolverPrefer.compat);

      // 远程切回关闭后覆盖缓存，重启恢复为关闭。
      writer.applyRemoteConfig(const <String, dynamic>{});
      await writer.persistCache(storage);

      final reopened = ShortplayResolverConfig()..restoreCache(storage);
      expect(reopened.enabled, isFalse);
      expect(reopened.baseUrl, isNull);
      expect(reopened.episodesEnabled, isFalse);
    });

    test('损坏的本地缓存静默忽略并保持默认关闭', () async {
      await storage.write(ShortplayResolverConfig.cacheKey, 'corrupted_string');
      final cfg = ShortplayResolverConfig()..restoreCache(storage);
      expect(cfg.enabled, isFalse);
      expect(cfg.baseUrl, isNull);
    });

    test('AppSession.applyRemoteShortplayConfig 更新共享配置与本地缓存', () async {
      AppSession.applyRemoteShortplayConfig(<String, dynamic>{
        ShortplayResolverConfig.enabledField: true,
        ShortplayResolverConfig.baseUrlField:
            'https://sp-resolver.zhenhewenyin.top',
        ShortplayResolverConfig.timeoutMsField: 6000,
        ShortplayResolverConfig.episodesEnabledField: true,
      }, storage: storage);
      await storage.queue.add(() async {});

      final shared = ShortplayResolverConfig.shared;
      expect(shared.enabled, isTrue);
      expect(shared.baseUrl, 'https://sp-resolver.zhenhewenyin.top');
      expect(shared.timeoutMs, 6000);
      expect(shared.episodesEnabled, isTrue);

      final restored = ShortplayResolverConfig()..restoreCache(storage);
      expect(restored.enabled, isTrue);
      expect(restored.baseUrl, 'https://sp-resolver.zhenhewenyin.top');

      // 空配置行（如尚未加列的库）不报错且回落关闭。
      AppSession.applyRemoteShortplayConfig(
        const <String, dynamic>{},
        storage: storage,
      );
      expect(shared.enabled, isFalse);
      expect(shared.baseUrl, isNull);
      expect(shared.episodesEnabled, isFalse);
    });
  });

  group('createShortplayApi 工厂对象图约束', () {
    test(
      '默认关闭、enabled=false 或 base_url 缺失/非法时返回裸 HongguoShortplayApi 且只建 1 个 Dio',
      () {
        final cases = <ShortplayResolverConfig>[
          ShortplayResolverConfig(),
          ShortplayResolverConfig()..applyRemoteConfig(<String, dynamic>{
            ShortplayResolverConfig.enabledField: false,
            ShortplayResolverConfig.baseUrlField:
                'https://sp-resolver.zhenhewenyin.top',
          }),
          ShortplayResolverConfig()..applyRemoteConfig(<String, dynamic>{
            ShortplayResolverConfig.enabledField: true,
          }),
          ShortplayResolverConfig()..applyRemoteConfig(<String, dynamic>{
            ShortplayResolverConfig.enabledField: true,
            ShortplayResolverConfig.baseUrlField: 'http://insecure.example.com',
          }),
        ];

        for (final cfg in cases) {
          var dioCount = 0;
          final api = createShortplayApi(
            resolverConfig: cfg,
            dioFactory: () {
              dioCount++;
              return Dio();
            },
          );
          expect(api, isA<HongguoShortplayApi>());
          expect(api, isNot(isA<ResolverShortplayApi>()));
          expect(dioCount, 1, reason: '关闭或地址无效时不得多构造 resolver Dio');
          api.dispose();
        }
      },
    );

    test('开关开启且 base_url 合法时包装 ResolverShortplayApi', () {
      var dioCount = 0;
      final cfg = ShortplayResolverConfig()
        ..applyRemoteConfig(<String, dynamic>{
          ShortplayResolverConfig.enabledField: true,
          ShortplayResolverConfig.baseUrlField:
              'https://sp-resolver.zhenhewenyin.top',
        });
      final api = createShortplayApi(
        resolverConfig: cfg,
        dioFactory: () {
          dioCount++;
          return Dio();
        },
      );
      expect(api, isA<ResolverShortplayApi>());
      expect(dioCount, 2);
      api.dispose();
    });
  });
}
