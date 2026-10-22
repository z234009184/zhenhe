import 'dart:async';

import 'package:zhenhe/app/services/playback/playback_resume_card_service.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_resume_card_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class Bridge implements ShortplayResumeCardBridge {
  final events = StreamController<void>.broadcast(sync: true);
  final prepared = <Map<String, Object?>>[];
  String? pending;
  int shown = 0;
  Completer<void>? blocker;
  @override
  Stream<void> get clicks => events.stream;
  @override
  Future<bool> available() async => true;
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<bool> prepare(Map<String, Object?> payload) async {
    prepared.add(payload);
    await blocker?.future;
    return true;
  }

  @override
  Future<bool> show(Map<String, Object?> payload) async {
    shown++;
    return true;
  }

  @override
  Future<void> dismiss() async {}
  @override
  Future<void> invalidate() async {
    pending = null;
  }

  @override
  Future<String?> takePendingClick() async {
    final result = pending;
    pending = null;
    return result;
  }

  void click(String token) {
    pending = token;
    events.add(null);
  }
}

class _FailableStore extends MemoryResumeCardIndexStore {
  bool failWrites = false;
  @override
  Future<bool> write(Map<String, dynamic> entry) async =>
      failWrites ? false : super.write(entry);
}

class _DelayedClearStore extends MemoryResumeCardIndexStore {
  Completer<void>? gate;
  @override
  Future<void> clear() async {
    await gate?.future;
    await super.clear();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Bridge bridge;
  late PlaybackResumeCardService service;
  late _FailableStore store;
  var identity = 'guest', exists = true, sequence = 0;
  final changed = 0.obs;
  ResumeCardSource source(String kind) => ResumeCardSource(
    kind: kind,
    identity: () => identity,
    enabled: () => exists,
    revision: changed,
    resolve: (entry) => exists && entry['partition'] == identity
        ? ResumeCardTarget(kind: kind, contentId: 'movie', record: kind)
        : null,
  );
  ResumeCardSnapshot snapshot(String kind) => ResumeCardSnapshot(
    kind: kind,
    contentId: 'movie',
    partition: identity,
    recordRevision: 10,
    payload: {'title': '真实电影', 'episodeNumber': 1, 'subtitle': '正片 · 已看 5:20'},
    isValid: () => exists,
  );
  setUp(() async {
    bridge = Bridge();
    store = _FailableStore();
    identity = 'guest';
    exists = true;
    sequence = 0;
    service = PlaybackResumeCardService(
      bridge: bridge,
      store: store,
      sources: [source('video'), source('shortplay')],
      navigate: (_, __) async {},
      tokenFactory: () => 'token_${++sequence}',
    );
    await service.initialize();
    service.setNavigationReady();
  });
  tearDown(() async {
    await service.close();
    await bridge.events.close();
  });
  test('普通影视与短剧共用一个入口且新所有者使旧token失效', () async {
    final video = Object(), short = Object();
    var resumed = 0;
    service.attach(video, kind: 'video', resume: (_) async => resumed++);
    await service.update(video, snapshot('video'));
    service.attach(short, kind: 'shortplay', resume: (_) async => resumed++);
    await service.update(short, snapshot('shortplay'));
    bridge.click('token_1');
    await service.flush();
    expect(resumed, 0);
    bridge.click('token_2');
    await service.flush();
    expect(resumed, 1);
  });
  test('前台只准备且后台show幂等，保留真实条目副标题', () async {
    final owner = Object();
    service.attach(owner, kind: 'video', resume: (_) async {});
    await service.update(owner, snapshot('video'));
    expect(bridge.prepared.single['subtitle'], '正片 · 已看 5:20');
    await service.show(owner);
    expect(bridge.shown, 0);
    service.didChangeAppLifecycleState(AppLifecycleState.paused);
    await service.show(owner);
    await service.show(owner);
    expect(bridge.shown, 1);
  });
  test('记录失效与身份变化立即取消旧入口', () async {
    final owner = Object();
    var resumed = 0;
    service.attach(owner, kind: 'video', resume: (_) async => resumed++);
    await service.update(owner, snapshot('video'));
    identity = 'other';
    changed.value++;
    bridge.click('token_1');
    await service.flush();
    expect(resumed, 0);
    expect(store.read(), isNull);
  });
  test('迟到准备在退出后不能复活', () async {
    final owner = Object();
    service.attach(owner, kind: 'video', resume: (_) async {});
    bridge.blocker = Completer<void>();
    final pending = service.update(owner, snapshot('video'));
    while (bridge.prepared.isEmpty) {
      await Future<void>.delayed(Duration.zero);
    }
    final detached = service.detach(owner);
    bridge.blocker!.complete();
    await pending;
    await detached;
    service.didChangeAppLifecycleState(AppLifecycleState.paused);
    await service.show(owner);
    expect(bridge.shown, 0);
  });
  test('磁盘写入失败不得创建原生卡片', () async {
    final owner = Object();
    store.failWrites = true;
    service.attach(owner, kind: 'video', resume: (_) async {});
    await service.update(owner, snapshot('video'));
    expect(bridge.prepared, isEmpty);
  });
  test('迁移落盘失败仅关闭卡片能力，不阻断应用初始化', () async {
    await service.close();
    final broken = _FailableStore()..failWrites = true;
    final entry = <String, dynamic>{
      'token': 'legacy_token',
      'seriesId': 'movie',
      'partition': identity,
      'expiresAtMs': DateTime.now()
          .add(const Duration(hours: 1))
          .millisecondsSinceEpoch,
    };
    service = PlaybackResumeCardService(
      bridge: bridge,
      store: broken,
      sources: [
        ResumeCardSource(
          kind: 'video',
          identity: () => identity,
          enabled: () => true,
          revision: changed,
          legacyIndex: () => entry,
          resolve: (_) => const ResumeCardTarget(
            kind: 'video',
            contentId: 'movie',
            record: 'video',
          ),
        ),
      ],
      navigate: (_, __) async {},
    );
    await expectLater(service.initialize(), completes);
    final owner = Object();
    service.attach(owner, kind: 'video', resume: (_) async {});
    await service.update(owner, snapshot('video'));
    expect(bridge.prepared, isEmpty);
    expect(service.notice.value, isNotEmpty);
  });
  test('显式失效后即使磁盘清理尚未完成也不能消费旧token', () async {
    await service.close();
    final delayed = _DelayedClearStore();
    var resumed = 0;
    service = PlaybackResumeCardService(
      bridge: bridge,
      store: delayed,
      sources: [source('video')],
      navigate: (_, __) async => resumed++,
      tokenFactory: () => 'blocked_token',
    );
    await service.initialize();
    service.setNavigationReady();
    final owner = Object();
    service.attach(owner, kind: 'video', resume: (_) async => resumed++);
    await service.update(owner, snapshot('video'));
    delayed.gate = Completer<void>();
    final clearing = service.invalidate();
    bridge.click('blocked_token');
    await Future<void>.delayed(Duration.zero);
    delayed.gate!.complete();
    await clearing;
    await service.flush();
    expect(resumed, 0);
  });
  test('冷启动后新的播放选择立即撤销落盘旧目标，不等待首帧', () async {
    final owner = Object();
    service.attach(owner, kind: 'video', resume: (_) async {});
    await service.update(owner, snapshot('video'));
    await service.close();
    var navigated = 0;
    service = PlaybackResumeCardService(
      bridge: bridge,
      store: store,
      sources: [source('video')],
      navigate: (_, __) async => navigated++,
    );
    await service.initialize();
    service.setNavigationReady();
    service.attach(Object(), kind: 'video', resume: (_) async => navigated++);
    bridge.click('token_1');
    await service.flush();
    expect(navigated, 0);
    expect(store.read(), isNull);
  });
}
