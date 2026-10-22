import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/modules/download_page/controllers/download_page_controller.dart';
import 'package:zhenhe/app/services/history_service.dart';
import 'package:zhenhe/app/utils/downloader/download_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  DownloadTask task({
    required String id,
    required String name,
    required String year,
    required int episode,
    required DownloadStatus status,
    int sourceId = 1,
  }) {
    final entity = MovieDetailEntity()
      ..vodId = sourceId
      ..vodName = name
      ..vodYear = year
      ..vodPlayUrl = '第1集\$url-1#第2集\$url-2#第3集\$url-3';
    return DownloadTask(
      id: id,
      movieEntity: entity,
      episodeIndex: episode,
      videoUrl: 'https://example.com/$id.m3u8',
      fileName: '$id.m3u8',
      filePath: '/tmp/$id/index.m3u8',
      fileSize: 100,
      downloadedSize: status == DownloadStatus.completed ? 100 : 20,
      status: status,
      progress: status == DownloadStatus.completed ? 1 : 0.2,
      createTime: DateTime.utc(2026, 1, episode + 1),
      isM3U8: true,
    );
  }

  test('groups episodes from different sources by work identity', () {
    final groups = DownloadPageController.groupTasks([
      task(
        id: 'a-1',
        name: '三体',
        year: '2023',
        episode: 0,
        status: DownloadStatus.completed,
      ),
      task(
        id: 'b-2',
        name: '三体',
        year: '2023',
        episode: 1,
        status: DownloadStatus.downloading,
        sourceId: 2,
      ),
      task(
        id: 'c-1',
        name: '三体',
        year: '2024',
        episode: 0,
        status: DownloadStatus.paused,
        sourceId: 3,
      ),
    ], HistoryService().buildContentKey);

    expect(groups, hasLength(2));
    final oldSeason = groups.singleWhere(
      (group) => group.representative.movieEntity.vodYear == '2023',
    );
    expect(oldSeason.tasks.map((item) => item.episodeIndex), [0, 1]);
    expect(oldSeason.completedCount, 1);
    expect(oldSeason.activeCount, 1);
    expect(oldSeason.progress, closeTo(0.6, 0.001));
  });

  test('builds groups only from tasks matching the active filter', () {
    final all = [
      task(
        id: 'done',
        name: '测试剧',
        year: '2026',
        episode: 0,
        status: DownloadStatus.completed,
      ),
      task(
        id: 'active',
        name: '测试剧',
        year: '2026',
        episode: 1,
        status: DownloadStatus.downloading,
      ),
    ];
    final visible = all.where(
      (item) => item.status == DownloadStatus.completed,
    );

    final groups = DownloadPageController.groupTasks(
      visible,
      HistoryService().buildContentKey,
    );

    expect(groups.single.tasks, hasLength(1));
    expect(groups.single.completedCount, 1);
  });

  test('builds an offline entity that points the selected episode locally', () {
    final completedTask = task(
      id: 'done',
      name: '离线剧集',
      year: '2026',
      episode: 1,
      status: DownloadStatus.completed,
    );

    final entity = DownloadPageController.buildOfflinePlaybackEntity(
      completedTask,
      '/tmp/done/index.m3u8',
    );

    expect(entity.historyPlayIndex, 1);
    expect(entity.getEpisodeList()[1].url, '/tmp/done/index.m3u8');
    expect(completedTask.movieEntity.getEpisodeList()[1].url, 'url-2');
  });

  testWidgets(
    'rebuilds Obx immediately when a group is expanded or collapsed',
    (tester) async {
      final controller = DownloadPageController(
        downloadManager: DownloadManager(),
      );
      final group = DownloadWorkGroup(
        key: 'test-group',
        tasks: [
          task(
            id: 'done',
            name: '测试剧',
            year: '2026',
            episode: 0,
            status: DownloadStatus.completed,
          ),
          task(
            id: 'done-2',
            name: '测试剧',
            year: '2026',
            episode: 1,
            status: DownloadStatus.completed,
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Obx(() {
            final expandedKeys = controller.expandedGroupKeys.value.toSet();
            return ListView.builder(
              itemCount: 1,
              itemBuilder: (context, index) =>
                  Text(expandedKeys.contains(group.key) ? '已展开' : '已收起'),
            );
          }),
        ),
      );
      expect(find.text('已收起'), findsOneWidget);

      controller.onGroupCardTap(group);
      await tester.pump();
      expect(find.text('已展开'), findsOneWidget);

      controller.onGroupCardTap(group);
      await tester.pump();
      expect(find.text('已收起'), findsOneWidget);
    },
  );
}
