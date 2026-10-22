import 'dart:async';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/data/shortplay/shortplay_playback_record.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_history_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import '../shortplay_storage_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ShortplayStorageFixture f;
  late ShortplayHistoryController c;
  setUp(() async {
    f = ShortplayStorageFixture();
    await f.open();
    await f.library.saveProgress(
      f.library.beginWatching('s'),
      const ShortplayPlaybackRecord(
        series: ShortplaySeries(id: 's', title: '剧'),
        episodeId: 'v',
        episodeIndex: 0,
        episodeCount: 2,
        positionMs: 10000,
        durationMs: 68000,
        updatedAtMs: 1,
      ),
    );
  });
  tearDown(() async {
    c.onClose();
    await f.close();
  });
  test('隐私解锁前不展示记录，身份变更后的旧解锁结果不能授权新身份', () async {
    final first = Completer<bool>(), second = Completer<bool>();
    var count = 0, denied = 0;
    c = ShortplayHistoryController(
      library: f.library,
      unlock: () => count++ == 0 ? first.future : second.future,
      onDenied: () => denied++,
    );
    c.onInit();
    final unlocking = c.authorize();
    expect(c.records, isEmpty);
    f.user = 'new';
    f.library.refreshIdentity();
    first.complete(true);
    await Future<void>.delayed(Duration.zero);
    expect(c.locked, true);
    expect(c.records, isEmpty);
    second.complete(false);
    await unlocking;
    expect(denied, 1);
    expect(c.records, isEmpty);
  });
  test('记录删除与清空立即刷新，历史开关不删除旧记录', () async {
    c = ShortplayHistoryController(
      library: f.library,
      unlock: () async => true,
      onDenied: () {},
    );
    c.onInit();
    await c.authorize();
    expect(c.records.length, 1);
    f.enabled = false;
    f.library.refreshIdentity();
    expect(c.records.length, 1);
    await c.delete('s');
    expect(c.records, isEmpty);
    f.enabled = true;
    f.library.refreshIdentity();
    await f.library.saveProgress(
      f.library.beginWatching('s'),
      const ShortplayPlaybackRecord(
        series: ShortplaySeries(id: 's', title: '剧'),
        episodeId: 'v',
        episodeIndex: 0,
        episodeCount: 2,
        positionMs: 12000,
        durationMs: 68000,
        updatedAtMs: 2,
      ),
    );
    expect(c.records.length, 1);
    await c.clear();
    expect(c.records, isEmpty);
  });
  test('解锁异常仍隐藏记录并可重试，不抛出未处理异步错误', () async {
    var attempts = 0;
    c = ShortplayHistoryController(
      library: f.library,
      unlock: () async {
        if (attempts++ == 0) throw StateError('路由不可用');
        return true;
      },
      onDenied: () {},
    );
    c.onInit();
    await c.authorize();
    expect(c.locked, true);
    expect(c.error, isNotEmpty);
    expect(c.records, isEmpty);
    await c.authorize();
    expect(c.locked, false);
    expect(c.records.length, 1);
  });
}
