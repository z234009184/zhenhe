import 'package:m3u_parser_nullsafe/m3u_parser_nullsafe.dart';

/// 频道播放源（对应 M3U 中的一个条目）
class LiveChannelSource {
  final M3uItem m3uItem;
  bool isAvailable;

  LiveChannelSource({required this.m3uItem, this.isAvailable = true});

  String get url => m3uItem.link;
  String get title => m3uItem.title;
}

/// 聚合频道（同一 tvg-id 的多个播放源合并为一个频道）
class LiveChannel {
  /// 唯一标识（优先使用 tvgId，为空时使用 title）
  final String tvgId;

  /// 频道名称
  final String name;

  /// 所属分组
  final String groupTitle;

  /// 所有播放源
  final List<LiveChannelSource> sources;

  /// 当前使用的源索引
  int currentSourceIndex;

  LiveChannel({
    required this.tvgId,
    required this.name,
    required this.groupTitle,
    required this.sources,
    this.currentSourceIndex = 0,
  });

  /// 当前播放源
  LiveChannelSource get currentSource => sources[currentSourceIndex];

  /// 当前播放链接
  String get currentUrl => currentSource.url;

  /// 频道 Logo，优先使用第一个有效的 HTTP/HTTPS `tvg-logo`。
  String? get logoUrl {
    for (final source in sources) {
      final rawLogo = source.m3uItem.attributes['tvg-logo']?.trim();
      if (rawLogo == null || rawLogo.isEmpty) continue;
      final uri = Uri.tryParse(rawLogo);
      if (uri == null ||
          !uri.hasScheme ||
          !uri.hasAuthority ||
          uri.host.isEmpty ||
          (uri.scheme != 'http' && uri.scheme != 'https')) {
        continue;
      }
      return rawLogo;
    }
    return null;
  }

  /// 当前源名称
  String get currentSourceName => currentSource.title;

  /// 源数量
  int get sourceCount => sources.length;

  /// 是否还有可用的备用源
  bool get hasNextSource => currentSourceIndex < sources.length - 1;

  /// 尝试切换到下一个源，返回是否成功
  bool tryNextSource() {
    if (hasNextSource) {
      currentSourceIndex++;
      return true;
    }
    return false;
  }

  /// 重置到第一个源
  void resetSource() {
    currentSourceIndex = 0;
  }

  /// 将同一 tvg-id 的 M3uItem 列表聚合为一个 LiveChannel
  static LiveChannel fromM3uItems(List<M3uItem> items) {
    final first = items.first;
    final tvgId = (first.attributes['tvg-id']?.isNotEmpty == true)
        ? first.attributes['tvg-id']!
        : first.title;
    final name = (first.attributes['tvg-name']?.isNotEmpty == true)
        ? first.attributes['tvg-name']!
        : first.title;

    return LiveChannel(
      tvgId: tvgId,
      name: name,
      groupTitle: first.groupTitle,
      sources: items.map((item) => LiveChannelSource(m3uItem: item)).toList(),
    );
  }

  /// 聚合 key：优先 tvgId，为空时用 title
  static String groupKey(M3uItem item) {
    final tvgId = item.attributes['tvg-id'];
    return (tvgId != null && tvgId.isNotEmpty) ? tvgId : item.title;
  }
}

/// 按 tvg-id 聚合 M3U 列表，返回分组后的频道 map
Map<String, List<LiveChannel>> groupChannelsByTvgId(
  Map<String, List<M3uItem>> rawData,
) {
  final Map<String, List<LiveChannel>> result = {};

  for (final entry in rawData.entries) {
    final groupName = entry.key;
    final items = entry.value;

    // 在当前分组内按 tvgId/name 聚合
    final Map<String, List<M3uItem>> grouped = {};
    for (final item in items) {
      final key = LiveChannel.groupKey(item);
      grouped.putIfAbsent(key, () => []).add(item);
    }

    // 每组生成一个 LiveChannel
    result[groupName] = grouped.values
        .map((list) => LiveChannel.fromM3uItems(list))
        .toList();
  }

  return result;
}
