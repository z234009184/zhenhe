import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_prewarm_service.dart';

class Bridge implements ShortplayPrewarm {
  final changes = StreamController<ShortplayNetwork>.broadcast(sync: true);
  final calls = <String>[], cancelled = <String>[];
  Completer<bool>? gate;
  @override
  Stream<ShortplayNetwork> get networks => changes.stream;
  @override
  Future<bool> warm({
    required String requestId,
    required String url,
    required String keyHex,
    required String mode,
  }) async {
    calls.add('$requestId:$mode');
    return gate == null ? true : await gate!.future;
  }

  @override
  Future<void> cancel(String id) async {
    cancelled.add(id);
  }

  @override
  Future<Map<String, int>> resourceStats() async => {};
}

const episodes = [
  ShortplayEpisode(seriesId: 's', videoId: 'a', index: 0, title: 'a'),
  ShortplayEpisode(seriesId: 's', videoId: 'b', index: 1, title: 'b'),
  ShortplayEpisode(seriesId: 's', videoId: 'c', index: 2, title: 'c'),
  ShortplayEpisode(seriesId: 's', videoId: 'd', index: 3, title: 'd'),
];
Future<void> settle() async {
  for (var i = 0; i < 15; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late Bridge bridge;
  late ShortplayPrewarmService service;
  late List<String> parsed;
  DateTime now = DateTime(2026);
  setUp(() {
    bridge = Bridge();
    parsed = [];
    service = ShortplayPrewarmService(
      native: bridge,
      now: () => now,
      resolve: (episode, cancel) async {
        parsed.add(episode.videoId);
        return ShortplayMediaSource(
          url: Uri.parse('https://example.com/${episode.videoId}'),
          keyHex: '0' * 32,
          codec: 'h264',
          definition: '720p',
        );
      },
    );
    service.start();
  });
  tearDown(() async {
    await service.close();
    await bridge.changes.close();
  });
  void update({
    int current = 0,
    bool active = true,
    bool mobile = false,
    Set<String> cached = const {},
  }) => service.update(
    episodes: episodes,
    index: current,
    active: active,
    mobileAllowed: mobile,
    isCached: (e) => cached.contains(e.videoId),
  );
  test('默认未知或蜂窝不解析；Wi-Fi顺序下一集数据、下下集头部', () async {
    update();
    await settle();
    expect(parsed, isEmpty);
    bridge.changes.add(ShortplayNetwork.cellular);
    await settle();
    expect(parsed, isEmpty);
    bridge.changes.add(ShortplayNetwork.wifi);
    await settle();
    expect(parsed, ['b', 'c']);
    expect(bridge.calls.map((e) => e.split(':').last), ['data', 'header']);
    expect(service.readyCount, 2);
  });
  test('完成预热使用同一隔离地址，清晰度不匹配不能命中', () async {
    bridge.changes.add(ShortplayNetwork.wifi);
    update();
    await settle();
    expect(service.take(episodes[1], definition: '1080p'), isNull);
    final source = service.take(episodes[1]);
    expect(source!.url.fragment, startsWith('danbo-prewarm-'));
    expect(source.url.path, '/b');
    expect(service.hits, 1);
  });
  test('预热未完成直接复用解析原地址，不等待；迟到结果不能回写', () async {
    bridge.gate = Completer();
    bridge.changes.add(ShortplayNetwork.wifi);
    update();
    await settle();
    final source = service.take(episodes[1]);
    expect(source!.url.fragment, isEmpty);
    expect(bridge.cancelled, hasLength(1));
    update(current: 1, active: false);
    bridge.gate!.complete(true);
    await settle();
    expect(service.take(episodes[1]), isNull);
  });
  test('缓冲/切集取消且新任务不与旧原生预热并发', () async {
    bridge.gate = Completer();
    bridge.changes.add(ShortplayNetwork.wifi);
    update();
    await settle();
    update(current: 1, active: false);
    update(current: 1);
    await settle();
    expect(bridge.calls, hasLength(1));
    expect(bridge.cancelled, isNotEmpty);
    bridge.gate!.complete(false);
    bridge.gate = null;
    await settle();
    expect(parsed, contains('c'));
  });
  test('移动网络显式允许只预热下一集，关闭即取消并清空', () async {
    bridge.changes.add(ShortplayNetwork.cellular);
    update(mobile: true);
    await settle();
    expect(parsed, ['b']);
    update();
    await settle();
    expect(service.readyCount, 0);
  });
  test('后台/退出/内存告警清空；失效来源与过期不命中', () async {
    bridge.changes.add(ShortplayNetwork.wifi);
    update();
    await settle();
    now = now.add(const Duration(minutes: 4));
    expect(service.take(episodes[1]), isNull);
    update(current: 1);
    await settle();
    await service.clear();
    expect(service.readyCount, 0);
    expect(service.take(episodes[2]), isNull);
  });
  test('本地已缓存跳过；末集不创建任务', () async {
    bridge.changes.add(ShortplayNetwork.wifi);
    update(cached: {'b'});
    await settle();
    expect(parsed, ['c']);
    await service.clear();
    update(current: 3);
    await settle();
    expect(parsed, ['c']);
  });
  test('切到下一集将原下下集头部升级为数据，来源数仍最多2', () async {
    bridge.changes.add(ShortplayNetwork.wifi);
    update();
    await settle();
    service.take(episodes[1]);
    update(current: 1);
    await settle();
    expect(parsed, ['b', 'c', 'd']);
    expect(bridge.calls.map((e) => e.split(':').last), [
      'data',
      'header',
      'seed',
      'header',
    ]);
    expect(service.readyCount, 2);
  });
  test('头部升级进行中切集只用原地址，避免与原生预热所有者冲突', () async {
    bridge.changes.add(ShortplayNetwork.wifi);
    update();
    await settle();
    service.take(episodes[1]);
    bridge.gate = Completer();
    update(current: 1);
    await settle();
    expect(bridge.calls.last, endsWith(':seed'));
    expect(service.take(episodes[2])!.url.fragment, isEmpty);
    bridge.gate!.complete(false);
    await settle();
  });
  test('Wi-Fi转移动网络需抢占下下集头部任务', () async {
    bridge.changes.add(ShortplayNetwork.wifi);
    update(mobile: true);
    await settle();
    bridge.gate = Completer();
    service.take(episodes[1]);
    update(current: 1, mobile: true);
    await settle();
    final before = bridge.cancelled.length;
    bridge.changes.add(ShortplayNetwork.cellular);
    await settle();
    expect(bridge.cancelled.length, greaterThan(before));
    bridge.gate!.complete(false);
    bridge.gate = null;
    await settle();
    expect(service.readyCount, lessThanOrEqualTo(1));
  });
  test('签名或解析不响应取消时，退出不等待且迟到解析不启动原生', () async {
    await service.close();
    final pending = Completer<ShortplayMediaSource>();
    CancelToken? token;
    service = ShortplayPrewarmService(
      native: bridge,
      resolve: (episode, cancel) {
        token = cancel;
        return pending.future;
      },
    );
    service.start();
    bridge.changes.add(ShortplayNetwork.wifi);
    update();
    await settle();
    await service.close().timeout(const Duration(seconds: 1));
    expect(token!.isCancelled, true);
    pending.complete(
      ShortplayMediaSource(
        url: Uri.parse('https://example.com/late'),
        keyHex: '0' * 32,
        codec: 'h264',
      ),
    );
    await settle();
    expect(bridge.calls, isEmpty);
    expect(service.readyCount, 0);
  });
  for (final reason in ['暂停', '缓冲']) {
    test('$reason抢占后同一集恢复可以再次预热，旧任务结束前不并发', () async {
      bridge.gate = Completer();
      bridge.changes.add(ShortplayNetwork.wifi);
      update();
      await settle();
      final first = bridge.gate!;
      update(active: false);
      update();
      await settle();
      expect(bridge.calls, hasLength(1));
      first.complete(false);
      bridge.gate = null;
      await settle();
      expect(bridge.calls.where((e) => e.endsWith(':data')), hasLength(2));
      expect(
        service.take(episodes[1])!.url.fragment,
        startsWith('danbo-prewarm-'),
      );
    });
  }
  test('解析阶段被抢占后同集恢复重新解析，旧响应无效', () async {
    await service.close();
    final late = Completer<ShortplayMediaSource>();
    var count = 0;
    final source = ShortplayMediaSource(
      url: Uri.parse('https://example.com/valid'),
      keyHex: '0' * 32,
      codec: 'h264',
      definition: '720p',
    );
    service = ShortplayPrewarmService(
      native: bridge,
      resolve: (e, c) {
        count++;
        return count == 1 ? late.future : Future.value(source);
      },
    );
    service.start();
    bridge.changes.add(ShortplayNetwork.wifi);
    update();
    await settle();
    update(active: false);
    update();
    await settle();
    expect(count, 3);
    expect(bridge.calls, hasLength(2));
    late.complete(source);
    await settle();
    expect(bridge.calls, hasLength(2));
  });
}
