import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/modules/root/models/root_tab_destination.dart';

/// T19 验收：五个一级入口的顺序、名称与图标。
void main() {
  test('根导航固定为影视、短剧、直播、文音、我的', () {
    expect(buildRootTabIds(), [
      RootTabId.movies,
      RootTabId.shortplay,
      RootTabId.live,
      RootTabId.media,
      RootTabId.profile,
    ]);
    expect(RootTabId.values, buildRootTabIds());
  });

  test('名称与图标', () {
    final expected = {
      RootTabId.movies: ('影视', Icons.movie_outlined, Icons.movie),
      RootTabId.shortplay: (
        '短剧',
        Icons.smart_display_outlined,
        Icons.smart_display,
      ),
      RootTabId.live: ('直播', Icons.live_tv_outlined, Icons.live_tv),
      RootTabId.media: ('文音', Icons.headphones_outlined, Icons.headphones),
      RootTabId.profile: ('我的', Icons.person_outline, Icons.person),
    };
    for (final entry in expected.entries) {
      final d = RootTabDestination.forId(entry.key);
      final (label, icon, selectedIcon) = entry.value;
      expect(d.id, entry.key);
      expect(d.label, label);
      expect(d.icon, icon);
      expect(d.selectedIcon, selectedIcon);
    }
  });
}
