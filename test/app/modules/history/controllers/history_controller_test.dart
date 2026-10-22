import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/modules/history/controllers/history_controller.dart';
import 'package:zhenhe/app/services/history_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  MovieDetailEntity history({
    required String name,
    required String year,
    required int watchedAt,
    int sourceId = 1,
    int episodeIndex = 0,
  }) {
    return MovieDetailEntity()
      ..vodId = sourceId
      ..vodName = name
      ..vodYear = year
      ..vodPlayUrl = '第1集\$url-1#大结局\$url-2'
      ..historyPlayIndex = episodeIndex
      ..historyTime = watchedAt;
  }

  test('deduplicates different sources and keeps the newest history', () {
    final service = HistoryService();
    final result = HistoryController.deduplicateHistory([
      history(name: '三体', year: '2023', watchedAt: 10),
      history(name: '三体', year: '2023', watchedAt: 20, sourceId: 2),
      history(name: '三体', year: '2024', watchedAt: 30, sourceId: 3),
    ], service.buildContentKey);

    expect(result, hasLength(2));
    expect(result.first.vodYear, '2024');
    expect(result.last.historyTime, 20);
  });

  test('searches the current episode and preserves newest-first order', () {
    final result = HistoryController.filterHistory([
      history(name: '剧集甲', year: '2026', watchedAt: 100, episodeIndex: 1),
      history(name: '剧集乙', year: '2026', watchedAt: 200, episodeIndex: 1),
    ], '大结局');

    expect(result.map((item) => item.vodName), ['剧集乙', '剧集甲']);
  });
}
