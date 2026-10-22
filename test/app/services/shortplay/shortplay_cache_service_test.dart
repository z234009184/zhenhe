import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_cache_service.dart';

Uint8List movie() {
  List<int> box(String type, List<int> bytes) => [
    ...Uint8List(4)..buffer.asByteData().setUint32(0, bytes.length + 8),
    ...ascii.encode(type),
    ...bytes,
  ];
  return Uint8List.fromList([
    ...box('ftyp', ascii.encode('isom0000')),
    ...box('moov', [0, 0, 0, 0]),
    ...box('mdat', List.generate(200000, (i) => i % 251)),
  ]);
}

class Reader implements ShortplayDownloadReader {
  Uint8List bytes = movie();
  final offsets = <int>[];
  Completer<void>? block;
  int opened = 0, closed = 0;
  @override
  Future<int> open({
    required String requestId,
    required String url,
    required String keyHex,
  }) async {
    opened++;
    return bytes.length;
  }

  @override
  Future<Uint8List> read({
    required String requestId,
    required int offset,
    required int length,
  }) async {
    offsets.add(offset);
    if (offset >= 65536) await block?.future;
    return Uint8List.sublistView(
      bytes,
      offset,
      (offset + length).clamp(0, bytes.length),
    );
  }

  @override
  Future<void> close(String requestId) async {
    closed++;
  }
}

