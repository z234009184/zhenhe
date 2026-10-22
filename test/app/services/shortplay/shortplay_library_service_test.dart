import 'dart:convert';
import 'dart:async';
import 'package:get/get.dart';
import 'dart:io';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/data/shortplay/shortplay_playback_record.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_library_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';

class FailingFlushQueue extends GetQueue {
  bool fail = true;
  @override
  Future<T> add<T>(Function job) {
    if (fail) {
      fail = false;
      return super.add<T>(() async {
        throw const FileSystemException('主文件写入失败');
      });
    }
    return super.add<T>(job);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late Directory root;
  setUpAll(() async {
    root = await Directory.systemTemp.createTemp('shortplay_library_tests_');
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
  late GetStorage box;
  late ShortplayLibraryService store;
  String? user;
  bool enabled = true;
  setUp(() async {
    dir = await Directory(
      '${root.path}/case_${DateTime.now().microsecondsSinceEpoch}',
    ).create(recursive: true);
    final name = 'shortplay_test_${dir.path.split('/').last}';
    box = GetStorage(name, dir.path);
    await box.initStorage;
    user = null;
    enabled = true;
    store = ShortplayLibraryService(
      storage: box,
      identity: () => user,
      historyEnabled: () => enabled,
    );
  });
  tearDown(() async {
    store.onClose();
    await box.erase();
    await box.queue.add(() async {});
  });
  const series = ShortplaySeries(
    id: 's',
    title: '剧',
    intro: '简介',
    tags: ['悬疑'],
  );
  ShortplayPlaybackRecord record([int position = 12000]) =>
      ShortplayPlaybackRecord(
        series: series,
        episodeId: 'v2',
        episodeIndex: 2,
        episodeCount: 60,
        positionMs: position,
        durationMs: 68000,
        updatedAtMs: 123456,
      );

  Map<String, dynamic> resumeIndex() => {
    'token': 'opaque-token',
    'seriesId': 's',
    'recordUpdatedAtMs': 123456,
    'expiresAtMs': 9999999999999,
    'offlineOnly': false,
    'cachedDefinition': null,
  };

  test('续播索引必须来自已落盘记录，可冷启动读取且不改变历史格式', () async {
    final session = store.beginWatching('s');
    expect(await store.saveResumeCardIndex(session, resumeIndex()), false);
    expect(store.records, isEmpty);
    await store.saveProgress(session, record());
    final history = jsonEncode(box.read(store.resumeIdentityKey));
    expect(await store.saveResumeCardIndex(session, resumeIndex()), true);
    expect(jsonEncode(box.read(store.resumeIdentityKey)), history);
    expect(store.resumeCardIndex?['partition'], store.resumeIdentityKey);
    expect(store.resumeCardIndex?['schemaVersion'], 1);
    expect(
      () => store.resumeCardIndex!['token'] = 'tampered',
      throwsUnsupportedError,
    );
    final restored = ShortplayLibraryService(
      storage: box,
      identity: () => user,
      historyEnabled: () => enabled,
    );
    expect(restored.resumeCardIndex?['token'], 'opaque-token');
    restored.onClose();
    await store.clearResumeCardIndex();
    expect(store.resumeCardIndex, isNull);
    expect(jsonEncode(box.read(store.resumeIdentityKey)), history);
  });

  test('关闭历史立即隐藏索引，重新开启不接受迟到保存', () async {
    final session = store.beginWatching('s');
    await store.saveProgress(session, record());
    await store.saveResumeCardIndex(session, resumeIndex());
    final pending = store.saveResumeCardIndex(session, resumeIndex());
    enabled = false;
    store.refreshIdentity();
    expect(store.resumeCardIndex, isNull);
    enabled = true;
    store.refreshIdentity();
    expect(await pending, false);
    expect(store.isWatchSessionValid(session), false);
    await store.saveMobilePrewarm(false); // 等待同一持久化队列完成。
    expect(box.read('shortplay_resume_card_v1'), isEmpty);
    expect(store.resumeCardIndex, isNull);
    expect(store.records.single.positionMs, 12000);
  });

  test('拒绝无效索引字段和不匹配的记录版本，正常新进度不废弃已有索引', () async {
    final session = store.beginWatching('s');
    await store.saveProgress(session, record());
    expect(
      await store.saveResumeCardIndex(session, {
        ...resumeIndex(),
        'cachedDefinition': {'url': '不应保存的临时数据'},
      }),
      false,
    );
    expect(
      await store.saveResumeCardIndex(session, {
        ...resumeIndex(),
        'recordUpdatedAtMs': 123455,
      }),
      false,
    );
    expect(await store.saveResumeCardIndex(session, resumeIndex()), true);
    await store.saveProgress(
      session,
      ShortplayPlaybackRecord.fromJson({
        ...record(20000).toJson(),
        'updatedAtMs': 123457,
      }),
    );
    expect(store.resumeCardIndex?['token'], 'opaque-token');
    expect(store.resumeRecord('s')?.positionMs, 20000);
  });

  test('身份变化立即废弃旧索引，返回原身份也不会复活', () async {
    final guest = store.beginWatching('s');
    await store.saveProgress(guest, record());
    await store.saveResumeCardIndex(guest, resumeIndex());
    user = 'other-account';
    store.refreshIdentity();
    expect(store.resumeCardIndex, isNull);
    user = null;
    store.refreshIdentity();
    expect(await store.saveResumeCardIndex(guest, resumeIndex()), false);
    await store.saveMobilePrewarm(false);
    expect(box.read('shortplay_resume_card_v1'), isEmpty);
    expect(store.records.single.positionMs, 12000);
  });

  test('没有续播索引或在途保存时身份与策略变化不启动无意义磁盘清理', () async {
    box.queue = FailingFlushQueue();
    user = 'new-account';
    store.refreshIdentity();
    enabled = false;
    store.refreshIdentity();
    enabled = true;
    store.refreshIdentity();
    expect(store.resumeCardIndex, isNull);
    // 下一次主动保存仍遇到预设的首次磁盘失败，说明刷新未发起任何写盘。
    await expectLater(
      store.savePlaybackSpeed(1.25),
      throwsA(isA<FileSystemException>()),
    );
    expect(store.playbackSpeed, 1);
  });

  test('首次索引仍在队列中时身份变化也必须持久化失效', () async {
    final session = store.beginWatching('s');
    await store.saveProgress(session, record());
    final pending = store.saveResumeCardIndex(session, resumeIndex());
    user = 'new-account';
    store.refreshIdentity();
    expect(await pending, false);
    await store.saveMobilePrewarm(false);
    expect(box.read('shortplay_resume_card_v1'), isEmpty);
    expect(store.resumeCardIndex, isNull);
  });

  test('删除对应记录及清空会同步废弃索引且阻止在途旧任务复活', () async {
    final session = store.beginWatching('s');
    await store.saveProgress(session, record());
    await store.saveResumeCardIndex(session, resumeIndex());
    final pending = store.saveResumeCardIndex(session, resumeIndex());
    final deletion = store.deleteRecord('s');
    expect(store.resumeCardIndex, isNull);
    await deletion;
    expect(await pending, false);
    expect(box.read('shortplay_resume_card_v1'), isEmpty);
    final next = store.beginWatching('s');
    await store.saveProgress(next, record());
    await store.saveResumeCardIndex(next, resumeIndex());
    final clear = store.clearRecords();
    expect(store.resumeCardIndex, isNull);
    await clear;
    expect(await store.saveResumeCardIndex(next, resumeIndex()), false);
    expect(box.read('shortplay_resume_card_v1'), isEmpty);
  });

  test('续播索引写盘失败回滚内存并准确报告错误', () async {
    final session = store.beginWatching('s');
    await store.saveProgress(session, record());
    box.queue = FailingFlushQueue();
    await expectLater(
      store.saveResumeCardIndex(session, resumeIndex()),
      throwsA(isA<FileSystemException>()),
    );
    expect(store.resumeCardIndex, isNull);
    expect(store.records.single.positionMs, 12000);
    expect(await store.saveResumeCardIndex(session, resumeIndex()), true);
  });

  test('移动网络预热默认关闭，持久化恢复且不保存临时来源', () async {
    expect(store.mobilePrewarmEnabled, false);
    await store.saveMobilePrewarm(true);
    final restored = ShortplayLibraryService(
      storage: box,
      identity: () => null,
      historyEnabled: () => true,
    );
    expect(restored.mobilePrewarmEnabled, true);
    await restored.saveMobilePrewarm(false);
    expect(store.mobilePrewarmEnabled, false);
    restored.onClose();
  });
  test('搜索历史去重置顶、最多20条、单删清空且不污染旧搜索记录', () async {
    await box.write('existing_search_history', ['旧模块']);
    for (var i = 0; i < 22; i++) {
      await store.addSearch('词$i');
    }
    await store.addSearch(' 词3 ');
    expect(store.searchHistory.length, 20);
    expect(store.searchHistory.first, '词3');
    expect(store.searchHistory.where((e) => e == '词3').length, 1);
    await store.removeSearch('词3');
    expect(store.searchHistory.contains('词3'), false);
    await store.clearSearchHistory();
    expect(store.searchHistory, isEmpty);
    expect(box.read('existing_search_history'), ['旧模块']);
  });
  test('记录落盘并能由新服务恢复，仅持久化允许的字段和新来源', () async {
    final session = store.beginWatching('s');
    await store.saveProgress(session, record());
    final restored = ShortplayLibraryService(
      storage: box,
      identity: () => user,
      historyEnabled: () => enabled,
    );
    expect(restored.records.single.positionMs, 12000);
    expect(restored.records.single.series.tags, ['悬疑']);
    expect(restored.records.single.episodeId, 'v2');
    final disk = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.gs'))
        .first;
    final serialized = jsonDecode(await disk.readAsString()) as Map;
    expect(jsonEncode(serialized), contains('weeou_shortplay'));
    expect(jsonEncode(serialized), isNot(contains('keyHex')));
    expect(jsonEncode(serialized), isNot(contains('url')));
    restored.onClose();
  });
  test('账号与游客隔离，身份变化前的播放任务不写入新身份或复活旧身份记录', () async {
    final guest = store.beginWatching('s');
    await store.saveProgress(guest, record());
    user = 'account-a';
    store.refreshIdentity();
    expect(store.records, isEmpty);
    await store.addSearch('账号关键词');
    await store.saveProgress(guest, record(20000));
    expect(store.records, isEmpty);
    final account = store.beginWatching('s');
    await store.saveProgress(account, record(30000));
    user = null;
    store.refreshIdentity();
    expect(store.records.single.positionMs, 12000);
    expect(store.searchHistory, isEmpty);
    await store.saveProgress(account, record(40000));
    user = 'account-a';
    store.refreshIdentity();
    expect(store.records.single.positionMs, 30000);
    expect(store.searchHistory, ['账号关键词']);
    await store.saveProgress(guest, record(60000));
    expect(store.records.single.positionMs, 30000);
  });
  test('删除和清空先使在途写入失效，新的一次观看仍可生成记录', () async {
    final old = store.beginWatching('s');
    final delayedSave = store.saveProgress(old, record());
    await store.deleteRecord('s');
    await delayedSave;
    await store.saveProgress(old, record(20000));
    expect(store.records, isEmpty);
    final current = store.beginWatching('s');
    await store.saveProgress(current, record(30000));
    expect(store.records.single.positionMs, 30000);
    await store.clearRecords();
    await store.saveProgress(current, record(40000));
    expect(store.records, isEmpty);
  });
  test('关闭记录开关不写入也不自动续播，重新开启不能接收关闭前的迟到写入', () async {
    final old = store.beginWatching('s');
    await store.saveProgress(old, record());
    enabled = false;
    store.refreshIdentity();
    await store.saveProgress(old, record(20000));
    expect(store.resumeRecord('s'), isNull);
    enabled = true;
    store.refreshIdentity();
    await store.saveProgress(old, record(30000));
    expect(store.records.single.positionMs, 12000);
    await store.saveProgress(store.beginWatching('s'), record(40000));
    expect(store.records.single.positionMs, 40000);
  });
  test('已看完推进下一集、末集重播、指定选集优先且目录变化不越界', () {
    final episodes = List.generate(
      4,
      (i) => ShortplayEpisode(
        seriesId: 's',
        videoId: 'v$i',
        index: i,
        title: '剧集',
      ),
    );
    expect(resolveShortplayResume(episodes, record: record()).index, 2);
    expect(
      resolveShortplayResume(episodes, record: record()).positionMs,
      12000,
    );
    expect(resolveShortplayResume(episodes, record: record(68000)).index, 3);
    expect(
      resolveShortplayResume(episodes, record: record(68000)).positionMs,
      0,
    );
    expect(
      resolveShortplayResume(episodes, record: record(), episodeIndex: 1).index,
      1,
    );
    expect(
      resolveShortplayResume(
        episodes,
        record: record(),
        episodeIndex: 1,
      ).positionMs,
      0,
    );
    expect(
      resolveShortplayResume(episodes.take(1).toList(), record: record()).index,
      0,
    );
    expect(
      resolveShortplayResume(
        episodes.take(1).toList(),
        record: record(),
      ).positionMs,
      0,
    );
  });
  test('主文件写盘失败准确返回错误、不进入未处理异常通道，重试可成功', () async {
    box.queue = FailingFlushQueue();
    final uncaught = <Object>[];
    Object? caught;
    final done = Completer<void>();
    runZonedGuarded(() async {
      try {
        await store.addSearch('失败关键词');
      } catch (e) {
        caught = e;
      }
      done.complete();
    }, (e, _) => uncaught.add(e));
    await done.future;
    await Future<void>.delayed(Duration.zero);
    expect(caught, isA<FileSystemException>());
    expect(uncaught, isEmpty);
    expect(store.error.value, isNotEmpty);
    expect(store.searchHistory, isEmpty);
    await store.addSearch('重试关键词');
    expect(store.searchHistory, ['重试关键词']);
    expect(store.error.value, isEmpty);
  });
}
