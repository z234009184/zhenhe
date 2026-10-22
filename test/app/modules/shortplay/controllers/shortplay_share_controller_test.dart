import 'dart:async';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/data/shortplay/shortplay_playback_record.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_share_controller.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api.dart';
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class ShareApi implements ShortplayShareApi {
  final requests =
      <
        ({
          String text,
          CancelToken cancel,
          Completer<ShortplayShareInfo> result,
        })
      >[];
  bool disposed = false;
  @override
  Future<ShortplayShareInfo> fetchShareInfo(
    String text, {
    required CancelToken cancelToken,
  }) {
    final result = Completer<ShortplayShareInfo>();
    requests.add((text: text, cancel: cancelToken, result: result));
    return result.future;
  }

  @override
  void dispose() => disposed = true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ShareApi api;
  late ShortplayShareController c;
  late List<ShortplayPlayerRequest> opened;
  bool current = true;
  Future<void> start() => c.start(
    isCurrent: () => current,
    openPlayer: (request) async => opened.add(request),
  );
  Future<void> tick() => Future<void>.delayed(Duration.zero);
  setUp(() {
    current = true;
    api = ShareApi();
    opened = [];
    c = ShortplayShareController(
      api: api,
      readClipboard: () async => '《口令剧名》https://example.invalid/share',
    );
  });
  tearDown(() => c.onClose());

  test('自动读取一次，成功以精确作品身份和首集0秒跳转', () async {
    final task = start();
    await tick();
    expect(c.input.text, contains('《口令剧名》'));
    expect(c.busy, isTrue);
    api.requests.single.result.complete(
      const ShortplayShareInfo(videoId: '7679367796244892696', title: '服务端剧名'),
    );
    await task;
    expect(opened.single.series.id, '7679367796244892696');
    expect(opened.single.series.title, '服务端剧名');
    expect(opened.single.episodeIndex, 0);
    expect(opened.single.initialPositionMs, 0);
    expect(c.busy, isFalse);
    await start();
    expect(api.requests.length, 1);
    expect(opened.length, 1);
  });

  test('剧名缺失时从文案兜底，纯链接使用分享短剧', () async {
    final task = start();
    await tick();
    api.requests.single.result.complete(
      const ShortplayShareInfo(videoId: '123'),
    );
    await task;
    expect(opened.single.series.title, '口令剧名');
    c.input.text = 'https://example.invalid/share';
    final next = c.recognize();
    api.requests.last.result.complete(
      const ShortplayShareInfo(videoId: '456', title: ' '),
    );
    await next;
    expect(opened.last.series.title, '分享短剧');
  });

  test('失败保留输入，可修改后重试', () async {
    final task = start();
    await tick();
    api.requests.single.result.completeError(
      const ShortplayApiException('分享识别：接口鉴权失败'),
    );
    await task;
    expect(c.error, contains('鉴权失败'));
    expect(c.input.text, contains('口令剧名'));
    expect(c.busy, isFalse);
    c.input.text = '新口令';
    final retry = c.recognize();
    api.requests.last.result.complete(const ShortplayShareInfo(videoId: '456'));
    await retry;
    expect(opened.single.series.id, '456');
    expect(c.error, isEmpty);
    c.clear();
    expect(c.input.text, isEmpty);
    await c.recognize();
    expect(api.requests.length, 2);
    expect(c.error, isNotEmpty);
  });

  test('连续粘贴、提交和清空不会打断有效请求', () async {
    final task = start();
    await tick();
    await c.pasteAndRecognize();
    await c.recognize();
    c.clear();
    expect(c.input.text, isNotEmpty);
    expect(api.requests.length, 1);
    api.requests.single.result.complete(
      const ShortplayShareInfo(videoId: '123'),
    );
    await task;
    expect(opened.length, 1);
  });

  for (final clipboard in [null, '  ']) {
    test('剪贴板无文字不发请求：$clipboard', () async {
      c.onClose();
      c = ShortplayShareController(
        api: api,
        readClipboard: () async => clipboard,
      );
      await start();
      expect(api.requests, isEmpty);
      expect(c.error, contains('剪贴板暂无文字'));
      expect(c.busy, isFalse);
    });
  }

  test('剪贴板读取被拒绝后仍可手动输入', () async {
    c.onClose();
    c = ShortplayShareController(
      api: api,
      readClipboard: () async => throw StateError('拒绝'),
    );
    await start();
    expect(c.error, contains('长按输入框粘贴'));
    c.input.text = '手动输入';
    final task = c.recognize();
    api.requests.single.result.complete(
      const ShortplayShareInfo(videoId: '123'),
    );
    await task;
    expect(opened.length, 1);
  });

  test('开始返回但Controller尚存活时，迟到响应不跳转', () async {
    final task = start();
    await tick();
    current = false;
    api.requests.single.result.complete(
      const ShortplayShareInfo(videoId: '123'),
    );
    await task;
    expect(opened, isEmpty);
    expect(c.busy, isFalse);
  });

  test('读取剪贴板期间退出不再请求网络', () async {
    final clipboard = Completer<String?>();
    c.onClose();
    c = ShortplayShareController(
      api: api,
      readClipboard: () => clipboard.future,
    );
    final task = start();
    c.cancel();
    clipboard.complete('迟到文案');
    await task;
    expect(api.requests, isEmpty);
    expect(opened, isEmpty);
  });

  test('退后台取消请求，恢复前台不重复识别', () async {
    final task = start();
    await tick();
    c.didChangeAppLifecycleState(AppLifecycleState.paused);
    expect(api.requests.single.cancel.isCancelled, isTrue);
    api.requests.single.result.complete(
      const ShortplayShareInfo(videoId: '123'),
    );
    await task;
    c.didChangeAppLifecycleState(AppLifecycleState.resumed);
    expect(opened, isEmpty);
    expect(api.requests.length, 1);
    expect(c.input.text, isNotEmpty);
  });

  test('关闭后取消请求并释放客户端，迟到完成无回写', () async {
    final task = start();
    await tick();
    c.onClose();
    expect(api.disposed, isTrue);
    expect(api.requests.single.cancel.isCancelled, isTrue);
    api.requests.single.result.complete(
      const ShortplayShareInfo(videoId: '123'),
    );
    await task;
    expect(opened, isEmpty);
  });

  test('接口替身的无效身份也不能打开播放器', () async {
    final task = start();
    await tick();
    api.requests.single.result.complete(const ShortplayShareInfo(videoId: '0'));
    await task;
    expect(opened, isEmpty);
    expect(c.error, isNotEmpty);
  });
}
