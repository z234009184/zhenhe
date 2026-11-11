import 'app_capability.dart';

/// 能力预设：后台只改一个字段就能整体切换业务面。
enum CapabilityPreset {
  /// 完整面：影视、短剧、直播、文音、我的。
  full('full'),

  /// 审核面：只有播放器与工具，其余业务面全部隐藏。
  review('review');

  const CapabilityPreset(this.id);

  final String id;

  /// 预设包含的能力集合。
  Set<AppCapability> get capabilities => switch (this) {
    CapabilityPreset.full => AppCapability.values.toSet(),
    CapabilityPreset.review => const {
      AppCapability.localPlayer,
      AppCapability.tool,
    },
  };

  bool get isReviewSurface => this == CapabilityPreset.review;

  /// 未知或非法的预设按审核面处理：新应用宁严不宽。
  static CapabilityPreset fromId(Object? id) {
    if (id is String) {
      for (final preset in values) {
        if (preset.id == id) return preset;
      }
    }
    return review;
  }
}
