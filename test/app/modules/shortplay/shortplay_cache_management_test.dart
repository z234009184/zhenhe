import 'dart:io';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_cache_service.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_cache_controller.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_cache_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import '../../services/shortplay/shortplay_cache_service_test.dart' show Reader;

class CacheMemory extends ShortplayCacheService {
  CacheMemory()
    : super(
        directory: Directory('/tmp/unused-shortplay-ui'),
        reader: Reader(),
        resolve: (e, d, c) => throw StateError('UI测试不得联网'),
      );
  @override
  Future<void> validateFiles() async {}
  @override
  Future<void> refreshStorage() async {}
  @override
  Future<void> pauseMany(Iterable<String> ids) async {
    for (final j in jobs) {
      if (ids.contains(j.id)) j.state = ShortplayCacheState.paused;
    }
    jobs.refresh();
  }
}

void main() {
  testWidgets('缓存页按剧分组、筛选与批量选中暂停，隐藏项不被误选', (tester) async {
    final service = CacheMemory();
    const series = ShortplaySeries(id: 's', title: '缓存剧');
    final eps = List.generate(
      3,
      (i) => ShortplayEpisode(
        seriesId: 's',
        videoId: 'v$i',
        index: i,
        title: '集$i',
      ),
    );
    for (var i = 0; i < 3; i++) {
      service.jobs.add(
        ShortplayCacheJob(
            series: series,
            directory: eps,
            episode: eps[i],
            definition: '720p',
          )
          ..state = i == 2
              ? ShortplayCacheState.complete
              : ShortplayCacheState.queued,
      );
    }
    final c = Get.put(ShortplayCacheController(service));
    await tester.pumpWidget(const GetMaterialApp(home: ShortplayCacheView()));
    await tester.pumpAndSettle();
    expect(find.text('缓存剧'), findsOneWidget);
    await tester.tap(find.text('进行中'));
    await tester.pumpAndSettle();
    expect(c.visibleJobs.length, 2);
    c.toggleManagement();
    await tester.pumpAndSettle();
    await tester.tap(find.text('全选'));
    await tester.pump();
    expect(c.selected.length, 2);
    await tester.tap(find.text('暂停所选'));
    await tester.pumpAndSettle();
    expect(
      service.jobs.take(2).every((j) => j.state == ShortplayCacheState.paused),
      isTrue,
    );
    expect(service.jobs.last.state, ShortplayCacheState.complete);
    await tester.pumpWidget(const SizedBox());
    Get.reset();
  });
}
