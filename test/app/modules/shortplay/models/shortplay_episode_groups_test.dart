import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:zhenhe/app/modules/shortplay/models/shortplay_episode_groups.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('30集分组边界、当前定位及末尾不足30集', () {
    final groups = shortplayEpisodeGroups(65);
    expect(groups.map((g) => g.label), ['1–30', '31–60', '61–65']);
    expect(groups[0].indices.toList(), List.generate(30, (i) => i));
    expect(groups[2].indices.toList(), [60, 61, 62, 63, 64]);
    expect(shortplayGroupForEpisode(29, 65), 0);
    expect(shortplayGroupForEpisode(30, 65), 1);
    expect(shortplayGroupForEpisode(99, 65), 2);
    expect(shortplayGroupForEpisode(-1, 65), 0);
    expect(shortplayEpisodeGroups(0), isEmpty);
  });
  test('重复整剧简介与普通序号不能冒充剧集标题', () {
    const series = ShortplaySeries(id: 's', title: '剧名', intro: '整剧简介');
    List<ShortplayEpisode> episodes(List<String> titles) => [
      for (var i = 0; i < titles.length; i++)
        ShortplayEpisode(
          seriesId: 's',
          videoId: '$i',
          index: i,
          title: titles[i],
        ),
    ];
    expect(
      shortplayHasEpisodeTitles(episodes(['整剧简介', '整剧简介']), series),
      false,
    );
    expect(shortplayHasEpisodeTitles(episodes(['第1集', '第2集']), series), false);
    expect(shortplayHasEpisodeTitles(episodes(['初见', '真相']), series), true);
  });
}
