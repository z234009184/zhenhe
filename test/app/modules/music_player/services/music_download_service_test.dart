import 'dart:convert';
import 'dart:io';

import 'package:zhenhe/app/modules/music_player/models/track_model.dart';
import 'package:zhenhe/app/modules/music_player/services/music_download_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;
  late GetStorage box;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('music_download_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (methodCall) async {
          if (methodCall.method == 'getApplicationDocumentsDirectory') {
            return tempDir.path;
          }
          return null;
        });

    await GetStorage.init(MusicDownloadService.storageBoxName);
    box = GetStorage(MusicDownloadService.storageBoxName);
  });

  setUp(() async {
    await box.erase();
    for (final entity in tempDir.listSync()) {
      if (entity is File) {
        entity.deleteSync();
      } else if (entity is Directory) {
        entity.deleteSync(recursive: true);
      }
    }
  });

  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  test(
    'restores downloaded records from unified cache after restart',
    () async {
      final musicFile = File('${tempDir.path}/已下载歌曲.mp3')
        ..writeAsBytesSync([1, 2, 3]);
      final track = Track(
        uid: 'uid-1',
        source: 'netease',
        title: '已下载歌曲',
        artist: '测试歌手',
      );

      await box.write(
        MusicDownloadService.downloadedRecordsCacheKey,
        jsonEncode({
          'uid-1': {
            'uid': 'uid-1',
            'filePath': musicFile.path,
            'track': track.toJson(),
          },
        }),
      );

      final service = MusicDownloadService(storage: box);
      service.onInit();
      await service.cacheRestoreFuture;

      expect(service.downloadedRecords.length, 1);
      expect(service.downloadedRecords['uid-1']?.filePath, musicFile.path);
      expect(service.downloadedRecords['uid-1']?.track?.title, '已下载歌曲');
    },
  );

  test('批量恢复只发布完整记录集合，保留缺失文件过滤和下载时间', () async {
    final records = <String, dynamic>{};
    for (var index = 0; index < 80; index++) {
      final file = File('${tempDir.path}/$index.mp3');
      await file.writeAsBytes([1, 2]);
      records['$index'] = {
        'uid': '$index',
        'filePath': file.path,
        'downloadedAt': index,
      };
    }
    records['missing'] = {
      'uid': 'missing',
      'filePath': '${tempDir.path}/missing.mp3',
    };
    await box.write(
      MusicDownloadService.downloadedRecordsCacheKey,
      jsonEncode(records),
    );
    final service = MusicDownloadService(storage: box);
    final counts = <int>[];
    final subscription = service.downloadedRecords.listen(
      (records) => counts.add(records.length),
    );
    service.onInit();
    await service.cacheRestoreFuture;
    expect(service.downloadedItems, hasLength(80));
    expect(service.downloadedItems.first.uid, '79');
    expect(counts.where((count) => count > 0).toList(), [80]);
    expect(service.downloadedTracks, hasLength(80));
    await subscription.cancel();
  });

  test(
    'restores visible downloaded entries even when only legacy file paths exist',
    () async {
      final musicFile = File('${tempDir.path}/孤立缓存.mp3')
        ..writeAsBytesSync([4, 5, 6]);

      await box.write('downloaded_tracks', {'uid-legacy': musicFile.path});

      final service = MusicDownloadService(storage: box);
      service.onInit();
      await service.cacheRestoreFuture;

      expect(service.downloadedRecords.length, 1);
      final record = service.downloadedRecords['uid-legacy'];
      expect(record, isNotNull);
      expect(record?.fileName, '孤立缓存.mp3');
      expect(record?.displayTitle, '孤立缓存');
    },
  );

  test('默认目录扫描失败不隐藏已验证的自选目录记录', () async {
    final file = File('${tempDir.path}/custom.mp3');
    await file.writeAsBytes([1, 2]);
    await box.write(
      MusicDownloadService.downloadedRecordsCacheKey,
      jsonEncode({
        'custom': {'uid': 'custom', 'filePath': file.path, 'downloadedAt': 1},
      }),
    );
    final service = MusicDownloadService(
      storage: box,
      documentsDirectoryResolver: () async =>
          throw const FileSystemException('目录不可用'),
    );
    service.onInit();
    await service.cacheRestoreFuture;
    expect(service.downloadedRecords['custom']?.filePath, file.path);
  });

  test('旧路径恢复异常时不以部分扫描结果覆盖原缓存', () async {
    final file = File('${tempDir.path}/valid.mp3');
    await file.writeAsBytes([1]);
    final original = jsonEncode({
      'valid': {'uid': 'valid', 'filePath': file.path},
      'relocate': {
        'uid': 'relocate',
        'filePath': '/old-container/Music/song.mp3',
      },
    });
    await box.write(MusicDownloadService.downloadedRecordsCacheKey, original);
    final service = MusicDownloadService(
      storage: box,
      documentsDirectoryResolver: () async =>
          throw const FileSystemException('目录不可用'),
    );
    service.onInit();
    await service.cacheRestoreFuture;
    expect(service.downloadedRecords['valid']?.filePath, file.path);
    expect(
      box.read<String>(MusicDownloadService.downloadedRecordsCacheKey),
      original,
    );
  });

  test(
    'persists a completed download and restores it in a new service',
    () async {
      final downloadDirectory = Directory('${tempDir.path}/Music');
      await box.write('last_picked_directory', downloadDirectory.path);
      final dio = Dio()..httpClientAdapter = _BytesAdapter([1, 2, 3, 4]);
      final track = Track(
        uid: 'uid-downloaded',
        source: 'netease',
        title: '持久化歌曲',
        artist: '测试歌手',
        audioUrl: 'https://example.com/music.m4a?token=test',
      );

      final service = MusicDownloadService(storage: box, dio: dio);
      service.onInit();
      await service.cacheRestoreFuture;
      await service.startDownload(track);

      final restoredService = MusicDownloadService(storage: box);
      restoredService.onInit();
      await restoredService.cacheRestoreFuture;

      final restored = restoredService.downloadedRecords[track.uid];
      expect(restored, isNotNull);
      expect(File(restored!.filePath).existsSync(), isTrue);
      expect(restored.filePath, endsWith('.m4a'));
      expect(restored.track?.title, track.title);
    },
  );

  test(
    'relocates a downloaded file when the app container path changes',
    () async {
      final currentMusicDirectory = Directory('${tempDir.path}/Music')
        ..createSync(recursive: true);
      final currentFile = File('${currentMusicDirectory.path}/容器迁移歌曲.mp3')
        ..writeAsBytesSync([7, 8, 9]);
      final stalePath =
          '/old-app-container/Documents/Music/${currentFile.uri.pathSegments.last}';
      final track = Track(
        uid: 'uid-relocated',
        source: 'netease',
        title: '容器迁移歌曲',
        artist: '测试歌手',
      );
      await box.write(
        MusicDownloadService.downloadedRecordsCacheKey,
        jsonEncode({
          track.uid: {
            'uid': track.uid,
            'filePath': stalePath,
            'track': track.toJson(),
            'downloadedAt': 123,
          },
        }),
      );

      final service = MusicDownloadService(
        storage: box,
        documentsDirectoryResolver: () async => tempDir,
      );
      service.onInit();
      await service.cacheRestoreFuture;

      expect(service.downloadedRecords[track.uid]?.filePath, currentFile.path);

      final persisted =
          jsonDecode(
                box.read<String>(
                  MusicDownloadService.downloadedRecordsCacheKey,
                )!,
              )
              as Map<String, dynamic>;
      expect(persisted[track.uid]['filePath'], currentFile.path);
    },
  );

  test('recovers an orphaned mp3 from the default Music directory', () async {
    final musicDirectory = Directory('${tempDir.path}/Music')
      ..createSync(recursive: true);
    final orphanedFile = File('${musicDirectory.path}/仍在文件中的歌曲.mp3')
      ..writeAsBytesSync([10, 11, 12]);

    final service = MusicDownloadService(
      storage: box,
      documentsDirectoryResolver: () async => tempDir,
    );
    service.onInit();
    await service.cacheRestoreFuture;

    expect(service.downloadedItems, hasLength(1));
    expect(service.downloadedItems.single.filePath, orphanedFile.path);
    expect(service.downloadedItems.single.displayTitle, '仍在文件中的歌曲');

    final restoredService = MusicDownloadService(
      storage: box,
      documentsDirectoryResolver: () async => tempDir,
    );
    restoredService.onInit();
    await restoredService.cacheRestoreFuture;
    expect(restoredService.downloadedItems.single.filePath, orphanedFile.path);
  });
}

class _BytesAdapter implements HttpClientAdapter {
  _BytesAdapter(this.bytes);

  final List<int> bytes;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromBytes(
      bytes,
      200,
      headers: {
        Headers.contentLengthHeader: [bytes.length.toString()],
      },
    );
  }
}
