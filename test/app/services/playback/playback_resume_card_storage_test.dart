import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:zhenhe/app/services/playback/playback_resume_card_service.dart';
import 'package:zhenhe/app/services/playback/resume_card_bridge.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

class _Bridge implements ShortplayResumeCardBridge {
  final events = StreamController<void>.broadcast(sync: true);
  final prepared = <Map<String, Object?>>[];
  String? pending;
  int invalidated = 0;
  @override
  Stream<void> get clicks => events.stream;
  @override
  Future<bool> available() async => true;
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<bool> prepare(Map<String, Object?> payload) async {
    prepared.add(Map.from(payload));
    return true;
  }

  @override
  Future<bool> show(Map<String, Object?> payload) async => true;
  @override
  Future<void> dismiss() async {}
  @override
  Future<void> invalidate() async {
    invalidated++;
    pending = null;
  }

  @override
  Future<String?> takePendingClick() async {
    final value = pending;
    pending = null;
    return value;
  }

  void click(String token) {
    pending = token;
    events.add(null);
  }
}

class _FailingFlushQueue extends GetQueue {
  bool failNext = true;
  @override
  Future<T> add<T>(Function job) {
    if (failNext) {
      failNext = false;
      return super.add<T>(() async {
        throw const FileSystemException('续播索引主文件写入失败');
      });
    }
    return super.add<T>(job);
  }
}

