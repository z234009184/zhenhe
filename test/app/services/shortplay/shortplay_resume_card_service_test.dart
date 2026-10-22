import 'dart:async';

import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/data/shortplay/shortplay_playback_record.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_resume_card_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../modules/shortplay/shortplay_storage_fixture.dart';

class CardBridge implements ShortplayResumeCardBridge {
  final events = StreamController<void>.broadcast(sync: true);
  final prepared = <Map<String, Object?>>[];
  final shown = <Map<String, Object?>>[];
  bool allowed = true;
  String? pending;
  int permissions = 0, dismissed = 0, invalidated = 0;
  Completer<void>? preparing;
  @override
  Stream<void> get clicks => events.stream;
  @override
  Future<bool> available() async => allowed;
  @override
  Future<bool> requestPermission() async {
    permissions++;
    return allowed;
  }

  @override
  Future<bool> prepare(Map<String, Object?> payload) async {
    prepared.add(payload);
    await preparing?.future;
    return allowed;
  }

  @override
  Future<bool> show(Map<String, Object?> payload) async {
    shown.add(payload);
    return allowed;
  }

  @override
  Future<void> dismiss() async => dismissed++;
  @override
  Future<void> invalidate() async {
    invalidated++;
    pending = null;
  }

  @override
  Future<String?> takePendingClick() async {
    final value = pending;
    pending = null;
    return value;
  }

