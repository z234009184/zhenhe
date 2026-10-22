import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:zhenhe/app/services/reading/reading_online_tts.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    '云泽真实接口返回可解码音频（手动启用）',
    () => HttpOverrides.runWithHttpOverrides(() async {
      final root = await Directory.systemTemp.createTemp('live_online_speech_');
      final client = OnlineSpeechClient();
      try {
        for (final text in ['清晨的风吹过窗前，远处传来轻轻的鸟鸣。', '他翻开书页，继续读起昨天没有读完的故事。']) {
          final bytes = await client.synthesize(text, 1, CancelToken());
          expect(bytes.length, greaterThan(1000));
          if (Platform.isMacOS) {
            final file = await File(
              '${root.path}/sample.mp3',
            ).writeAsBytes(bytes);
            final decoded = await Process.run('/usr/bin/afinfo', [file.path]);
            expect(decoded.exitCode, 0, reason: '系统音频工具应能解析合成结果');
            expect(decoded.stdout.toString(), contains('estimated duration:'));
          }
        }
      } finally {
        client.close();
        await root.delete(recursive: true);
      }
    }, _RealHttpOverrides()),
    skip: !const bool.fromEnvironment('RUN_LIVE_TTS'),
  );

  test('播放时间映射文字位置，预加载和停止后的回调不推进', () async {
    final root = await Directory.systemTemp.createTemp('speech_progress_');
    final player = _TimedPlayer();
    final engine = OnlineReadingTtsEngine(
      client: OnlineSpeechClient(adapter: _Adapter()),
      player: player,
      temporaryDirectory: () async => root,
    );
    final offsets = <int>[];
    try {
      await engine.beginSession('account');
      await engine.prepare('甲乙丙丁');
      expect(offsets, isEmpty);
      final playing = engine.speakWithProgress('甲乙丙丁', offsets.add);
      for (var i = 0; i < 100 && player.report == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      expect(player.report, isNotNull);
      player.report!(const Duration(seconds: 5), const Duration(seconds: 10));
      expect(offsets, [2]);
      await engine.stop();
      await playing;
      player.report!(const Duration(seconds: 8), const Duration(seconds: 10));
      expect(offsets, [2]);
    } finally {
      await engine.dispose();
      await root.delete(recursive: true);
    }
  });

  test('云泽请求隔离凭据并验证 MP3', () async {
    final adapter = _Adapter();
    final client = OnlineSpeechClient(adapter: adapter);
    final bytes = await client.synthesize('测试正文', 1.25, CancelToken());
    expect(bytes, [0xff, 0xfb, 0x90, 0x00]);
    final request = adapter.requests.single;
    expect(request.uri.path, '/v1/audio/speech');
    expect(request.data['voice'], 'zh-CN-YunzeNeural');
    expect(request.data['speed'], 1.25);
    expect(
      request.headers.keys.map((key) => key.toLowerCase()),
      isNot(contains('authorization')),
    );
    expect(
      request.headers.keys.map((key) => key.toLowerCase()),
      isNot(contains('cookie')),
    );
    client.close();
  });
  test('临时错误只重试一次，403 不重试，伪音频被拒绝', () async {
    for (final status in [503, 429, 403, 200]) {
      final adapter = _Adapter(status: status, invalid: status == 200);
      final client = OnlineSpeechClient(
        adapter: adapter,
        retryDelay: Duration.zero,
      );
      await expectLater(
        client.synthesize('测试', 1, CancelToken()),
        throwsStateError,
      );
      expect(adapter.requests.length, (status == 503 || status == 429) ? 2 : 1);
      client.close();
    }
  });
  test('预合成去重、串行，停止清理文件且旧结果不能播放', () async {
    final root = await Directory.systemTemp.createTemp('online_speech_');
    final adapter = _Adapter();
    final player = _Player();
    final engine = OnlineReadingTtsEngine(
      client: OnlineSpeechClient(adapter: adapter),
      player: player,
      temporaryDirectory: () async => root,
    );
    await engine.beginSession('account-a');
    await engine.configure(1, {});
    await Future.wait([engine.prepare('第一段'), engine.prepare('第一段')]);
    expect(adapter.requests.length, 1);
    await engine.speak('第一段');
    expect(player.files, hasLength(1));
    expect(await File(player.files.single).exists(), isTrue);
    await engine.release('第一段');
    expect(await File(player.files.single).exists(), isFalse);
    adapter.gate = Completer<void>();
    final pending = engine.prepare('第二段');
    final assertion = expectLater(pending, throwsA(anything));
    final queued = engine.prepare('第三段');
    final queuedAssertion = expectLater(queued, throwsA(anything));
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(adapter.requests.length, 2);
    final stopped = engine.stop();
    adapter.gate!.complete();
    await stopped;
    await assertion;
    await queuedAssertion;
    expect(adapter.requests.length, 2);
    expect(await root.list(recursive: true).where((f) => f is File).length, 0);
    expect(player.files, hasLength(1));
    await engine.dispose();
    await root.delete(recursive: true);
  });
}

class _Adapter implements HttpClientAdapter {
  _Adapter({this.status = 200, this.invalid = false});
  final int status;
  final bool invalid;
  final requests = <RequestOptions>[];
  Completer<void>? gate;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    await gate?.future;
    return ResponseBody.fromBytes(
      invalid ? [123, 125] : [0xff, 0xfb, 0x90, 0x00],
      status,
      headers: {
        'content-type': ['audio/mpeg'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _Player implements ReadingSpeechAudioPlayer {
  final files = <String>[];
  @override
  Future<void> playFile(String path) async => files.add(path);
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

class _RealHttpOverrides extends HttpOverrides {}

class _TimedPlayer extends _Player implements ReadingSpeechProgressPlayer {
  void Function(Duration, Duration)? report;
  final done = Completer<void>();
  @override
  Future<void> playFileWithProgress(
    String path,
    void Function(Duration, Duration) onProgress,
  ) {
    report = onProgress;
    return done.future;
  }

  @override
  Future<void> stop() async {
    if (report != null && !done.isCompleted) done.complete();
  }
}
