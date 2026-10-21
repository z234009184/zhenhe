import 'dart:convert';

import '../../../data/shortplay/shortplay_models.dart';
import '../shortplay_api.dart';

/// 红果返回结构到短剧模块模型的映射。
///
/// 只做字段归一化与校验，不发请求；所有可预期的问题都抛
/// [ShortplayApiException]，由控制器转成中文提示。
abstract final class HongguoMapper {
  static final _seriesId = RegExp(r'^[0-9]{15,20}$');
  static final _definition = RegExp(r'^[0-9]{3,4}p$');
  static const _supportedCodecs = {
    'h264',
    'h265',
    'avc',
    'avc1',
    'hevc',
    'hev1',
    'hvc1',
    'bytevc1',
  };

  static Map<String, dynamic> unwrap(Map row) {
    final nested = row['video_data'];
    if (nested is Map && nested.isNotEmpty) {
      return Map<String, dynamic>.from(nested);
    }
    return Map<String, dynamic>.from(row);
  }

  static ShortplaySeries? series(Map row) {
    final data = unwrap(row);
    final id = text(data['series_id_str'] ?? data['series_id']);
    final title = text(
      data['series_title'] ??
          data['series_name'] ??
          data['title'] ??
          data['book_name'],
    );
    if (!_seriesId.hasMatch(id) || title.isEmpty) return null;
    return ShortplaySeries(
      id: id,
      title: title,
      cover: httpUri(
        data['series_cover'] ?? data['cover'] ?? data['thumb_url'],
      ),
      intro: text(
        data['series_intro'] ?? data['video_desc'] ?? data['description'],
      ),
      episodeCount: int.tryParse(text(data['episode_cnt'])),
      tags: tags(data),
      heat: text(
        data['rec_text'] ?? data['series_play_cnt'] ?? data['play_cnt'],
      ),
      status: switch (text(data['series_status'])) {
        '1' => '已完结',
        '0' => '连载中',
        _ => '',
      },
    );
  }

  static List<ShortplaySeries> seriesList(Object? rows) {
    final output = <ShortplaySeries>[];
    final seen = <String>{};
    for (final row in (rows is List ? rows : const []).whereType<Map>()) {
      final item = series(row);
      if (item != null && seen.add(item.id)) output.add(item);
    }
    return output;
  }

  static ShortplayEpisodeDirectory directory(
    String seriesId,
    Map<String, dynamic> response,
  ) {
    final data = _map(response['data']);
    final detail = _map(data['video_data']);
    final returned = text(detail['series_id_str'] ?? detail['series_id']);
    if (returned.isNotEmpty && returned != seriesId) {
      throw const ShortplayApiException('剧集：返回了其他剧集');
    }
    final rows = (detail['video_list'] is List)
        ? (detail['video_list'] as List).whereType<Map>().toList()
        : const <Map>[];
    final indexed = <int, Map<String, dynamic>>{};
    for (final row in rows) {
      final value = Map<String, dynamic>.from(row);
      final index = int.tryParse(text(value['vid_index']));
      final videoId = text(value['vid']);
      if (index == null || index < 1 || !_seriesId.hasMatch(videoId)) continue;
      if (indexed.containsKey(index)) continue;
      indexed[index] = value;
    }
    final episodes = <ShortplayEpisode>[
      for (final index in indexed.keys.toList()..sort())
        ShortplayEpisode(
          seriesId: seriesId,
          videoId: text(indexed[index]!['vid']),
          index: index - 1,
          title: text(indexed[index]!['title']).isEmpty
              ? '第$index集'
              : text(indexed[index]!['title']),
        ),
    ];
    if (episodes.isEmpty) {
      throw const ShortplayApiException('剧集：暂无可播放分集');
    }
    final metadata = series({...detail, 'series_id': seriesId});
    return ShortplayEpisodeDirectory(
      episodes: List.unmodifiable(episodes),
      series: metadata == null
          ? null
          : ShortplaySeries(
              id: metadata.id,
              title: metadata.title,
              cover: metadata.cover,
              intro: metadata.intro,
              episodeCount: episodes.length,
              tags: metadata.tags,
              heat: metadata.heat,
              status: metadata.status,
            ),
    );
  }