class _GatedFlushQueue extends GetQueue {
  final entered = Completer<void>();
  final release = Completer<void>();
  bool first = true;
  @override
  Future<T> add<T>(Function job) {
    if (first) {
      first = false;
      return super.add<T>(() async {
        entered.complete();
        await release.future;
        return await job() as T;
      });
    }
    return super.add<T>(job);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  const token = '0123456789abcdef0123456789abcdef0123456789abcdef';
  const legacyKey = 'shortplay_resume_card_fixture_v1';
  final now = DateTime(2026, 10, 16, 12);
  late Directory directory;
  late GetStorage box;
  late String boxName;
  late _Bridge bridge;
  late StorageResumeCardIndexStore store;
  final services = <PlaybackResumeCardService>[];
  final navigated = <ResumeCardTarget>[];
  var identity = 'guest', legacyReads = 0;
  late RxInt revision;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('resume_card_storage_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (_) async => directory.path);
    boxName = directory.path.split('/').last;
    box = GetStorage(boxName, directory.path);
    await box.initStorage;
    store = StorageResumeCardIndexStore(box);
    bridge = _Bridge();
    identity = 'guest';
    revision = 0.obs;
    legacyReads = 0;
    navigated.clear();
    services.clear();
  });
  tearDown(() async {
    for (final service in services.reversed) {
      await service.close();
    }
    await bridge.events.close();
    await box.queue.add(() async {});
    // GetStorage 的备份异步尾部也必须完成，避免测试结束后写入已删除目录。
    await Future<void>.delayed(Duration.zero);
    if (await directory.exists()) await directory.delete(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
  });

  Map<String, dynamic> entry({String kind = 'video', String? entryToken}) => {
    'kind': kind,
    'contentId': 'film-1',
    'partition': 'guest',
    'recordUpdatedAtMs': 42,
    'token': entryToken ?? token,
    'expiresAtMs': now.add(const Duration(hours: 8)).millisecondsSinceEpoch,
  };

  ResumeCardSource source(String kind, {bool legacy = false}) =>
      ResumeCardSource(
        kind: kind,
        identity: () => identity,
        enabled: () => true,
        revision: revision,
        resolve: (value) =>
            value['contentId'] == 'film-1' && value['recordUpdatedAtMs'] == 42
            ? ResumeCardTarget(
                kind: kind,
                contentId: 'film-1',
                record: const {'positionMs': 320000, 'episodeIndex': 2},
              )
            : null,
        legacyIndex: legacy
            ? () {
                legacyReads++;
                return box.read<Map<String, dynamic>>(legacyKey);
              }
            : null,
      );

  PlaybackResumeCardService create({
    bool legacy = false,
    Future<void> Function(ResumeCardTarget, bool Function())? navigate,
  }) {
    final service = PlaybackResumeCardService(
      bridge: bridge,
      store: store,
      sources: [
        source('video'),
        source('shortplay', legacy: legacy),
      ],
      now: () => now,
      tokenFactory: () => token,
      navigate:
          navigate ??
          (target, current) async {
            if (current()) navigated.add(target);
          },
    );
    services.add(service);
    return service;
  }

  Future<Map<String, dynamic>> disk() async {
    await box.queue.add(() async {});
    return Map<String, dynamic>.from(
      jsonDecode(await File('${directory.path}/$boxName.gs').readAsString()),
    );
  }

  Future<void> reopenFromDisk() async {
    final previous = File('${directory.path}/$boxName.gs');
    await box.queue.add(() async {});
    boxName = '${boxName}_reopened';
    await previous.copy('${directory.path}/$boxName.gs');
    // 新容器名绕过 GetStorage 的进程内实例缓存，真实从主文件读取。
    box = GetStorage(boxName, directory.path);
    await box.initStorage;
    store = StorageResumeCardIndexStore(box);
  }

  test('通用索引真实落盘并可在新GetStorage实例恢复', () async {
    expect(await store.write(entry()), true);
    final persisted = await disk();
    expect(persisted[StorageResumeCardIndexStore.key]['schemaVersion'], 2);
    await reopenFromDisk();
    expect(store.read()?['token'], token);
    expect(store.read()?['recordUpdatedAtMs'], 42);
  });

  for (final expiry in ['刚好过期', '超过8小时']) {
    test('$expiry的磁盘索引不得冷启动导航', () async {
      final value = entry();
      value['expiresAtMs'] = expiry == '刚好过期'
          ? now.millisecondsSinceEpoch
          : now
                .add(const Duration(hours: 8, milliseconds: 1))
                .millisecondsSinceEpoch;
      await store.write(value);
      await reopenFromDisk();
      bridge.pending = token;
      final service = create();
      await service.initialize();
      service.setNavigationReady();
      await service.flush();
      expect(navigated, isEmpty);
      expect(service.notice.value, '继续观看记录已失效');
    });
  }

  test('未知schema从磁盘读取后不得导航', () async {
    await box.write(StorageResumeCardIndexStore.key, {
      ...entry(),
      'schemaVersion': 99,
    });
    await reopenFromDisk();
    expect(store.read(), isNull);
    bridge.pending = token;
    final service = create();
    await service.initialize();
    service.setNavigationReady();
    await service.flush();
    expect(navigated, isEmpty);
  });

  for (final malformed in ['../../forged', '含空格 token', '']) {
    test('持久化畸形token「$malformed」不能恢复即使内容记录有效', () async {
      await store.write(entry(entryToken: malformed));
      await reopenFromDisk();
      bridge.pending = malformed;
      final service = create();
      await service.initialize();
      service.setNavigationReady();
      await service.flush();
      expect(navigated, isEmpty);
    });
  }

  test('真实GetStorage主文件写失败不能prepare或以内存值冒充持久化成功', () async {
    final service = create();
    await service.initialize();
    service.setNavigationReady();
    final owner = Object();
    service.attach(owner, kind: 'video', resume: (_) async {});
    final errors = <Object>[];
    box.queue = _FailingFlushQueue();
    await runZonedGuarded<Future<void>>(() async {
      await service.update(
        owner,
        ResumeCardSnapshot(
          kind: 'video',
          contentId: 'film-1',
          partition: identity,
          recordRevision: 42,
          payload: const {'title': '真实影片', 'episodeNumber': 3},
          isValid: () => true,
        ),
      );
      await box.queue.add(() async {});
    }, (error, _) => errors.add(error));
    expect(bridge.prepared, isEmpty);
    expect(errors, isEmpty, reason: '真实flush错误应由存储边界处理');
    expect(store.read(), isNull);
    expect((await disk())[StorageResumeCardIndexStore.key], isNull);
  });

  test('write必须等待主文件，随后排队clear不能被较早写入复活', () async {
    final gate = _GatedFlushQueue();
    box.queue = gate;
    var completed = false;
    final writing = store.write(entry()).then((result) {
      completed = true;
      return result;
    });
    await gate.entered.future;
    final clearing = store.clear();
    try {
      expect(completed, false);
      expect(store.read(), isNull, reason: '主文件提交前不能把暂存索引当成冷启动目标');
    } finally {
      gate.release.complete();
    }
    expect(await writing, true);
    await clearing;
    expect(store.read(), isNull);
    expect((await disk()).containsKey(StorageResumeCardIndexStore.key), false);
  });

  test('清空主文件失败保留原索引，重试后真实删除', () async {
    await store.write(entry());
    box.queue = _FailingFlushQueue();
    await expectLater(store.clear(), throwsA(isA<FileSystemException>()));
    expect(store.read()?['token'], token);
    expect((await disk())[StorageResumeCardIndexStore.key]['token'], token);
    await store.clear();
    expect((await disk()).containsKey(StorageResumeCardIndexStore.key), false);
  });

  test('迁移标记主文件失败不能在内存假报已接管，重试真实落盘', () async {
    box.queue = _FailingFlushQueue();
    await expectLater(
      store.markMigrated(),
      throwsA(isA<FileSystemException>()),
    );
    expect(store.migrated, false);
    expect((await disk())['playback_resume_card_migrated_v2'], isNull);
    await store.markMigrated();
    await reopenFromDisk();
    expect(store.migrated, true);
  });

  test('覆盖索引写失败回滚旧值而非保留未提交的新token', () async {
    await store.write(entry());
    box.queue = _FailingFlushQueue();
    expect(
      await store.write(
        entry(entryToken: 'abcdef0123456789abcdef0123456789abcdef0123456789'),
      ),
      false,
    );
    expect(store.read()?['token'], token);
    expect((await disk())[StorageResumeCardIndexStore.key]['token'], token);
  });

  test('旧短剧仅迁移一次，清空通用索引并重建服务后不回读legacy', () async {
    await box.write(
      legacyKey,
      {...entry(kind: 'shortplay'), 'seriesId': 'film-1'}
        ..remove('kind')
        ..remove('contentId'),
    );
    final first = create(legacy: true);
    await first.initialize();
    expect(store.read()?['kind'], 'shortplay');
    expect(store.migrated, true);
    expect(legacyReads, 1);
    final persisted = await disk();
    expect(persisted[StorageResumeCardIndexStore.key]['schemaVersion'], 2);
    await first.close();
    await store.clear();
    await reopenFromDisk();
    expect(store.migrated, true);
    expect(store.read(), isNull);
    bridge.pending = token;
    final restarted = create(legacy: true);
    await restarted.initialize();
    restarted.setNavigationReady();
    await restarted.flush();
    expect(legacyReads, 1);
    expect(navigated, isEmpty);
    expect(store.read(), isNull);
    expect(box.read(legacyKey), isNotNull);
  });

  test('冷启动等待导航门禁，重复点击仅从有效磁盘记录恢复一次', () async {
    await store.write(entry());
    await reopenFromDisk();
    bridge.pending = token;
    final service = create();
    await service.initialize();
    await service.flush();
    bridge.click(token);
    await service.flush();
    expect(navigated, isEmpty);
    service.setNavigationReady();
    await service.flush();
    bridge.click(token);
    await service.flush();
    expect(navigated, hasLength(1));
    expect(navigated.single.record, const {
      'positionMs': 320000,
      'episodeIndex': 2,
    });
  });

  test('等待导航清理后身份改变必须取消旧目标', () async {
    await store.write(entry());
    bridge.pending = token;
    final entered = Completer<void>(), release = Completer<void>();
    addTearDown(() {
      if (!release.isCompleted) release.complete();
    });
    final service = create(
      navigate: (target, current) async {
        entered.complete();
        await release.future;
        if (current()) navigated.add(target);
      },
    );
    await service.initialize();
    service.setNavigationReady();
    await entered.future;
    identity = 'other-account';
    revision.value++;
    release.complete();
    await service.flush();
    expect(navigated, isEmpty);
    expect(store.read(), isNull);
    expect(bridge.invalidated, greaterThan(0));
  });
}
