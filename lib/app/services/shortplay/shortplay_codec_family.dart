/// 短剧流编码家族归一工具。
///
/// 上游对同一编码存在多种别名：`h264/avc/avc1` 归一为 `h264`，
/// `h265/hevc/hev1/hvc1/bytevc1` 归一为 `h265`，
/// `vvc/h266/bytevc2` 归一为 `vvc`。
/// 取址白名单与选流排序统一按归一后的家族名比较，避免别名不一致导致误过滤。
abstract final class ShortplayCodecFamily {
  static const String h264 = 'h264';
  static const String h265 = 'h265';
  static const String vvc = 'vvc';

  /// 归一为 [h264] / [h265] / [vvc]；不认识的编码返回空串。
  static String normalize(String raw) => switch (raw.trim().toLowerCase()) {
    'h264' || 'avc' || 'avc1' => h264,
    'h265' || 'hevc' || 'hev1' || 'hvc1' || 'bytevc1' => h265,
    'vvc' || 'h266' || 'bytevc2' => vvc,
    _ => '',
  };

  /// 与 [normalize] 相同，但保留未知编码的小写原样，空白输入返回空串。
  static String canonical(String raw) {
    final text = raw.trim().toLowerCase();
    if (text.isEmpty) return '';
    final family = normalize(text);
    return family.isEmpty ? text : family;
  }
}
