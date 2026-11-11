import 'package:flutter/material.dart';

import '../../../services/capability/app_capability.dart';
import '../../../services/capability/capability_resolver.dart';

enum RootTabId { movies, shortplay, live, media, player, profile }

/// 完整面的一级入口顺序，兼容既有语义。
const List<RootTabId> fullRootTabIds = [
  RootTabId.movies,
  RootTabId.shortplay,
  RootTabId.live,
  RootTabId.media,
  RootTabId.profile,
];

/// 审核面的一级入口：只有播放器与我的。
const List<RootTabId> reviewRootTabIds = [RootTabId.player, RootTabId.profile];

/// 按能力结果生成一级入口。
///
/// 不传 [caps] 时按完整面生成，保持既有测试与默认行为。
List<RootTabId> buildRootTabIds({CapabilitySnapshot? caps}) {
  final snapshot =
      caps ?? resolveCapabilities(presetId: 'full', overrides: null);
  if (snapshot.isReviewSurface) return List.unmodifiable(reviewRootTabIds);

  final ids = <RootTabId>[
    if (snapshot.allows(AppCapability.moviesHome)) RootTabId.movies,
    if (snapshot.allows(AppCapability.shortplay)) RootTabId.shortplay,
    if (snapshot.allows(AppCapability.live)) RootTabId.live,
    if (snapshot.allowsAny([
      AppCapability.mediaReading,
      AppCapability.mediaMusic,
    ]))
      RootTabId.media,
    // 完整面沿用原有五项，播放器工具只在审核面作为首入口。
    RootTabId.profile,
  ];
  return List.unmodifiable(ids);
}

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
    RootTabId.player => const RootTabDestination(
      RootTabId.player,
      '播放器',
      Icons.play_circle_outline,
      Icons.play_circle,
    ),
    RootTabId.profile => const RootTabDestination(
      RootTabId.profile,
      '我的',
      Icons.person_outline,
      Icons.person,
    ),
  };
}
