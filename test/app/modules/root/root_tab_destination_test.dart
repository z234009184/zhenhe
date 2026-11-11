import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/modules/root/models/root_tab_destination.dart';
import 'package:zhenhe/app/services/capability/capability_resolver.dart';

/// 根导航：完整面固定五项，审核面只有播放器与我的。
void main() {
  test('完整面固定为影视、短剧、直播、文音、我的', () {
    expect(
      buildRootTabIds(
        caps: resolveCapabilities(presetId: 'full', overrides: null),
      ),
      [
        RootTabId.movies,
        RootTabId.shortplay,
        RootTabId.live,
        RootTabId.media,
        RootTabId.profile,
      ],
    );
    // 不传能力结果时按完整面生成，保持既有调用方语义。
    expect(buildRootTabIds(), fullRootTabIds);
  });

  test('审核面只有播放器与我的', () {
    expect(
      buildRootTabIds(
        caps: resolveCapabilities(presetId: 'review', overrides: null),
      ),
      [RootTabId.player, RootTabId.profile],
    );
  });

  test('能力关闭时对应入口消失，我的始终存在', () {
    final caps = resolveCapabilities(
      presetId: 'full',
      overrides: {'live': false, 'shortplay': false, 'media_reading': false},
    );
    expect(buildRootTabIds(caps: caps), [
      RootTabId.movies,
      RootTabId.media,
      RootTabId.profile,
    ]);

    final mediaOff = resolveCapabilities(
      presetId: 'full',
      overrides: {'media_reading': false, 'media_music': false},
    );
    expect(buildRootTabIds(caps: mediaOff), [
      RootTabId.movies,
      RootTabId.shortplay,
      RootTabId.live,
      RootTabId.profile,
    ]);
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
      RootTabId.player: ('播放器', Icons.play_circle_outline, Icons.play_circle),
      RootTabId.profile: ('我的', Icons.person_outline, Icons.person),
    };
    expect(expected.keys.toSet(), RootTabId.values.toSet());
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
