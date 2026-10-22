import 'dart:async';
import 'dart:io';

import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/modules/download_page/controllers/download_page_controller.dart';
import 'package:zhenhe/app/utils/downloader/download_manager.dart';
import 'package:zhenhe/app/utils/downloader/m3u8_downloader.dart';
import 'package:zhenhe/app_session.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';

import '../../../helpers/get_storage_test_cleanup.dart';

class ControlledHlsDownloader extends M3U8Downloader {
  final runs = <String, Completer<void>>{};
  final started = <String>[];

  @override
  Future<void> startDownload(DownloadTask task) {
    started.add(task.id);
    final result = Completer<void>();
    runs[task.id] = result;
    return result.future;
  }

  void complete(String id, {int missing = 0, bool failed = false}) {
    if (failed) {
      onIncomplete?.call(id, '缺失过多，已保留文件');
    } else {
      onComplete?.call(id, missing);
    }
    runs.remove(id)?.complete();
  }

  @override
  Future<void> pauseDownload(String taskId) async {
    runs.remove(taskId)?.complete();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory directory;
  late GetStorage storage;
  late DownloadManager manager;
  late ControlledHlsDownloader downloader;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('zhenhe_hls_manager_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => directory.path);
    await GetStorage.init('HlsManagerTest');
    storage = GetStorage('HlsManagerTest');
  });

  setUp(() async {
    await storage.erase();
    app = AppSession()..downloadBox = storage;
    downloader = ControlledHlsDownloader();
    manager = DownloadManager(m3u8Downloader: downloader);
    manager.onInit();
    // 等待管理器既有的 500ms 启动加载完成，避免与测试任务相互覆盖。
    await Future<void>.delayed(const Duration(milliseconds: 550));
  });

  tearDown(() async {
    for (final id in manager.activeDownloads.keys.toList()) {
      await manager.pauseDownload(id);
    }
    manager.onClose();
    downloader.onClose();
    await storage.erase();
  });

  tearDownAll(() async {
    await finishGetStorageWrites(storage, directory, 'HlsManagerTest');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await directory.delete(recursive: true);
  });

  DownloadTask task(String id) => DownloadTask(
    id: id,
    movieEntity: MovieDetailEntity(),
    episodeIndex: 0,
    videoUrl: 'https://example.com/$id.m3u8',
    fileName: '$id.m3u8',
    filePath: '${directory.path}/$id/index.m3u8',
    fileSize: 0,
    downloadedSize: 0,
    status: DownloadStatus.notStarted,
    progress: 0,
    createTime: DateTime(2026),
    isM3U8: true,
  );

  Future<void> drainMicrotasks() => Future<void>.delayed(Duration.zero);

  for (final failed in [false, true]) {
    test('${failed ? '缺片超限失败' : '少量缺片完成'}后释放名额启动下一任务', () async {
      manager.downloadTasks.addAll(['a', 'b', 'c', 'd', 'e'].map(task));
      final a = manager.startDownload('a');
      final b = manager.startDownload('b');
      final c = manager.startDownload('c');
      await drainMicrotasks();
      await manager.startDownload('d');
      await manager.startDownload('e');
      expect(downloader.started, ['a', 'b', 'c']);
      downloader.complete('a', missing: 1, failed: failed);
      await a;
      await drainMicrotasks();
      expect(downloader.started, ['a', 'b', 'c', 'd']);
      expect(manager.activeDownloads.length, 3);
      final saved = manager.getDownloadTask('a')!;
      expect(
        saved.status,
        failed ? DownloadStatus.failed : DownloadStatus.completed,
      );
      if (!failed) {
        expect(saved.missingSegmentCount, 1);
        expect(saved.progress, 1);
        final stored = (storage.read<List>('download_tasks')!).first as Map;
        expect(stored['missingSegmentCount'], 1);
      }
      // 重复或过期完成回调不能再次释放名额。
      downloader.onComplete?.call('a', 1);
      await drainMicrotasks();
      expect(downloader.started, ['a', 'b', 'c', 'd']);
      downloader.complete('b');
      await b;
      await drainMicrotasks();
      expect(downloader.started.last, 'e');
      downloader.complete('c');
      await c;
    });
  }

  test('快速重复暂停只释放一个名额', () async {
    manager.downloadTasks.addAll(['a', 'b', 'c', 'd', 'e'].map(task));
    final first = manager.startDownload('a');
    final second = manager.startDownload('b');
    final third = manager.startDownload('c');
    await drainMicrotasks();
    await Future.wait([manager.pauseDownload('a'), manager.pauseDownload('a')]);
    await first;
    final fourth = manager.startDownload('d');
    await drainMicrotasks();
    await manager.startDownload('e');
    expect(manager.activeDownloads.length, 3);
    expect(manager.getDownloadTask('e')!.status, DownloadStatus.waiting);
    downloader.complete('b');
    await second;
    await drainMicrotasks();
    downloader.complete('c');
    downloader.complete('d');
    await Future.wait([third, fourth]);
  });

  test('缺片任务可播放且进入待处理分组，补下载清除警告', () async {
    manager.downloadTasks.add(
      task(
        'a',
      ).copyWith(status: DownloadStatus.completed, missingSegmentCount: 1),
    );
    final controller = DownloadPageController(downloadManager: manager);
    final group = DownloadWorkGroup(key: 'a', tasks: manager.downloadTasks);
    expect(group.completedCount, 1);
    expect(group.hasResumableTasks, isTrue);
    expect(controller.needsAttention(manager.downloadTasks.single), isTrue);
    final repair = controller.repairDownload(manager.downloadTasks.single);
    await drainMicrotasks();
    expect(downloader.started, ['a']);
    expect(manager.getDownloadTask('a')!.status, DownloadStatus.downloading);
    downloader.complete('a');
    await repair;
    expect(manager.getDownloadTask('a')!.missingSegmentCount, 0);
    expect(manager.getDownloadTask('a')!.status, DownloadStatus.completed);
    expect(controller.needsAttention(manager.downloadTasks.single), isFalse);
  });
}
