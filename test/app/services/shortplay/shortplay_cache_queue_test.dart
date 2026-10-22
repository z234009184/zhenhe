import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_cache_service.dart';
import 'shortplay_cache_service_test.dart' show Reader;

class QueueReader extends Reader {
  int active = 0, maxActive = 0;
  @override
  Future<int> open({
    required String requestId,
    required String url,
    required String keyHex,
  }) async {
    active++;
    if (active > maxActive) maxActive = active;
    return super.open(requestId: requestId, url: url, keyHex: keyHex);
  }

  @override
  Future<void> close(String requestId) async {
    await super.close(requestId);
    active--;
  }
}

class CleanupReader extends QueueReader {
  bool failClose = true;
  @override
  Future<void> close(String id) async {
    if (failClose) {
      failClose = false;
      throw StateError('cleanup');
    }
    await super.close(id);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late QueueReader reader;
  late ShortplayCacheService service;
  var free = 1024 * 1024 * 1024;
  final resolved = <String>[];
  String? fail;
  const series = ShortplaySeries(id: 's', title: '队列剧');
  final episodes = List.generate(
    3,
    (i) =>
        ShortplayEpisode(seriesId: 's', videoId: 'v$i', index: i, title: '集$i'),
  );
  ShortplayCacheService create() => ShortplayCacheService(
    directory: dir,
    reader: reader,
    freeSpace: () async => free,
    resolve: (e, d, c) async {
      resolved.add(e.videoId);
      if (e.videoId == fail) throw StateError('网络失败');
      return ShortplayMediaSource(
        url: Uri.parse('https://example.com/private'),
        keyHex: '0' * 32,
        codec: 'h264',
        definition: d,
      );
    },
  );
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('shortplay_queue_');
    reader = QueueReader();
    free = 1024 * 1024 * 1024;
    resolved.clear();
    fail = null;
    service = create();
    await service.initialize();
  });
  tearDown(() async {
    if (reader.block != null && !reader.block!.isCompleted) {
      reader.block!.complete();
    }
    await service.shutdown();
    await dir.delete(recursive: true);
  });
  Future<void> reading() async {
    while (!reader.offsets.any((o) => o >= 65536)) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  test('多集依次完成且最大一个原生流，重复入队不产生第二份任务', () async {
    await service.enqueue(series, episodes, episodes, '720p');
    await service.enqueue(series, episodes, episodes, '720p');
    await service.waitIdle();
    expect(service.jobs.length, 3);
    expect(
      service.jobs.every((j) => j.state == ShortplayCacheState.complete),
      isTrue,
    );
    expect(reader.maxActive, 1);
    expect(resolved, ['v0', 'v1', 'v2']);
  });
  test('网络失败不堵塞后续集，批量重试只处理失败项', () async {
    fail = 'v1';
    await service.enqueue(series, episodes, episodes, '720p');
    await service.waitIdle();
    expect(service.jobs.map((j) => j.state), [
      ShortplayCacheState.complete,
      ShortplayCacheState.failed,
      ShortplayCacheState.complete,
    ]);
    fail = null;
    await service.resumeMany(
      service.jobs
          .where((j) => j.state == ShortplayCacheState.failed)
          .map((j) => j.id),
    );
    await service.waitIdle();
    expect(
      service.jobs.every((j) => j.state == ShortplayCacheState.complete),
      isTrue,
    );
    expect(resolved, ['v0', 'v1', 'v2', 'v1']);
  });
  test('全部暂停保留字节且前后台不会擅自继续，继续全部后接续', () async {
    reader.block = Completer();
    await service.enqueue(series, episodes, episodes, '720p');
    await reading();
    final pausing = service.pauseAll();
    reader.block!.complete();
    reader.block = null;
    await pausing;
    final partial = service.jobs.first.bytes;
    expect(partial, greaterThan(0));
    expect(
      service.jobs.every((j) => j.state == ShortplayCacheState.paused),
      isTrue,
    );
    await service.setForeground(false);
    await service.setForeground(true);
    expect(service.queueRunning.value, isFalse);
    final before = reader.offsets.length;
    await service.resumeMany(service.jobs.map((j) => j.id));
    await service.waitIdle();
    expect(reader.offsets.skip(before), contains(partial));
    expect(
      service.jobs.every((j) => j.state == ShortplayCacheState.complete),
      isTrue,
    );
  });
  test('删除排队项不打断当前集，迟到完成不会复活已删项', () async {
    reader.block = Completer();
    await service.enqueue(series, episodes, episodes, '720p');
    await reading();
    final id = service.jobs[1].id;
    await service.removeMany([id]);
    expect(service.jobs.length, 2);
    expect(reader.active, 1);
    reader.block!.complete();
    reader.block = null;
    await service.waitIdle();
    expect(service.find(id), isNull);
    expect(resolved, ['v0', 'v2']);
  });
  test('空间不足暂停整个队列，释放空间后可继续，不伪报完成', () async {
    free = 1024;
    await service.enqueue(series, episodes, episodes, '720p');
    await service.waitIdle();
    expect(service.queueRunning.value, isFalse);
    expect(reader.opened, 0);
    expect(service.jobs.first.message, contains('空间不足'));
    free = 1024 * 1024 * 1024;
    await service.resumeMany(service.jobs.map((j) => j.id));
    await service.waitIdle();
    expect(
      service.jobs.every((j) => j.state == ShortplayCacheState.complete),
      isTrue,
    );
  });
  test('v1清单兼容迁移，v2剧集目录每部剧仅存一份并保留旧备份', () async {
    await service.enqueue(series, episodes, [episodes.first], '720p');
    await service.waitIdle();
    final legacy = service.jobs.first.toJson();
    await service.shutdown();
    await File('${dir.path}/manifest.json').writeAsString(
      jsonEncode({
        'version': 1,
        'jobs': [legacy],
      }),
    );
    service = create();
    await service.initialize();
    expect(service.directoryFor('s')!.episodes.length, 3);
    expect(service.jobs.single.state, ShortplayCacheState.complete);
    final json =
        jsonDecode(await File('${dir.path}/manifest.json').readAsString())
            as Map;
    expect(json['version'], 2);
    expect((json['series'] as Map).length, 1);
    expect((json['jobs'] as List).first['episodes'], isNull);
    expect(await File('${dir.path}/manifest.v1.bak').exists(), isTrue);
  });
  test('播放缓冲暂停队列且保留续传，解除优先权后自动恢复', () async {
    reader.block = Completer();
    await service.enqueue(series, episodes, episodes, '720p');
    await reading();
    final owner = Object();
    final blocked = service.setPlaybackPriority(owner, true);
    reader.block!.complete();
    reader.block = null;
    await blocked;
    expect(reader.active, 0);
    expect(
      service.jobs.where((j) => j.state == ShortplayCacheState.complete),
      isEmpty,
    );
    await service.setPlaybackPriority(owner, false);
    await service.waitIdle();
    expect(
      service.jobs.every((j) => j.state == ShortplayCacheState.complete),
      isTrue,
    );
  });
  test('清理失败后重试能恢复队列，不重下已完成的文件', () async {
    await service.shutdown();
    reader = CleanupReader();
    service = create();
    await service.initialize();
    await service.enqueue(series, episodes, episodes, '720p');
    await service.waitIdle();
    expect(service.queueRunning.value, isFalse);
    await service.resumeMany(service.jobs.map((j) => j.id));
    await service.waitIdle();
    expect(
      service.jobs.every((j) => j.state == ShortplayCacheState.complete),
      isTrue,
    );
    expect(reader.opened, 3);
  });
  test('重启发现部分文件丢失时标记重新缓存，不能暗中从零续传', () async {
    reader.block = Completer();
    await service.enqueue(series, episodes, [episodes.first], '720p');
    await reading();
    final pausing = service.pauseAll();
    reader.block!.complete();
    reader.block = null;
    await pausing;
    await service.shutdown();
    final part = dir.listSync().whereType<File>().singleWhere(
      (f) => f.path.endsWith('.part'),
    );
    await part.delete();
    service = create();
    await service.initialize();
    expect(service.jobs.single.state, ShortplayCacheState.invalid);
    expect(service.jobs.single.message, contains('丢失'));
  });
  test('同剧目录变更和v1不同快照迁移后所有缓存仍可读取', () async {
    await service.enqueue(series, episodes.take(2).toList(), [
      episodes.first,
    ], '720p');
    await service.waitIdle();
    await service.enqueue(series, episodes.skip(1).toList(), [
      episodes.last,
    ], '720p');
    await service.waitIdle();
    final legacy = service.jobs.map((j) => j.toJson()).toList();
    legacy[0]['episodes'] = [
      for (final e in episodes.take(2))
        {'item_id': e.videoId, 'title': e.title},
    ];
    legacy[1]['episodes'] = [
      for (final e in episodes.skip(1))
        {'item_id': e.videoId, 'title': e.title},
    ];
    await service.shutdown();
    service = create();
    await service.initialize();
    expect(service.jobs.length, 2);
    expect(
      service.directoryFor('s')!.episodes.map((e) => e.videoId),
      containsAll(['v0', 'v2']),
    );
    await service.localSource('s', 'v0');
    await service.localSource('s', 'v2');
    await service.shutdown();
    await File(
      '${dir.path}/manifest.json',
    ).writeAsString(jsonEncode({'version': 1, 'jobs': legacy}));
    service = create();
    await service.initialize();
    await service.shutdown();
    service = create();
    await service.initialize();
    expect(service.jobs.length, 2);
    await service.localSource('s', 'v0');
    await service.localSource('s', 'v2');
  });
  test('删除其他集等待停止期间切后台，当前集仍在前台恢复', () async {
    await service.enqueue(series, episodes, [episodes.first], '720p');
    await service.waitIdle();
    final done = service.jobs.single;
    final stopStarted = Completer<void>(), releaseStop = Completer<void>();
    service.bindPlayback(Object(), 's', 'v0', () async {
      stopStarted.complete();
      await releaseStop.future;
    });
    reader.block = Completer();
    reader.offsets.clear();
    await service.enqueue(series, episodes, [episodes.last], '720p');
    await reading();
    final deletion = service.removeMany([done.id]);
    await stopStarted.future;
    final background = service.setForeground(false);
    reader.block!.complete();
    reader.block = null;
    while (service.busy) {
      await Future<void>.delayed(Duration.zero);
    }
    releaseStop.complete();
    await deletion;
    await background;
    expect(service.jobs.single.state, ShortplayCacheState.paused);
    await service.setForeground(true);
    await service.waitIdle();
    expect(service.jobs.single.state, ShortplayCacheState.complete);
  });
}