  void click(String token) {
    pending = token;
    events.add(null);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ShortplayStorageFixture fixture;
  late CardBridge bridge;
  late ShortplayResumeCardService service;
  final navigated = <ShortplayPlayerRequest>[];
  var now = DateTime(2026, 10, 16, 12);
  var sequence = 0;
  const series = ShortplaySeries(id: 's', title: '测试短剧');
  ShortplayPlaybackRecord record({int position = 42000, int index = 2}) =>
      ShortplayPlaybackRecord(
        series: series,
        episodeId: 'v$index',
        episodeIndex: index,
        episodeCount: 10,
        positionMs: position,
        durationMs: 68000,
        updatedAtMs: now.millisecondsSinceEpoch,
      );
  setUp(() async {
    fixture = ShortplayStorageFixture();
    await fixture.open();
    bridge = CardBridge();
    navigated.clear();
    sequence = 0;
    now = DateTime(2026, 10, 16, 12);
    service = ShortplayResumeCardService(
      library: fixture.library,
      bridge: bridge,
      now: () => now,
      tokenFactory: () => 'token_${++sequence}',
      navigate: (request, _) async => navigated.add(request),
    );
    await service.initialize();
    service.setNavigationReady();
  });
  tearDown(() async {
    await service.close();
    await bridge.events.close();
    await fixture.close();
  });

  Future<void> prepare(Object owner) async {
    service.attach(owner, resume: (_) async {});
    final session = fixture.library.beginWatching('s');
    await fixture.library.saveProgress(session, record());
    await service.update(owner, session, record());
  }

  test('前台只准备卡片，实际后台才发送且重复后台不重复发送', () async {
    final owner = Object();
    await prepare(owner);
    expect(bridge.prepared.single['episodeNumber'], 3);
    expect(bridge.shown, isEmpty);
    service.didChangeAppLifecycleState(AppLifecycleState.inactive);
    await service.show(owner);
    expect(bridge.shown, isEmpty);
    service.didChangeAppLifecycleState(AppLifecycleState.paused);
    await service.show(owner);
    await service.show(owner);
    expect(bridge.shown.length, 1);
    expect(bridge.shown.single['title'], '测试短剧');
  });

  test('没有有效历史或关闭历史不能发布系统卡片', () async {
    final owner = Object();
    service.attach(owner, resume: (_) async {});
    final session = fixture.library.beginWatching('s');
    await service.update(owner, session, record());
    expect(bridge.prepared, isEmpty);
    fixture.enabled = false;
    fixture.library.refreshIdentity();
    await service.update(owner, session, record());
    expect(bridge.prepared, isEmpty);
  });

  test('退出期间迟到的原生prepare必须被清理且不能在后台显示', () async {
    final owner = Object();
    bridge.preparing = Completer<void>();
    final preparing = prepare(owner);
    while (bridge.prepared.isEmpty) {
      await Future<void>.delayed(Duration.zero);
    }
    final detached = service.detach(owner);
    bridge.preparing!.complete();
    await preparing;
    await detached;
    service.didChangeAppLifecycleState(AppLifecycleState.paused);
    await service.show(owner);
    expect(bridge.invalidated, greaterThan(0));
    expect(bridge.shown, isEmpty);
  });

  test('当前会话热启动复用且连点只继续一次', () async {
    final owner = Object();
    var resumed = 0;
    await prepare(owner);
    service.attach(owner, resume: (_) async => resumed++);
    service.didChangeAppLifecycleState(AppLifecycleState.paused);
    await service.show(owner);
    bridge.click('token_1');
    service.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await service.flush();
    bridge.click('token_1');
    await service.flush();
    expect(resumed, 1);
    expect(navigated, isEmpty);
  });

  test('冷启动等待导航就绪并使用最新记录与离线偏好恢复', () async {
    final session = fixture.library.beginWatching('s');
    await fixture.library.saveProgress(session, record());
    await fixture.library.saveResumeCardIndex(session, {
      'token': 'cold_token',
      'seriesId': 's',
      'recordUpdatedAtMs': now.millisecondsSinceEpoch,
      'expiresAtMs': now.add(const Duration(hours: 8)).millisecondsSinceEpoch,
      'offlineOnly': true,
      'cachedDefinition': '720p',
    });
    await service.close();
    bridge.pending = 'cold_token';
    service = ShortplayResumeCardService(
      library: fixture.library,
      bridge: bridge,
      now: () => now,
      navigate: (request, _) async => navigated.add(request),
    );
    await service.initialize();
    await service.flush();
    expect(navigated, isEmpty);
    service.setNavigationReady();
    await service.flush();
    expect(navigated.single.series.id, 's');
    expect(navigated.single.resumeRecord?.positionMs, 42000);
    expect(navigated.single.offlineOnly, true);
    expect(navigated.single.cachedDefinition, '720p');
  });

  test('切换账号、清除记录或过期后旧token不能导航', () async {
    final owner = Object();
    await prepare(owner);
    fixture.user = 'other-user';
    fixture.library.refreshIdentity();
    bridge.click('token_1');
    await service.flush();
    expect(navigated, isEmpty);
    expect(service.notice.value, isNotEmpty);
    fixture.user = null;
    fixture.library.refreshIdentity();
    await prepare(owner);
    now = now.add(const Duration(hours: 9));
    bridge.click('token_2');
    await service.flush();
    expect(navigated, isEmpty);
  });

  test('权限拒绝不发布卡片也不会每次进度都重新申请', () async {
    final owner = Object();
    bridge.allowed = false;
    await prepare(owner);
    service.didChangeAppLifecycleState(AppLifecycleState.paused);
    await service.show(owner);
    expect(bridge.prepared, isEmpty);
    expect(bridge.shown, isEmpty);
    expect(navigated, isEmpty);
  });

  test('关闭历史后的清理只执行一次，不能因写入revision形成重试循环', () async {
    final owner = Object();
    await prepare(owner);
    fixture.enabled = false;
    fixture.library.refreshIdentity();
    await service.flush();
    final invalidated = bridge.invalidated;
    await fixture.library.addSearch('正常搜索仍可写');
    await service.flush();
    expect(bridge.invalidated, invalidated);
    expect(bridge.prepared.length, 1);
  });

  test('Android未授权时仍先进入一次前台授权请求', () async {
    final owner = Object();
    bridge.allowed = false;
    await prepare(owner);
    expect(bridge.permissions, 1);
    final session = fixture.library.beginWatching('s');
    await service.update(owner, session, record());
    expect(bridge.permissions, 1);
  });

  test('前台重新准备后仍接受上一轮迟到的点击且继续最新进度', () async {
    final owner = Object();
    var resumed = 0;
    await prepare(owner);
    service.attach(owner, resume: (_) async => resumed++);
    service.didChangeAppLifecycleState(AppLifecycleState.paused);
    await service.show(owner);
    service.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await service.flush();
    final session = fixture.library.beginWatching('s');
    await service.update(owner, session, record());
    expect(bridge.prepared.last['token'], 'token_2');
    bridge.click('token_1');
    await service.flush();
    expect(resumed, 1);
  });

  test('前台直接点击后下一次准备必须轮换token避免复用已消费资格', () async {
    final owner = Object();
    await prepare(owner);
    bridge.click('token_1');
    await service.flush();
    final session = fixture.library.beginWatching('s');
    await service.update(owner, session, record());
    expect(bridge.prepared.last['token'], 'token_2');
  });

  test('导航重新被登录或隐私锁占用时保留待处理点击直到解锁', () async {
    final owner = Object();
    var resumed = 0;
    await prepare(owner);
    service.attach(owner, resume: (_) async => resumed++);
    service.setNavigationReady(false);
    bridge.click('token_1');
    await service.flush();
    expect(resumed, 0);
    service.setNavigationReady();
    await service.flush();
    expect(resumed, 1);
  });

  test('冷启动导航等待关闭旧页面期间切换账号应取消旧导航', () async {
    final session = fixture.library.beginWatching('s');
    await fixture.library.saveProgress(session, record());
    await fixture.library.saveResumeCardIndex(session, {
      'token': 'cold_token',
      'seriesId': 's',
      'recordUpdatedAtMs': now.millisecondsSinceEpoch,
      'expiresAtMs': now.add(const Duration(hours: 8)).millisecondsSinceEpoch,
      'offlineOnly': false,
    });
    await service.close();
    final entered = Completer<void>(), closing = Completer<void>();
    bridge.pending = 'cold_token';
    service = ShortplayResumeCardService(
      library: fixture.library,
      bridge: bridge,
      now: () => now,
      navigate: (request, isCurrent) async {
        entered.complete();
        await closing.future;
        if (isCurrent()) navigated.add(request);
      },
    );
    await service.initialize();
    service.setNavigationReady();
    await entered.future;
    fixture.user = 'new-account';
    fixture.library.refreshIdentity();
    closing.complete();
    await service.flush();
    expect(navigated, isEmpty);
  });
  test('旧短剧路由的迟到失效不能清理新路由卡片', () async {
    final oldOwner = Object(), nextOwner = Object();
    var resumed = 0;
    await prepare(oldOwner);
    service.attach(nextOwner, resume: (_) async => resumed++);
    final session = fixture.library.beginWatching('s');
    await service.update(nextOwner, session, record());
    await service.invalidate(owner: oldOwner);
    bridge.click('token_2');
    await service.flush();
    expect(resumed, 1);
  });
}
