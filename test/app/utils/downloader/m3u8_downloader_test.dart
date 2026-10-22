import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/utils/downloader/download_manager.dart';
import 'package:zhenhe/app/utils/downloader/m3u8_downloader.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:encrypt/encrypt.dart' as crypto;

class HlsAdapter implements HttpClientAdapter {
  final failures = <int>{};
  final calls = <String, int>{};
  int count = 20;
  bool keyFailure = false;
  bool encrypted = false;
  String? overridePlaylist;
  Future<void> Function(String)? beforeResponse;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    calls.update(path, (value) => value + 1, ifAbsent: () => 1);
    await beforeResponse?.call(path);
    if (path == '/index.m3u8') {
      return ResponseBody.fromString(
        overridePlaylist ??
            '#EXTM3U\n#EXT-X-TARGETDURATION:10\n${encrypted ? '#EXT-X-KEY:METHOD=AES-128,URI="key"\n' : ''}${List.generate(count, (i) => '#EXTINF:10,\n$i.ts').join('\n')}\n#EXT-X-ENDLIST',
        200,
      );
    }
    if (path == '/key') {
      return ResponseBody.fromBytes(List.filled(16, 0), keyFailure ? 403 : 200);
    }
    final index = int.parse(path.substring(1).split('.').first);
    final plain = [0x47, index, 1, 2];
    final bytes = encrypted
        ? crypto.Encrypter(
                crypto.AES(crypto.Key(Uint8List(16)), mode: crypto.AESMode.cbc),
              )
              .encryptBytes(
                plain,
                iv: crypto.IV.fromBase16(
                  index.toRadixString(16).padLeft(32, '0'),
                ),
              )
              .bytes
        : plain;
    return ResponseBody.fromBytes(bytes, failures.contains(index) ? 503 : 200);
  }

  @override
  void close({bool force = false}) {}
}

DownloadTask makeTask(Directory directory, {int missing = 0}) => DownloadTask(
  id: 'test',
  movieEntity: MovieDetailEntity(),
  episodeIndex: 0,
  videoUrl: 'https://example.com/index.m3u8',
  fileName: 'index.m3u8',
  filePath: '${directory.path}/index.m3u8',
  fileSize: 0,
  downloadedSize: 0,
  status: DownloadStatus.downloading,
  progress: 0,
  createTime: DateTime(2026),
  isM3U8: true,
  missingSegmentCount: missing,
);

