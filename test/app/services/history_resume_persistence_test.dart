import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/services/history_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
// 复用 Supabase 已锁定的传递依赖，仅在测试边界拦截 HTTP，不新增运行时依赖。
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _FailingHistoryFlushQueue extends GetQueue {
  bool failNext = true;

  @override
  Future<T> add<T>(Function job) {
    if (failNext) {
      failNext = false;
      return super.add<T>(() async {
        throw const FileSystemException('历史主文件写入失败');
      });
    }
    return super.add<T>(job);
  }
}

class _RepeatedFailingHistoryQueue extends GetQueue {
  int _calls = 0;

  @override
  Future<T> add<T>(Function job) {
    final call = _calls++;
    if (call == 0 || call == 2) {
      return super.add<T>(() async {
        throw const FileSystemException('连续主文件写入失败');
      });
    }
    return super.add<T>(job);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory root;
  late Directory directory;
  late GetStorage box;
  late HistoryService history;
  String? userId;
  bool enabled = true;

  setUpAll(() async {
    root = await Directory.systemTemp.createTemp('history_resume_tests_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (_) async => root.path);
  });
  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    await root.delete(recursive: true);
  });
  setUp(() async {
    directory = await Directory(
      '${root.path}/${DateTime.now().microsecondsSinceEpoch}',
    ).create();
    box = GetStorage(
      'resume_${directory.path.split('/').last}',
      directory.path,
    );
    await box.initStorage;
    userId = null;
    enabled = true;
    history = HistoryService(
      storage: box,
      identity: () => userId,
      historyEnabled: () => enabled,
      isLoggedIn: () => false,
    );
  });
  tearDown(() async {
    await history.flushLocalWrites().catchError((Object _) {});
    await box.erase();
    await box.queue.add(() async {});
  });

  MovieDetailEntity movie({int position = 45, String name = '测试影片'}) =>
      MovieDetailEntity()
        ..vodId = 12
        ..vodName = name
        ..vodYear = '2026'
        ..vodPlayUrl = '第一集\$fixture-episode-1#第二集\$fixture-episode-2'
        ..sourceUrl = 'fixture-source'
        ..historyTime = 123456
        ..historyPlayIndex = 1
        ..historyPosition = position
        ..historyDuration = 300;

  Future<Map<String, dynamic>> disk() async {
    final file = directory.listSync().whereType<File>().firstWhere(
      (file) => file.path.endsWith('.gs'),
    );
    return Map<String, dynamic>.from(jsonDecode(await file.readAsString()));
  }

