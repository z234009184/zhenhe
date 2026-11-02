import 'package:flutter/material.dart';

enum RootTabId { movies, shortplay, live, media, profile }

List<RootTabId> buildRootTabIds() => const [
  RootTabId.movies,
  RootTabId.shortplay,
  RootTabId.live,
  RootTabId.media,
  RootTabId.profile,
];

/// 底栏、侧栏和页面共用同一组身份，不依赖固定数字索引。
class RootTabDestination {
  const RootTabDestination(this.id, this.label, this.icon, this.selectedIcon);

  final RootTabId id;
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  static RootTabDestination forId(RootTabId id) => switch (id) {
    RootTabId.movies => const RootTabDestination(
      RootTabId.movies,
      '影视',
      Icons.movie_outlined,
      Icons.movie,
    ),
    RootTabId.live => const RootTabDestination(
      RootTabId.live,
      '直播',
      Icons.live_tv_outlined,
      Icons.live_tv,
    ),
    RootTabId.shortplay => const RootTabDestination(
      RootTabId.shortplay,
      '短剧',
      Icons.smart_display_outlined,
      Icons.smart_display,
    ),
    RootTabId.media => const RootTabDestination(
      RootTabId.media,
      '文音',
      Icons.headphones_outlined,
      Icons.headphones,
    ),
    RootTabId.profile => const RootTabDestination(
      RootTabId.profile,
      '我的',
      Icons.person_outline,
      Icons.person,
    ),
  };
}