void main() {
  late Directory directory;
  late HlsAdapter adapter;
  late M3U8Downloader downloader;
  late List<int> completions;
  late List<String> errors;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('zhenhe_hls_test_');
    adapter = HlsAdapter();
    downloader = M3U8Downloader(
      dio: Dio()..httpClientAdapter = adapter,
      directoryResolver: (_) async => directory,
      urlResolver: (url, _) async => url,
      retryDelay: Duration.zero,
    );
    completions = [];
    errors = [];
    downloader.onComplete = (_, missing) => completions.add(missing);
    downloader.onError = (_, message) => errors.add(message);
    downloader.onIncomplete = (_, message) => errors.add(message);
  });

  tearDown(() async {
    await downloader.cancelDownload('test');
    downloader.onClose();
    await directory.delete(recursive: true);
  });

  test('中间切片三次失败后仍下载后面的切片并部分完成', () async {
    adapter.failures.add(1);
    await downloader.startDownload(makeTask(directory));
    expect(completions, [1]);
    expect(errors, isEmpty);
    expect(adapter.calls['/1.ts'], 3);
    expect(adapter.calls['/19.ts'], 1);
    final index = await File('${directory.path}/index.m3u8').readAsString();
    expect(index, contains('0.ts\n#EXT-X-DISCONTINUITY\n#EXTINF:10.0,\n2.ts'));
    expect(await File('${directory.path}/1.ts').exists(), isFalse);
    expect(
      directory.listSync().where((f) => f.path.endsWith('.part')),
      isEmpty,
    );
  });

  test('重建下载器后补下载仅请求缺片并刷新旧播放列表', () async {
    adapter.failures.add(1);
    await downloader.startDownload(makeTask(directory));
    adapter.failures.clear();
    adapter.calls.clear();
    downloader.onClose();
    downloader = M3U8Downloader(
      dio: Dio()..httpClientAdapter = adapter,
      directoryResolver: (_) async => directory,
      urlResolver: (url, _) async => url,
      retryDelay: Duration.zero,
    )..onComplete = (_, missing) => completions.add(missing);
    await downloader.resumeDownload(makeTask(directory, missing: 1));
    expect(completions, [1, 0]);
    expect(adapter.calls.keys.where((p) => p.endsWith('.ts')), ['/1.ts']);
    expect(
      await File('${directory.path}/index.m3u8').readAsString(),
      contains('1.ts\n'),
    );
  });

  test('已有全部非空切片但缺少播放列表仍生成播放列表', () async {
    for (var i = 0; i < 20; i++) {
      await File('${directory.path}/$i.ts').writeAsBytes([1, 2]);
    }
    await downloader.startDownload(makeTask(directory));
    expect(completions, [0]);
    expect(adapter.calls.keys.where((p) => p.endsWith('.ts')), isEmpty);
    expect(await File('${directory.path}/index.m3u8').exists(), isTrue);
  });

  test('空文件和上次残留的临时切片必须重新下载', () async {
    await File('${directory.path}/0.ts').writeAsBytes([]);
    await File('${directory.path}/1.ts.part').writeAsBytes([1]);
    await downloader.startDownload(makeTask(directory));
    expect(completions, [0]);
    expect(adapter.calls['/0.ts'], 1);
    expect(adapter.calls['/1.ts'], 1);
    expect(await File('${directory.path}/1.ts.part').exists(), isFalse);
  });

  test('缺失超限保留成功文件且不生成完成播放列表', () async {
    adapter.failures.addAll([0, 1]);
    await downloader.startDownload(makeTask(directory));
    expect(completions, isEmpty);
    expect(errors.single, contains('缺失 2/20'));
    expect(await File('${directory.path}/19.ts').exists(), isTrue);
    expect(await File('${directory.path}/index.m3u8').exists(), isFalse);
  });

  test('AES切片使用各自序列号IV解密，缺片后仍可正常补齐', () async {
    adapter.encrypted = true;
    adapter.failures.add(1);
    await downloader.startDownload(makeTask(directory));
    expect(completions, [1]);
    expect(await File('${directory.path}/2.ts').readAsBytes(), [0x47, 2, 1, 2]);
    adapter.failures.clear();
    await downloader.resumeDownload(makeTask(directory));
    expect(completions, [1, 0]);
    expect(await File('${directory.path}/1.ts').readAsBytes(), [0x47, 1, 1, 2]);
  });

  test('全部失败不标记完成，加密密钥失败不落盘密文', () async {
    adapter.encrypted = true;
    adapter.keyFailure = true;
    await downloader.startDownload(makeTask(directory));
    expect(completions, isEmpty);
    expect(errors, hasLength(1));
    expect(directory.listSync(), isEmpty);
    expect(adapter.calls.keys.where((p) => p.endsWith('.ts')), isEmpty);
  });

  test('暂停等待中的请求不回报失败或完成，恢复不与旧任务同时写入', () async {
    final entered = Completer<void>();
    final release = Completer<void>();
    adapter.beforeResponse = (path) async {
      if (path == '/1.ts') {
        if (!entered.isCompleted) entered.complete();
        await release.future;
      }
    };
    final running = downloader.startDownload(makeTask(directory));
    await entered.future;
    final paused = downloader.pauseDownload('test');
    release.complete();
    await paused;
    await running;
    expect(completions, isEmpty);
    expect(errors, isEmpty);
    expect(await File('${directory.path}/1.ts').exists(), isFalse);
    adapter.beforeResponse = null;
    await downloader.resumeDownload(makeTask(directory));
    expect(completions, [0]);
    expect(adapter.calls['/0.ts'], 1);
  });

  test('重复开始复用同一任务，目录删除等待取消完成', () async {
    final entered = Completer<void>();
    final release = Completer<void>();
    adapter.beforeResponse = (_) async {
      if (!entered.isCompleted) entered.complete();
      await release.future;
    };
    final first = downloader.startDownload(makeTask(directory));
    final second = downloader.startDownload(makeTask(directory));
    expect(identical(first, second), isTrue);
    await entered.future;
    final deleting = downloader.deleteDownload('test');
    release.complete();
    await deleting;
    await first;
    expect(completions, isEmpty);
    expect(errors, isEmpty);
    expect(await directory.exists(), isFalse);
    await directory.create();
  });

  test('任务旧数据默认无缺片，新数据和警告跨序列化保留，补齐可清空错误', () {
    final task = makeTask(directory, missing: 2).copyWith(errorMessage: '旧错误');
    final restored = DownloadTask.fromJson(task.toJson());
    expect(restored.missingSegmentCount, 2);
    expect(restored.missingSegmentsMessage, contains('缺失 2 个片段'));
    final old = task.toJson()..remove('missingSegmentCount');
    expect(DownloadTask.fromJson(old).missingSegmentCount, 0);
    final repaired = restored.copyWith(
      missingSegmentCount: 0,
      clearErrorMessage: true,
    );
    expect(repaired.missingSegmentsMessage, isNull);
    expect(repaired.errorMessage, isNull);
  });
}