class ClosingReader extends Reader {
  final started = Completer<void>(), release = Completer<void>();
  @override
  Future<void> close(String requestId) async {
    if (!started.isCompleted) started.complete();
    await release.future;
    await super.close(requestId);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late Reader reader;
  late ShortplayCacheService service;
  const series = ShortplaySeries(id: 'series', title: '真实目录');
  const episodes = [
    ShortplayEpisode(
      seriesId: 'series',
      videoId: 'one',
      index: 0,
      title: '第一集',
    ),
    ShortplayEpisode(
      seriesId: 'series',
      videoId: 'two',
      index: 1,
      title: '第二集',
    ),
  ];
  Future<ShortplayMediaSource> resolve(
    ShortplayEpisode e,
    String definition,
    CancelToken token,
  ) async => ShortplayMediaSource(
    url: Uri.parse('https://example.com/private?secret=never-save'),
    keyHex: '0123456789abcdef0123456789abcdef',
    codec: 'h264',
    definition: definition,
  );
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zhenhe_cache_test_');
    reader = Reader();
    service = ShortplayCacheService(
      directory: dir,
      reader: reader,
      resolve: resolve,
    );
    await service.initialize();
  });
  tearDown(() async {
    reader.block?.complete();
    await service.shutdown();
    await dir.delete(recursive: true);
  });
  test('完成经过校验并能离线读取；目录完整且清单没有地址密钥', () async {
    await service.cacheEpisode(series, episodes, episodes.first, '720p');
    await service.waitIdle();
    final job = service.jobs.single;
    expect(job.state, ShortplayCacheState.complete);
    expect(job.bytes, reader.bytes.length);
    final source = await service.localSource('series', 'one');
    expect(source.isLocal, isTrue);
    expect(await File.fromUri(source.url).readAsBytes(), reader.bytes);
    expect(service.directoryFor('series')!.episodes.length, 2);
    final manifest = await File('${dir.path}/manifest.json').readAsString();
    expect(manifest, isNot(contains('never-save')));
    expect(manifest, isNot(contains('0123456789abcdef')));
    expect(reader.opened, reader.closed);
  });
  test('暂停等待当前块返回，重启从实际字节继续而非重新下载', () async {
    reader.block = Completer();
    await service.cacheEpisode(series, episodes, episodes.first, '720p');
    while (!reader.offsets.any((n) => n >= 65536)) {
      await Future<void>.delayed(Duration.zero);
    }
    final pausing = service.pause(service.jobs.single.id);
    reader.block!.complete();
    reader.block = null;
    await pausing;
    final partial = service.jobs.single.bytes;
    expect(partial, greaterThan(0));
    expect(partial, lessThan(reader.bytes.length));
    await service.shutdown();
    service = ShortplayCacheService(
      directory: dir,
      reader: reader,
      resolve: resolve,
    );
    await service.initialize();
    expect(service.jobs.single.state, ShortplayCacheState.paused);
    final before = reader.offsets.length;
    await service.resume(service.jobs.single.id);
    await service.waitIdle();
    expect(reader.offsets.skip(before), contains(partial));
    expect(service.jobs.single.state, ShortplayCacheState.complete);
  });
  test('后台暂停，前台继续；取消等待清理并删除部分文件', () async {
    reader.block = Completer();
    await service.cacheEpisode(series, episodes, episodes.first, '720p');
    while (!reader.offsets.any((n) => n >= 65536)) {
      await Future<void>.delayed(Duration.zero);
    }
    final background = service.setForeground(false);
    reader.block!.complete();
    reader.block = null;
    await background;
    expect(service.jobs.single.state, ShortplayCacheState.paused);
    await service.setForeground(true);
    await service.waitIdle();
    expect(service.jobs.single.state, ShortplayCacheState.complete);
    await service.remove(service.jobs.single.id);
    expect(service.jobs, isEmpty);
    expect(
      dir
          .listSync()
          .whereType<File>()
          .map((e) => e.path)
          .any((p) => p.endsWith('.mp4') || p.endsWith('.part')),
      isFalse,
    );
  });
  test('损坏文件不可播放，显示需重新缓存', () async {
    await service.cacheEpisode(series, episodes, episodes.first, '720p');
    await service.waitIdle();
    final source = await service.localSource('series', 'one');
    final data = await File.fromUri(source.url).readAsBytes();
    data[data.length - 1] ^= 1;
    await File.fromUri(source.url).writeAsBytes(data);
    await expectLater(
      service.localSource('series', 'one'),
      throwsA(isA<ShortplayCacheException>()),
    );
    expect(service.jobs.single.state, ShortplayCacheState.invalid);
  });
  test('无效 MP4 不标记完成', () async {
    reader.bytes = Uint8List.fromList(List.filled(1000, 7));
    await service.cacheEpisode(series, episodes, episodes.first, '720p');
    await service.waitIdle();
    expect(service.jobs.single.state, ShortplayCacheState.failed);
    expect(dir.listSync().any((p) => p.path.endsWith('.mp4')), isFalse);
  });
  test('取消正在读取的任务等待清理，迟到数据不提交且部分文件删除', () async {
    reader.block = Completer();
    await service.cacheEpisode(series, episodes, episodes.first, '720p');
    while (!reader.offsets.any((n) => n >= 65536)) {
      await Future<void>.delayed(Duration.zero);
    }
    final removing = service.remove(service.jobs.single.id);
    reader.block!.complete();
    reader.block = null;
    await removing;
    await service.waitIdle();
    expect(service.jobs, isEmpty);
    expect(reader.opened, reader.closed);
    expect(
      dir.listSync().any(
        (p) => p.path.endsWith('.part') || p.path.endsWith('.mp4'),
      ),
      isFalse,
    );
  });
  test('删除正在播放的缓存先停止；停止失败时保留文件', () async {
    await service.cacheEpisode(series, episodes, episodes.first, '720p');
    await service.waitIdle();
    final source = await service.localSource('series', 'one'), owner = Object();
    service.bindPlayback(owner, 'series', 'one', () async {
      throw StateError('停止失败');
    });
    await expectLater(
      service.remove(service.jobs.single.id),
      throwsA(isA<ShortplayCacheException>()),
    );
    expect(await File.fromUri(source.url).exists(), isTrue);
    var stopped = false;
    service.bindPlayback(owner, 'series', 'one', () async {
      expect(await File.fromUri(source.url).exists(), isTrue);
      stopped = true;
    });
    await service.remove(service.jobs.single.id);
    expect(stopped, isTrue);
    expect(await File.fromUri(source.url).exists(), isFalse);
  });
  test('部分文件非头部损坏时，重启继续不能标记完成', () async {
    reader.block = Completer();
    await service.cacheEpisode(series, episodes, episodes.first, '720p');
    while (!reader.offsets.any((n) => n >= 65536)) {
      await Future<void>.delayed(Duration.zero);
    }
    final pausing = service.pause(service.jobs.single.id);
    reader.block!.complete();
    reader.block = null;
    await pausing;
    final part = dir.listSync().whereType<File>().singleWhere(
      (f) => f.path.endsWith('.part'),
    );
    final bytes = await part.readAsBytes();
    bytes[50000] ^= 1;
    await part.writeAsBytes(bytes, flush: true);
    await service.shutdown();
    service = ShortplayCacheService(
      directory: dir,
      reader: reader,
      resolve: resolve,
    );
    await service.initialize();
    await service.resume(service.jobs.single.id);
    await service.waitIdle();
    expect(service.jobs.single.state, ShortplayCacheState.invalid);
    await service.restartInvalid(service.jobs.single.id);
    await service.waitIdle();
    expect(service.jobs.single.state, ShortplayCacheState.complete);
  });
  test('完成文件清理过程中切后台，不退回暂停也不重新下载', () async {
    await service.shutdown();
    final closing = ClosingReader();
    reader = closing;
    service = ShortplayCacheService(
      directory: dir,
      reader: reader,
      resolve: resolve,
    );
    await service.initialize();
    await service.cacheEpisode(series, episodes, episodes.first, '720p');
    await closing.started.future;
    final background = service.setForeground(false);
    closing.release.complete();
    await background;
    final reads = reader.offsets.length;
    await service.setForeground(true);
    await service.waitIdle();
    expect(service.jobs.single.state, ShortplayCacheState.complete);
    expect(reader.offsets.length, reads);
  });
}
