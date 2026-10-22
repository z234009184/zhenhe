import 'package:zhenhe/app/modules/music_player/models/downloaded_track_record.dart';
import 'package:zhenhe/app/modules/music_player/services/music_download_service.dart';
import 'package:zhenhe/app/modules/music_player/views/music_download_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  tearDown(Get.reset);

  testWidgets('长离线列表按需创建，下载进度不重新排序已下载记录', (tester) async {
    Get.testMode = true;
    final service = Get.put<MusicDownloadService>(_Downloads()) as _Downloads;
    _Record.titleReads = 0;
    service.downloadedRecords.addAll({
      for (var i = 0; i < 500; i++) '$i': _Record(i),
    });
    service.downloadingTasks['active'] = 0.1;
    await tester.pumpWidget(const GetMaterialApp(home: MusicDownloadView()));
    await tester.pump();
    expect(_Record.titleReads, lessThan(30));
    final sorts = service.sorts;
    service.downloadingTasks['active'] = 0.5;
    await tester.pump();
    expect(find.text('50.0%'), findsOneWidget);
    expect(service.sorts, sorts);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -650));
    await tester.pumpAndSettle();
    expect(_Record.titleReads, greaterThan(0));
    expect(_Record.titleReads, lessThan(60));
    expect(tester.takeException(), isNull);
  });

  testWidgets('下载记录增删和目录变更仍即时可见', (tester) async {
    Get.testMode = true;
    final service = Get.put<MusicDownloadService>(_Downloads());
    await tester.pumpWidget(const GetMaterialApp(home: MusicDownloadView()));
    expect(find.text('暂无下载记录'), findsOneWidget);
    service.downloadedRecords['1'] = _Record(1);
    service.selectedDownloadDirectory.value = '/test/Music';
    await tester.pump();
    expect(find.text('已下载 (1)'), findsOneWidget);
    expect(find.text('/test/Music'), findsOneWidget);
    service.downloadedRecords.clear();
    await tester.pump();
    expect(find.text('暂无下载记录'), findsOneWidget);
  });
}

class _Downloads extends MusicDownloadService {
  int sorts = 0;
  @override
  // ignore: must_call_super
  void onInit() {}
  @override
  List<DownloadedTrackRecord> get downloadedItems {
    sorts++;
    return super.downloadedItems;
  }
}

class _Record extends DownloadedTrackRecord {
  _Record(int index)
    : super(uid: '$index', filePath: '/test/$index.mp3', downloadedAt: index);
  static int titleReads = 0;
  @override
  String get displayTitle {
    titleReads++;
    return super.displayTitle;
  }
}
