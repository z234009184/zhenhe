import 'dart:async';
import 'dart:isolate';

import 'package:dio/dio.dart';
import 'reading_rule_parser.dart';

/// 每次解析有独立 isolate；超时、取消和失败均释放 isolate 与端口。
Future<Map<String, dynamic>> parseReadingPage(
  Map<String, dynamic> request,
  CancelToken token, {
  Duration timeout = const Duration(seconds: 5),
}) async {
  if (token.isCancelled) throw token.cancelError!;
  final port = ReceivePort();
  Isolate? isolate;
  StreamSubscription<dynamic>? listener;
  Timer? timer;
  final done = Completer<Map<String, dynamic>>();
  try {
    listener = port.listen((message) {
      if (done.isCompleted) return;
      if (message is Map && message['result'] is Map) {
        done.complete(Map<String, dynamic>.from(message['result'] as Map));
      } else if (message is Map && message['error'] is String) {
        done.completeError(ReadingRuleException(message['error'] as String));
      } else {
        done.completeError(const ReadingRuleException('书源解析失败或规则不支持'));
      }
    });
    timer = Timer(timeout, () {
      if (!done.isCompleted) {
        done.completeError(const ReadingRuleException('书源解析超时'));
      }
    });
    unawaited(
      token.whenCancel.then((error) {
        if (!done.isCompleted) done.completeError(error);
      }),
    );
    // 先注册结果监听，再启动计算，避免快速任务的完成信号丢失。
    final spawn = Isolate.spawn(_parse, [
      port.sendPort,
      request,
    ], onError: port.sendPort);
    unawaited(
      spawn.then(
        (worker) {
          isolate = worker;
          if (done.isCompleted) worker.kill(priority: Isolate.immediate);
        },
        onError: (Object error, StackTrace stack) {
          if (!done.isCompleted) {
            done.completeError(const ReadingRuleException('无法启动阅读解析'));
          }
        },
      ),
    );
    return await done.future;
  } finally {
    timer?.cancel();
    isolate?.kill(priority: Isolate.immediate);
    await listener?.cancel();
    port.close();
  }
}

void _parse(List<Object> args) {
  final send = args[0] as SendPort;
  final request = args[1] as Map<String, dynamic>;
  try {
    final parser = ReadingRuleParser(
      book: Map<String, Object?>.from(request['book'] as Map? ?? const {}),
      chapter: Map<String, Object?>.from(
        request['chapter'] as Map? ?? const {},
      ),
      page: request['page'] as int? ?? 1,
      baseUrl: request['baseUrl'] as String? ?? '',
    );
    final body = request['body'] as String;
    final fields = Map<String, dynamic>.from(request['fields'] as Map);
    final listRule = request['list'] as String?;
    final items = listRule == null
        ? <Object>[body]
        : parser.elements(body, listRule);
    final rows = items
        .map(
          (item) => fields.map(
            (key, rule) =>
                MapEntry(key, parser.text(item, rule as String? ?? '')),
          ),
        )
        .toList();
    if (request['plainContent'] == true && rows.isNotEmpty) {
      var value = rows.first['content'] ?? '';
      if ((fields['content'] as String? ?? '')
          .split('##')
          .first
          .endsWith('@html')) {
        value = parser.text(value, 'text');
      }
      final replacement = request['replace'] as String? ?? '';
      if (replacement.isNotEmpty) {
        // 转义由主线程的 DOM-free 数据变换完成，随后只执行静态清理。
        value = parser.text(
          value
              .replaceAll('&', '&amp;')
              .replaceAll('<', '&lt;')
              .replaceAll('>', '&gt;')
              .replaceAll('\n', '<br>'),
          'text$replacement',
        );
      }
      rows.first['content'] = value;
    }
    final next = parser.text(body, request['next'] as String? ?? '');
    send.send({
      'result': {'rows': rows, 'next': next},
    });
  } on ReadingRuleException catch (error) {
    send.send({'error': error.message});
  } catch (_) {
    send.send({'error': true});
  }
}
