import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/modules/short_video/controllers/short_drama_player_controller.dart';
import 'package:zhenhe/app/modules/short_video/views/short_drama_player_widget.dart';
import 'package:zhenhe/app/modules/short_video/views/short_video_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('重新进入短剧时恢复上次页面索引而不是固定显示第 0 页封面', () {
    expect(resolveShortDramaInitialPage(3, 6), 3);
    expect(resolveShortDramaInitialPage(8, 3), 2);
    expect(resolveShortDramaInitialPage(3, 0), 0);
  });

  test('选集按每 30 集分组并覆盖尾组', () {
    final groups = shortDramaEpisodeGroups(65);

    expect(groups, hasLength(3));
    expect(groups[0], [
      0,
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
      25,
      26,
      27,
      28,
      29,
    ]);
    expect(groups[1].first, 30);
    expect(groups[1].last, 59);
    expect(groups[2], [60, 61, 62, 63, 64]);
  });

  testWidgets('短剧播放器齿轮入口打开定时关闭面板', (tester) async {
    final controller = ShortDramaPlayerController();
    addTearDown(controller.sleepTimer.dispose);
    final drama = MovieDetailEntity()
      ..vodName = '测试短剧'
      ..vodBlurb = '测试简介';

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ShortDramaPlayerWidget(drama: drama, controller: controller),
        ),
      ),
    );

    expect(
      find.byKey(const ValueKey('shortDramaPlaybackSettings')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('shortDramaPlaybackSettings')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('播放设置'), findsWidgets);
    expect(find.text('定时关闭'), findsOneWidget);
    expect(find.byKey(const ValueKey('sleepEndOfEpisode')), findsOneWidget);
  });
}
