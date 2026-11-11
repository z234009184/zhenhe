import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/services/capability/app_capability.dart';
import 'package:zhenhe/app/services/capability/capability_preset.dart';
import 'package:zhenhe/app/services/capability/capability_resolver.dart';

void main() {
  test('完整面预设打开全部能力', () {
    final snapshot = resolveCapabilities(presetId: 'full', overrides: null);
    expect(snapshot.preset, CapabilityPreset.full);
    expect(snapshot.isReviewSurface, isFalse);
    for (final capability in AppCapability.values) {
      expect(snapshot.allows(capability), isTrue, reason: capability.key);
    }
  });

  test('审核面只保留播放器与工具', () {
    final snapshot = resolveCapabilities(presetId: 'review', overrides: null);
    expect(snapshot.isReviewSurface, isTrue);
    expect(snapshot.allows(AppCapability.localPlayer), isTrue);
    expect(snapshot.allows(AppCapability.tool), isTrue);
    for (final capability in [
      AppCapability.moviesHome,
      AppCapability.live,
      AppCapability.shortplay,
      AppCapability.mediaReading,
      AppCapability.mediaMusic,
      AppCapability.downloads,
      AppCapability.invite,
      AppCapability.vip,
    ]) {
      expect(snapshot.allows(capability), isFalse, reason: capability.key);
    }
  });

  test('逐项覆盖优先于预设', () {
    final snapshot = resolveCapabilities(
      presetId: 'review',
      overrides: {'movies_home': true, 'tool': false},
    );
    expect(snapshot.allows(AppCapability.moviesHome), isTrue);
    expect(snapshot.allows(AppCapability.tool), isFalse);
    expect(snapshot.allows(AppCapability.live), isFalse);
  });

  test('未知预设按审核面处理并记录告警', () {
    for (final preset in [null, '', 'audit', 42]) {
      final snapshot = resolveCapabilities(presetId: preset, overrides: null);
      expect(snapshot.isReviewSurface, isTrue, reason: '$preset');
      expect(snapshot.allows(AppCapability.moviesHome), isFalse);
      expect(snapshot.warnings, contains('unknown_preset'));
    }
  });

  test('非法覆盖值被忽略且不改变安全性', () {
    final snapshot = resolveCapabilities(
      presetId: 'review',
      overrides: {'unknown_capability': true, 'live': 'yes', 'shortplay': 1},
    );
    expect(snapshot.allows(AppCapability.live), isFalse);
    expect(snapshot.allows(AppCapability.shortplay), isFalse);
    expect(
      snapshot.warnings,
      contains('unknown_capability:unknown_capability'),
    );
    expect(snapshot.warnings, contains('invalid_override_value:live'));
    expect(snapshot.warnings, contains('invalid_override_value:shortplay'));
  });

  test('覆盖值不是对象时保持预设并记录告警', () {
    final snapshot = resolveCapabilities(
      presetId: 'full',
      overrides: 'not-a-map',
    );
    expect(snapshot.preset, CapabilityPreset.full);
    expect(snapshot.warnings, contains('invalid_overrides_type'));
  });

  test('安全兜底快照为审核面', () {
    const snapshot = CapabilitySnapshot.safeFallback();
    expect(snapshot.isReviewSurface, isTrue);
    expect(snapshot.allows(AppCapability.localPlayer), isTrue);
    expect(snapshot.allows(AppCapability.live), isFalse);
  });

  test('能力标识稳定且唯一', () {
    final keys = AppCapability.values.map((e) => e.key).toList();
    expect(keys.toSet().length, keys.length);
    for (final key in keys) {
      expect(key, matches(RegExp(r'^[a-z][a-z0-9_]*$')));
      expect(AppCapability.fromKey(key), isNotNull);
    }
    expect(AppCapability.fromKey('missing'), isNull);
  });
}
