import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/data/shortplay/shortplay_playback_record.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_player_route_controller.dart';
import 'package:zhenhe/app/modules/shortplay/models/shortplay_player_layout.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_episode_panel.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_episode_pager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  testWidgets('离线选集面板及滑动页面不创建网络海报', (tester) async {
    final series = ShortplaySeries(
      id: 's',
      title: '离线剧',
      cover: Uri.parse('https://example.com/offline-cover.jpg'),
    );
    final route = ShortplayPlayerRouteController(
      series: series,
      request: ShortplayPlayerRequest(series: series, offlineOnly: true),
    );
    route.selectedSeries.value = series;
    route.episodes.assignAll(
      List.generate(
        2,
        (i) => ShortplayEpisode(
          seriesId: 's',
          videoId: 'v$i',
          index: i,
          title: '第${i + 1}集',
        ),
      ),
    );
    route.selectedEpisode.value = route.episodes.first;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ShortplayEpisodePanel(
            controller: route,
            landscape: false,
            onClose: () {},
            onSelect: (i) async {},
          ),
        ),
      ),
    );
    expect(
      find.byWidgetPredicate((w) => w is Image && w.image is NetworkImage),
      findsNothing,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ShortplayEpisodePager(
            controller: route,
            layout: ShortplayPlayerLayout.calculate(
              size: const Size(800, 600),
              aspectRatio: 9 / 16,
              panelProgress: 0,
            ),
            enabled: true,
            video: const SizedBox(),
            overlay: const SizedBox(),
            metadata: const SizedBox(),
            onTap: () {},
            onBoundary: (s) {},
          ),
        ),
      ),
    );
    await tester.drag(find.byType(PageView), const Offset(0, -250));
    await tester.pump();
    expect(
      find.byWidgetPredicate((w) => w is Image && w.image is NetworkImage),
      findsNothing,
    );
    await tester.pumpWidget(const SizedBox());
    await route.close();
  });
}
