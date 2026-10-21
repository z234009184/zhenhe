import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

enum RootTabId { home, live, shortplay, profile, tool }

List<RootTabId> buildRootTabIds({
  required bool reviewMode,
  required bool showShortplay,
}) => reviewMode
    ? const [RootTabId.tool, RootTabId.profile]
    : [
        RootTabId.home,
        RootTabId.live,
        if (showShortplay) RootTabId.shortplay,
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
    RootTabId.home => const RootTabDestination(
      RootTabId.home,
      '首页',
      Icons.movie_outlined,
      Icons.movie,
    ),
    RootTabId.live => const RootTabDestination(
      RootTabId.live,
      '电视',
      CupertinoIcons.tv,
      CupertinoIcons.tv_fill,
    ),
    RootTabId.shortplay => const RootTabDestination(
      RootTabId.shortplay,
      '短剧',
      CupertinoIcons.play_circle,
      CupertinoIcons.play_circle_fill,
    ),
    RootTabId.profile => const RootTabDestination(
      RootTabId.profile,
      '我的',
      Icons.person_outline,
      Icons.person,
    ),
    RootTabId.tool => const RootTabDestination(
      RootTabId.tool,
      '工具',
      CupertinoIcons.square_grid_2x2,
      CupertinoIcons.square_grid_2x2_fill,
    ),
  };
}
