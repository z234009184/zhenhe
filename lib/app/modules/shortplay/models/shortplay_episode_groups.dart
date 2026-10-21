import 'dart:math' as math;
import '../../../data/shortplay/shortplay_models.dart';

class ShortplayEpisodeGroup {
  const ShortplayEpisodeGroup(this.start, this.end);
  final int start, end;
  String get label => '${start + 1}–$end';
  Iterable<int> get indices => Iterable.generate(end - start, (i) => start + i);
}

List<ShortplayEpisodeGroup> shortplayEpisodeGroups(int count) => [
  for (var start = 0; start < count; start += 30)
    ShortplayEpisodeGroup(start, math.min(start + 30, count)),
];
int shortplayGroupForEpisode(int index, int count) =>
    count <= 0 ? 0 : index.clamp(0, count - 1) ~/ 30;

/// 接口title常为整剧简介或重复序号，只有明确有效的短标题才开放标题模式。
bool shortplayHasEpisodeTitles(
  List<ShortplayEpisode> episodes,
  ShortplaySeries series,
) {
  if (episodes.isEmpty) return false;
  final titles = episodes.map((e) => e.title.trim()).toList();
  if (titles.toSet().length != titles.length) return false;
  return titles.every(
    (title) =>
        title.isNotEmpty &&
        title.length <= 40 &&
        !title.contains('\n') &&
        title != series.title.trim() &&
        title != series.intro.trim() &&
        !RegExp(r'^第\s*\d+\s*集$').hasMatch(title),
  );
}
