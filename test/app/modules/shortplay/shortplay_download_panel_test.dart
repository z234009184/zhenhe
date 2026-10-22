import 'dart:io';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_cache_service.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_download_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../services/shortplay/shortplay_cache_service_test.dart' show Reader;

void main() {
  testWidgets('单集/多集/整剧选择保留真实序号，已完成同档位不可重复选择', (tester) async {
    late Directory dir;
    late ShortplayCacheService cache;
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('shortplay_selection_');
      cache = ShortplayCacheService(
        directory: dir,
        reader: Reader(),
        resolve: (e, d, c) async => ShortplayMediaSource(
          url: Uri.parse('https://example.com/video'),
          keyHex: '0' * 32,
          codec: 'h264',
          definition: d,
        ),
      );
      await cache.initialize();
    });
    const series = ShortplaySeries(id: 's', title: '测试剧');
    final episodes = List.generate(
      35,
      (i) => ShortplayEpisode(
        seriesId: 's',
        videoId: 'v$i',
        index: i,
        title: '集$i',
      ),
    );
    cache.jobs.add(
      ShortplayCacheJob(
        series: series,
        directory: episodes,
        episode: episodes.first,
        definition: '720p',
      )..state = ShortplayCacheState.complete,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ShortplayDownloadPanel(
            series: series,
            episodes: episodes,
            currentIndex: 2,
            definitions: const ['720p', '540p'],
            definition: '720p',
            cache: cache,
            onClose: () {},
          ),
        ),
      ),
    );
    expect(find.text('缓存选集'), findsOneWidget);
    expect(find.text('缓存 1 集'), findsOneWidget);
    await tester.tap(find.text('整剧'));
    await tester.pump();
    expect(find.text('缓存 34 集'), findsOneWidget);
    await tester.tap(find.text('清空'));
    await tester.pump();
    expect(find.text('缓存 0 集'), findsOneWidget);
    await tester.tap(find.text('本集'));
    await tester.pump();
    expect(find.text('缓存 1 集'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      await cache.shutdown();
      await dir.delete(recursive: true);
    });
  });
}