  void connectRemote(Future<http.Response> Function(http.Request) respond) {
    final client = SupabaseClient(
      'https://history-fixture.invalid',
      'fixture-public-key',
      httpClient: MockClient((request) async {
        final response = await respond(request);
        return http.Response.bytes(
          response.bodyBytes,
          response.statusCode,
          headers: response.headers,
          request: request,
        );
      }),
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    addTearDown(client.dispose);
    history = HistoryService(
      storage: box,
      identity: () => userId,
      historyEnabled: () => enabled,
      isLoggedIn: () => userId != null,
      supabaseClient: client,
    );
  }

  Map<String, dynamic> remoteRow(MovieDetailEntity entity) => {
    'user_id': userId,
    'content_key': history.buildContentKey(entity),
    'history_time': entity.historyTime,
    'episode_index': entity.historyPlayIndex,
    'position_seconds': entity.historyPosition,
    'duration_seconds': entity.historyDuration,
    'is_short_drama': false,
    'source_name': entity.sourceName,
    'source_url': entity.sourceUrl,
    'jx_url': entity.jxUrl,
    'vod_name': entity.vodName,
    'vod_pic': entity.vodPic,
    'snapshot': entity.toJson(),
  };

  test('可等待快照落盘且保持原 JSON 与分区，读取结果独立于活动实体', () async {
    final entity = movie();
    final key = history.buildContentKey(entity);
    final session = history.beginResumeSession(entity);
    expect(session.contentKey, key);
    expect(session.identityKey, history.resumeIdentityKey);
    expect(await history.saveHistoryForResume(session, entity), true);
    final persisted = await disk();
    expect(persisted['videoHistoryKey_guest'], {key: entity.toJson()});
    entity.historyPosition = 90;
    final restored = history.readResumeRecord(key)!;
    expect(restored.historyPosition, 45);
    restored.historyPosition = 180;
    expect(history.readResumeRecord(key)?.historyPosition, 45);
    final newer = movie(position: 80);
    expect(await history.saveHistoryForResume(session, newer), true);
    expect(history.isResumeSessionValid(session), true);
    expect(history.readResumeRecord(key)?.historyPosition, 80);
  });

  test('旧 void 保存与删除仍同步可读，迟到快照不能在删除后复活', () async {
    final entity = movie();
    final key = history.buildContentKey(entity);
    final session = history.beginResumeSession(entity);
    final initialRevision = history.revision.value;
    history.saveHistory(entity);
    expect(history.getHistoryList().single.historyPosition, 45);
    expect(history.revision.value, greaterThan(initialRevision));
    final pending = history.saveHistoryForResume(session, movie(position: 90));
    history.removeHistory(entity);
    expect(history.getHistoryList(), isEmpty);
    expect(history.isResumeSessionValid(session), false);
    expect(await pending, false);
    expect(await history.saveHistoryForResume(session, movie()), false);
    await history.flushLocalWrites();
    expect((await disk())['videoHistoryKey_guest'], isEmpty);
    expect(history.readResumeRecord(key), isNull);
    final next = history.beginResumeSession(entity);
    expect(await history.saveHistoryForResume(next, entity), true);
  });

  test('清空使所有会话失效且串行 flush 不重新写入旧记录', () async {
    final first = movie();
    final second = movie(name: '另一影片');
    final session = history.beginResumeSession(first);
    history.saveHistory(first);
    history.saveHistory(second);
    final pending = history.saveHistoryForResume(session, movie(position: 90));
    await history.clearHistory();
    expect(await pending, false);
    expect(await history.saveHistoryForResume(session, first), false);
    await history.flushLocalWrites();
    expect(history.getHistoryList(), isEmpty);
    expect((await disk())['videoHistoryKey_guest'], isEmpty);
  });

  test('切号隔离写入且返回原身份后旧会话仍失效，身份 key 不含账号 ID', () async {
    final entity = movie();
    final guest = history.beginResumeSession(entity);
    final guestIdentity = history.resumeIdentityKey;
    final pending = history.saveHistoryForResume(guest, entity);
    userId = 'private-account-identifier';
    final accountIdentity = history.resumeIdentityKey;
    expect(accountIdentity, isNot(guestIdentity));
    expect(accountIdentity, isNot(contains(userId!)));
    expect(await pending, false);
    expect(history.getHistoryList(), isEmpty);
    expect(await history.saveHistoryForResume(guest, entity), false);
    final account = history.beginResumeSession(entity);
    expect(
      await history.saveHistoryForResume(account, movie(position: 100)),
      true,
    );
    userId = null;
    expect(history.resumeIdentityKey, guestIdentity);
    expect(
      history
          .readResumeRecord(history.buildContentKey(entity))
          ?.historyPosition,
      45,
    );
    expect(history.isResumeSessionValid(guest), false);
    expect(await history.saveHistoryForResume(account, entity), false);
  });

  test('关闭并重开历史使旧会话失效，单纯刷新身份不会触发磁盘写入', () async {
    final entity = movie();
    final session = history.beginResumeSession(entity);
    box.queue = _FailingHistoryFlushQueue();
    enabled = false;
    history.refreshResumeIdentity();
    expect(history.readResumeRecord(history.buildContentKey(entity)), isNull);
    enabled = true;
    history.refreshResumeIdentity();
    expect(history.isResumeSessionValid(session), false);
    await history.flushLocalWrites();
    final next = history.beginResumeSession(entity);
    await expectLater(
      history.saveHistoryForResume(next, entity),
      throwsA(isA<FileSystemException>()),
    );
    expect(history.readResumeRecord(history.buildContentKey(entity)), isNull);
  });

  test('主文件写入失败回滚内存并拒绝成功，重试后可读取真实落盘快照', () async {
    final entity = movie();
    final session = history.beginResumeSession(entity);
    box.queue = _FailingHistoryFlushQueue();
    await expectLater(
      history.saveHistoryForResume(session, entity),
      throwsA(isA<FileSystemException>()),
    );
    expect(history.getHistoryList(), isEmpty);
    expect(await history.saveHistoryForResume(session, entity), true);
    expect((await disk())['videoHistoryKey_guest'], isNotEmpty);
  });

  test('排队的两个保存均写盘失败时不会把未落盘的第一次快照当作有效历史', () async {
    final first = movie();
    final session = history.beginResumeSession(first);
    box.queue = _RepeatedFailingHistoryQueue();
    final firstSave = history.saveHistoryForResume(session, first);
    final firstFailure = expectLater(
      firstSave,
      throwsA(isA<FileSystemException>()),
    );
    final secondSave = history.saveHistoryForResume(
      session,
      movie(position: 90),
    );
    final secondFailure = expectLater(
      secondSave,
      throwsA(isA<FileSystemException>()),
    );
    await Future.wait([firstFailure, secondFailure]);
    expect(history.readResumeRecord(session.contentKey), isNull);
    expect(history.getHistoryList(), isEmpty);
  });

  test('既有 JSON 按旧内容身份规则读取，不写迁移数据或创建额外记录', () async {
    final entity = movie();
    await box.write('videoHistoryKey_guest', {'legacy-id': entity.toJson()});
    await box.queue.add(() async {});
    final persistedBefore = await disk();
    final restored = history.readResumeRecord(history.buildContentKey(entity));
    expect(restored?.historyPosition, 45);
    expect(restored?.sourceUrl, 'fixture-source');
    await history.flushLocalWrites();
    expect(await disk(), persistedBefore);
  });

  for (final operation in ['删除', '清空']) {
    test('本地原先为空时$operation也会阻止迟到云端拉取复活记录', () async {
      userId = 'account-a';
      final response = Completer<http.Response>();
      final requested = Completer<void>();
      connectRemote((request) async {
        if (request.method == 'GET') {
          requested.complete();
          return response.future;
        }
        return http.Response(
          '',
          204,
          headers: {'content-type': 'application/json'},
        );
      });
      final entity = movie();
      final loading = history.refreshHistoryFromRemote();
      await requested.future;
      if (operation == '删除') {
        history.removeHistory(entity);
      } else {
        await history.clearHistory();
      }
      response.complete(
        http.Response(
          jsonEncode([remoteRow(entity)]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      );
      await loading;
      await history.flushLocalWrites();
      expect(history.getHistoryList(), isEmpty);
      expect(history.readResumeRecord(history.buildContentKey(entity)), isNull);
    });
  }

  test('登录合并与云端最新进度统一发出变更且保留游客分区', () async {
    final guest = movie();
    final account = movie(position: 80)..historyTime = 123457;
    final remote = movie(position: 100)..historyTime = 123458;
    final key = history.buildContentKey(guest);
    await box.write('videoHistoryKey_guest', {key: guest.toJson()});
    await box.write('videoHistoryKey_account-a', {key: account.toJson()});
    await box.queue.add(() async {});
    userId = 'account-a';
    final payloads = <Map<String, dynamic>>[];
    connectRemote((request) async {
      if (request.method == 'GET') {
        return http.Response(
          jsonEncode([remoteRow(remote)]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      payloads.add(Map<String, dynamic>.from(jsonDecode(request.body)));
      return http.Response(
        '',
        201,
        headers: {'content-type': 'application/json'},
      );
    });
    final before = history.revision.value;
    await history.syncAfterLogin();
    expect(history.revision.value, greaterThan(before));
    expect(history.readResumeRecord(key)?.historyPosition, 100);
    expect(
      (box.read('videoHistoryKey_guest') as Map)[key]['historyPosition'],
      45,
    );
    expect(payloads.single['user_id'], 'account-a');
    expect(payloads.single['position_seconds'], 80);
    expect(payloads.single['snapshot'], account.toJson());
    expect(
      (await disk())['videoHistoryKey_account-a'][key]['historyPosition'],
      100,
    );
  });

  test('切换账号再切回也会废弃切号前发起的云端请求', () async {
    userId = 'account-a';
    final response = Completer<http.Response>();
    final requested = Completer<void>();
    connectRemote((request) async {
      requested.complete();
      return response.future;
    });
    final loading = history.refreshHistoryFromRemote();
    await requested.future;
    userId = 'account-b';
    history.refreshResumeIdentity();
    userId = 'account-a';
    history.refreshResumeIdentity();
    response.complete(
      http.Response(
        jsonEncode([remoteRow(movie())]),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      ),
    );
    await loading;
    expect(history.getHistoryList(), isEmpty);
  });

  test('登录合并落盘等待期间删除记录，不再把合并前快照上传或拉回复活', () async {
    final entity = movie();
    final key = history.buildContentKey(entity);
    await box.write('videoHistoryKey_guest', {key: entity.toJson()});
    await box.queue.add(() async {});
    userId = 'account-a';
    final requests = <String>[];
    connectRemote((request) async {
      requests.add(request.method);
      return request.method == 'GET'
          ? http.Response(
              jsonEncode([remoteRow(entity)]),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            )
          : http.Response(
              '',
              204,
              headers: {'content-type': 'application/json'},
            );
    });
    final syncing = history.syncAfterLogin();
    history.removeHistory(entity);
    await syncing;
    await history.flushLocalWrites();
    expect(history.getHistoryList(), isEmpty);
    expect(requests, ['DELETE']);
  });
}