  /// 解析播放响应，返回按优先级排序的可用来源（同一内容可能有多档）。
  static List<ShortplayMediaSource> media(
    Map<String, dynamic> response, {
    String? definition,
  }) {
    final data = _map(response['data']);
    var model = data['video_model'];
    if (model is String) {
      try {
        model = jsonDecode(model);
      } on FormatException {
        throw const ShortplayApiException('解析：返回结构无效');
      }
    }
    if (model is! Map) throw const ShortplayApiException('解析：没有可用视频资源');
    final raw = model['video_list'];
    final rows = raw is List
        ? raw.whereType<Map>().toList()
        : raw is Map
        ? raw.values.whereType<Map>().toList()
        : const <Map>[];
    final sources = <ShortplayMediaSource>[];
    Object? keyError;
    for (final row in rows) {
      final value = Map<String, dynamic>.from(row);
      final meta = value['video_meta'] is Map
          ? Map<String, dynamic>.from(value['video_meta'] as Map)
          : value;
      final encryption = value['encrypt_info'] is Map
          ? Map<String, dynamic>.from(value['encrypt_info'] as Map)
          : value;
      final codec = text(meta['codec_type']).toLowerCase();
      if (!_supportedCodecs.contains(codec)) continue;
      final url = mediaUrl(value['main_url']);
      if (url == null) continue;
      final spade = text(encryption['spade_a']);
      final key = contentKey(spade);
      if (key == null) {
        if (spade.isNotEmpty) keyError = const FormatException('密钥无效');
        continue;
      }
      final quality = text(meta['definition']).toLowerCase();
      final height = text(meta['vheight']);
      final resolved = _definition.hasMatch(quality)
          ? quality
          : _definition.hasMatch('${height}p')
          ? '${height}p'
          : '';
      sources.add(
        ShortplayMediaSource(
          url: url,
          keyHex: key,
          codec: codec,
          definition: resolved,
        ),
      );
    }
    if (sources.isEmpty) {
      throw ShortplayApiException(
        keyError != null ? '解析：内容密钥不可用' : '解析：暂不支持此视频编码',
      );
    }
    sources.sort(
      (a, b) => priority(a.definition).compareTo(priority(b.definition)),
    );
    final definitions =
        sources
            .map((source) => source.definition)
            .where((value) => _definition.hasMatch(value))
            .toSet()
            .toList()
          ..sort(
            (a, b) => int.parse(
              b.replaceAll('p', ''),
            ).compareTo(int.parse(a.replaceAll('p', ''))),
          );
    final matches = definition == null || definition.isEmpty
        ? sources
        : sources.where((source) => source.definition == definition).toList();
    if (matches.isEmpty) {
      throw const ShortplayApiException('本集暂无所选清晰度，请选择可用档位');
    }
    final chosen = matches.first;
    return List.unmodifiable([
      ShortplayMediaSource(
        url: chosen.url,
        keyHex: chosen.keyHex,
        codec: chosen.codec,
        definition: chosen.definition,
        definitions: List.unmodifiable(definitions),
      ),
    ]);
  }

  static int priority(String definition) => switch (definition) {
    '720p' => 0,
    '540p' => 1,
    '480p' => 2,
    '360p' => 3,
    _ => 4,
  };

  /// 本地解码 `spade_a`，得到 16 字节 CENC 密钥（32 位 hex）。
  static String? contentKey(String value) {
    if (value.isEmpty || value.length > 1024) return null;
    List<int> raw;
    try {
      raw = base64.decode(value.trim());
    } on FormatException {
      try {
        raw = base64.decode(base64.normalize(value.trim()));
      } on FormatException {
        return null;
      }
    }
    if (raw.length < 3) return null;
    final tagLength = (raw[0] ^ raw[1] ^ raw[2]) - 48;
    final contentLength = raw.length - tagLength - 1;
    if (tagLength < 1 || contentLength < 33 || contentLength >= raw.length) {
      return null;
    }
    final tag = <int>[
      for (var index = 0; index < tagLength; index++)
        raw[raw.length - tagLength + index] ^
            (raw[raw.length - tagLength - 2] ^ raw[raw.length - tagLength - 1]),
    ];
    final label = String.fromCharCodes(tag);
    if (label == 'app_v2' || label == 'web_v2') return null;
    final decoded = List<int>.filled(contentLength, 0);
    var even = 250, odd = 85;
    for (var index = 0; index < contentLength; index++) {
      final current = raw[1 + index];
      var previous = even;
      if (index.isEven) {
        even = current;
      } else {
        previous = odd;
        odd = current;
      }
      decoded[index] = ((previous ^ current) - 21 - _popCount(index)) & 0xff;
    }
    final key = String.fromCharCodes(decoded.sublist(1, 33));
    return RegExp(r'^[0-9a-fA-F]{32}$').hasMatch(key) ? key : null;
  }

  static Uri? mediaUrl(Object? value) {
    var raw = text(value);
    if (raw.isEmpty) return null;
    if (!raw.startsWith('http')) {
      try {
        raw = utf8.decode(base64.decode(raw));
      } on FormatException {
        return null;
      }
    }
    final uri = Uri.tryParse(raw.trim());
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      return null;
    }
    return uri;
  }

  static Uri? httpUri(Object? value) {
    final uri = Uri.tryParse(text(value));
    return uri != null &&
            (uri.scheme == 'http' || uri.scheme == 'https') &&
            uri.host.isNotEmpty &&
            uri.userInfo.isEmpty
        ? uri
        : null;
  }

  static List<String> tags(Map<String, dynamic> data) {
    final output = <String>{};
    final direct = data['tags'];
    if (direct is List) {
      output.addAll(direct.map(text).where((value) => value.isNotEmpty));
    } else if (direct != null) {
      output.addAll(
        text(
          direct,
        ).split(RegExp(r'[,，/ ]+')).where((value) => value.isNotEmpty),
      );
    }
    for (final item
        in (data['category_list'] is List
            ? data['category_list'] as List
            : const [])) {
      if (item is Map) {
        final name = text(item['name']);
        if (name.isNotEmpty) output.add(name);
      }
    }
    final schema = text(data['category_schema']);
    if (schema.startsWith('[')) {
      try {
        final decoded = jsonDecode(schema);
        for (final item in (decoded is List ? decoded : const [])) {
          if (item is Map) {
            final name = text(item['name']);
            if (name.isNotEmpty) output.add(name);
          }
        }
      } on FormatException {
        // 分类补充信息不阻断目录展示。
      }
    }
    return List.unmodifiable(output);
  }

  static String text(Object? value) => value?.toString().trim() ?? '';

  static Map<String, dynamic> _map(Object? value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  static int _popCount(int value) {
    var count = 0;
    var current = value;
    while (current > 0) {
      count += current & 1;
      current >>= 1;
    }
    return count;
  }
}
