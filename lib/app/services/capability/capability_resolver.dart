import 'app_capability.dart';
import 'capability_preset.dart';

/// 一次能力解析的不可变结果。
class CapabilitySnapshot {
  const CapabilitySnapshot({
    required this.preset,
    required this.enabled,
    required this.warnings,
  });

  /// 未登录、未联网时的兜底：审核面。
  ///
  /// 本应用首次发布即以审核面上架，宁可在配置缺失时显示播放器工具面，
  /// 也不要在审核设备上露出内容业务。
  const CapabilitySnapshot.safeFallback()
    : preset = CapabilityPreset.review,
      enabled = const {
        AppCapability.localPlayer: true,
        AppCapability.tool: true,
      },
      warnings = const [];

  final CapabilityPreset preset;
  final Map<AppCapability, bool> enabled;

  /// 解析时的非致命问题，只用于日志。
  final List<String> warnings;

  bool get isReviewSurface => preset.isReviewSurface;

  bool allows(AppCapability capability) => enabled[capability] ?? false;

  bool allowsAny(Iterable<AppCapability> capabilities) =>
      capabilities.any(allows);

  CapabilitySnapshot copyWith({
    CapabilityPreset? preset,
    Map<AppCapability, bool>? enabled,
    List<String>? warnings,
  }) => CapabilitySnapshot(
    preset: preset ?? this.preset,
    enabled: enabled ?? this.enabled,
    warnings: warnings ?? this.warnings,
  );

  @override
  String toString() =>
      'CapabilitySnapshot(preset: ${preset.id}, '
      'enabled: ${enabled.entries.where((e) => e.value).map((e) => e.key.key).toList()})';
}

/// 解析后台配置：预设为基础，逐项覆盖为准，非法值只记录告警。
CapabilitySnapshot resolveCapabilities({
  required Object? presetId,
  required Object? overrides,
}) {
  final warnings = <String>[];
  final preset = CapabilityPreset.fromId(presetId);
  if (presetId is! String || preset.id != presetId) {
    warnings.add('unknown_preset');
  }

  final enabled = <AppCapability, bool>{
    for (final capability in AppCapability.values)
      capability: preset.capabilities.contains(capability),
  };

  if (overrides != null) {
    if (overrides is Map) {
      overrides.forEach((key, value) {
        if (key is! String) {
          warnings.add('invalid_override_key');
          return;
        }
        final capability = AppCapability.fromKey(key);
        if (capability == null) {
          warnings.add('unknown_capability:$key');
          return;
        }
        if (value is! bool) {
          warnings.add('invalid_override_value:$key');
          return;
        }
        enabled[capability] = value;
      });
    } else if (overrides is String && overrides.trim().isNotEmpty) {
      warnings.add('invalid_overrides_type');
    }
  }

  return CapabilitySnapshot(
    preset: preset,
    enabled: Map.unmodifiable(enabled),
    warnings: List.unmodifiable(warnings),
  );
}
