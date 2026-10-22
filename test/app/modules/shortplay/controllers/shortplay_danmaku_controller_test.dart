import 'dart:async';
import 'package:zhenhe/app/data/shortplay/shortplay_danmaku.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_danmaku_controller.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class DanmakuRequest {
  DanmakuRequest(this.episodeId, this.startOffsetMs, this.cursor, this.cancel);
  final String episodeId;
  final int startOffsetMs;
  final String? cursor;
  final CancelToken cancel;
  final result = Completer<ShortplayDanmakuPage>();
}

ShortplayDanmakuPage page(
  int start,
  int end, {
  String text = '评论',
  bool more = true,
}) => ShortplayDanmakuPage(
  startOffsetMs: start,
  endOffsetMs: end,
  cursor: 'cursor-$end',
  hasMore: more,
  comments: [
    ShortplayDanmakuComment(id: '$start', text: text, offsetMs: start + 1000),
  ],
);
void main() {
  late List<DanmakuRequest> requests;
  late ShortplayDanmakuController c;
  setUp(() {
    requests = [];
    c = ShortplayDanmakuController(
      fetch:
          ({
            required episodeId,
            required durationMs,
            required startOffsetMs,
            cursor,
            required cancelToken,
          }) {
            final r = DanmakuRequest(
              episodeId,
              startOffsetMs,
              cursor,
              cancelToken,
            );
            requests.add(r);
            return r.result.future;
          },
    );
  });
  tearDown(() => c.close());
  Future<void> update(String id, int position, {bool active = true}) =>
      c.update(
        episodeId: id,
        positionMs: position,
        durationMs: 68000,
        active: active,
      );
  test('暂停后小幅跨段拖拽，旧请求完成后仍补取最新目标段', () async {
    final first = update('v1', 29000);
    await update('v1', 31000);
    requests.single.result.complete(page(0, 30000));
    await first;
    expect(requests.length, 2);
    expect(requests.last.startOffsetMs, 30000);
    requests.last.result.complete(page(30001, 60000));
    await Future<void>.delayed(Duration.zero);
    expect(c.comments.map((x) => x.offsetMs), [1000, 31001]);
  });
  test('无游标尾页只覆盖请求区间，倒拖未缓存前段仍发送请求', () async {
    final first = update('v1', 55000);
    requests.single.result.complete(page(30000, 60000));
    await first;
    final tail = update('v1', 59000);
    requests.last.result.complete(
      const ShortplayDanmakuPage(
        comments: [
          ShortplayDanmakuComment(id: 'end', text: '尾段', offsetMs: 65000),
        ],
        cursor: '',
        hasMore: false,
        startOffsetMs: 0,
        endOffsetMs: 0,
      ),
    );
    await tail;
    await Future<void>.delayed(Duration.zero);
    final count = requests.length;
    final back = update('v1', 10000);
    expect(requests.length, count + 1);
    expect(requests.last.startOffsetMs, 0);
    requests.last.result.complete(page(0, 30000));
    await back;
    expect(c.comments.any((comment) => comment.offsetMs == 1000), true);
  });
  test('分段边界续播取回前六秒窗口，真实29秒评论在31秒仍可显示', () async {
    final first = update('v1', 31000);
    expect(requests.single.startOffsetMs, 0);
    requests.single.result.complete(
      const ShortplayDanmakuPage(
        comments: [
          ShortplayDanmakuComment(id: 'prior', text: '上一段', offsetMs: 29000),
        ],
        cursor: 'next',
        hasMore: true,
        startOffsetMs: 0,
        endOffsetMs: 30000,
      ),
    );
    await first;
    expect(requests.last.startOffsetMs, 30000);
    requests.last.result.complete(page(30001, 60000));
    await Future<void>.delayed(Duration.zero);
    expect(c.comments.map((x) => x.offsetMs), [29000, 31001]);
  });
  test('预取下一真实分段，续播只取显示窗口附近而不下载所有前段', () async {
    final first = update('v1', 0);
    requests[0].result.complete(page(0, 30000));
    await first;
    await update('v1', 14000);
    expect(requests.length, 1);
    final next = update('v1', 16000);
    expect(requests.last.startOffsetMs, 30000);
    expect(requests.last.cursor, 'cursor-30000');
    requests.last.result.complete(page(30001, 60000));
    await next;
    expect(c.comments.map((x) => x.offsetMs), [1000, 31001]);
    final seek = update('v1', 65000);
    expect(requests.last.startOffsetMs, 60000);
    requests.last.result.complete(page(60000, 90000, more: false));
    await seek;
    await update('v1', 66000);
    expect(requests.length, 3);
  });
  test('切集与关闭开关取消请求，忽略不响应取消的迟到结果', () async {
    final old = update('old', 0), r = requests.single;
    final next = update('new', 0);
    expect(r.cancel.isCancelled, true);
    requests.last.result.complete(page(0, 30000, text: '新集'));
    await next;
    r.result.complete(page(0, 30000, text: '旧集'));
    await old;
    expect(c.comments.single.text, '新集');
    final loading = update('new', 16000), late = requests.last;
    await c.setEnabled(false);
    expect(late.cancel.isCancelled, true);
    late.result.complete(page(30001, 60000));
    await loading;
    expect(c.comments.single.text, '新集');
    expect(c.loading.value, false);
    await update('new', 20000);
    expect(requests.length, 3);
  });
  test('拖拽时取消原分段；旧finally不能清掉新请求loading，后台或退出无回写', () async {
    final old = update('v1', 0), r = requests.single;
    final seek = update('v1', 65000);
    expect(r.cancel.isCancelled, true);
    expect(requests.last.startOffsetMs, 30000);
    r.result.complete(page(0, 30000));
    await old;
    expect(c.loading.value, true);
    requests.last.result.complete(page(30000, 60000));
    await seek;
    expect(requests.last.startOffsetMs, 60000);
    requests.last.result.complete(page(60000, 90000, more: false));
    await Future<void>.delayed(Duration.zero);
    expect(c.comments.map((comment) => comment.offsetMs), [31000, 61000]);
    final back = update('v1', 0), late = requests.last;
    await update('v1', 0, active: false);
    expect(late.cancel.isCancelled, true);
    c.close();
    late.result.complete(page(0, 30000));
    await back;
    expect(c.loading.value, false);
  });
  test('接口失败不每帧重试，显式重试能恢复；不前进游标失败而非无限取同页', () async {
    final first = update('v1', 0);
    requests.single.result.completeError(Exception('network'));
    await first;
    expect(c.message.value, isNotEmpty);
    await update('v1', 1000);
    expect(requests.length, 1);
    final retry = c.retry();
    requests.last.result.complete(page(0, 30000));
    await retry;
    expect(c.message.value, isEmpty);
    expect(c.comments, isNotEmpty);
    final next = update('v1', 16000);
    requests.last.result.complete(page(0, 30000));
    await next;
    expect(c.message.value, isNotEmpty);
    await update('v1', 17000);
    expect(requests.length, 3);
  });
}
