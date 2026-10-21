import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart' hide Response;
import '../constants/chart_fallback_data.dart';
import '../models/track_model.dart';

/// 音乐API服务
/// 支持网易云、QQ音乐、酷我、JOOX 四个平台。
/// 咪咕仅保留旧收藏/歌单详情兼容，不再作为搜索源。
class MusicApiService extends GetxService {
  MusicApiService({Dio? dio}) : _injectedDio = dio;

  static const _jooxToken = 'f84ao9lMF_q7husBWRfgUw';
  static const _jooxBitrate = 4;

  late final Dio _dio;
  final Dio? _injectedDio;

  /// 启用的音乐源
  final enabledSources = {
    'netease': true,
    'qq': true,
    'kuwo': true,
    'joox': true,
  }.obs;

  @override
  void onInit() {
    super.onInit();
    _dio =
        _injectedDio ??
        Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 10),
            // 第三方接口的 Content-Type 偶尔不规范，统一按文本自行解析。
            responseType: ResponseType.plain,
          ),
        );
    _dio.transformer = _MusicResponseTransformer();
  }

  /// 安全解析JSON响应
  dynamic _parseJsonResponse(Response response) {
    try {
      final data = response.data;
      if (data == null) return null;
      if (data is Map || data is List) return data;
      if (data is String) {
        if (data.trim().isEmpty) return null;
        return jsonDecode(data);
      }
      return data;
    } catch (e) {
      debugPrint('Music JSON parse error: $e');
      return null;
    }
  }

  /// 聚合搜索所有平台
  Future<List<Track>> search(
    String keyword, {
    int limit = 10,
    int page = 1,
    Map<String, bool>? sources,
    void Function(List<Track>)? onResults,
  }) async {
    if (keyword.isEmpty) return [];

    final activeSourcesMap = sources ?? enabledSources;
    final results = <Track>[];
    final tasks = <Future<List<Track>>>[];

    if (activeSourcesMap['netease'] == true) {
      tasks.add(_searchNetease(keyword, page, limit));
    }
    if (activeSourcesMap['qq'] == true) {
      tasks.add(_searchQQ(keyword, limit));
    }
    if (activeSourcesMap['kuwo'] == true) {
      tasks.add(_searchKuwo(keyword, limit));
    }
    if (activeSourcesMap['joox'] == true) {
      tasks.add(_searchJoox(keyword, limit));
    }

    try {
      // 每个源完成后立即发布已有结果，慢源不阻塞其他源展示。
      final completed = <int, List<Track>>{};
      await Future.wait([
        for (var index = 0; index < tasks.length; index++)
          tasks[index].then((tracks) {
            completed[index] = tracks;
            results
              ..clear()
              ..addAll([
                for (var source = 0; source < tasks.length; source++)
                  ...?completed[source],
              ]);
            onResults?.call(_interleaveResults(results));
          }),
      ]);
    } catch (e) {
      debugPrint('Music search error: $e');
    }

    // 交错排序各平台结果
    return _interleaveResults(results);
  }

  /// 网易云音乐搜索
  Future<List<Track>> _searchNetease(
    String keyword,
    int page,
    int limit,
  ) async {
    final results = <Track>[];
    try {
      final requestLimit = page.clamp(1, 100) * limit.clamp(1, 50);
      final url =
          'https://api.qijieya.cn/meting/?type=search&id=${Uri.encodeComponent(keyword)}&limit=$requestLimit&server=netease';
      final response = await _dio.get(url);
      final json = _parseJsonResponse(response);

      if (json is List) {
        for (var idx = 0; idx < json.length; idx++) {
          final item = Map<String, dynamic>.from(json[idx] as Map);
          final songId = _queryParameter(item['url'], 'id');
          if (songId.isEmpty) continue;

          final uid = 'netease-$songId';
          results.add(
            Track(
              uid: uid,
              source: 'netease',
              songId: songId,
              title: item['name']?.toString() ?? '',
              artist: item['artist']?.toString() ?? '',
              album: '',
              cover: _validHttpUrl(item['pic']),
              audioUrl: _validHttpUrl(item['url']),
              lrcUrl: _validHttpUrl(item['lrc']),
              quality: _inferQualityFromUrl(item['url']?.toString()),
              keyword: keyword,
              displayIndex: idx + 1,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Netease search error: $e');
    }
    return results;
  }

  /// QQ 音乐搜索：与 musicsquare 当前实现一致，使用 song_mid 作为标识。
  Future<List<Track>> _searchQQ(String keyword, int limit) async {
    final results = <Track>[];
    try {
      final url =
          'https://tang.api.s01s.cn/music_open_api.php?msg=${Uri.encodeComponent(keyword)}&type=json';
      final response = await _dio.get(url);
      final json = _parseJsonResponse(response);
      final data = json is List
          ? json
          : json is Map && json['data'] is List
          ? json['data'] as List
          : const [];

      if (data.isNotEmpty) {
        final list = data.take(limit).toList();
        for (int idx = 0; idx < list.length; idx++) {
          final item = Map<String, dynamic>.from(list[idx] as Map);
          final songMid = item['song_mid']?.toString() ?? '';
          if (songMid.isEmpty) continue;
          final uid = 'qq-$songMid';
          final indexInList = idx + 1;

          results.add(
            Track(
              uid: uid,
              source: 'qq',
              songId: songMid,
              title: item['song_title']?.toString() ?? '',
              artist: item['singer_name']?.toString() ?? '',
              album: '',
              keyword: keyword,
              displayIndex: indexInList,
              qqIndex: indexInList,
              qqSearchKey: keyword,
              detailsLoaded: false,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('QQ search error: $e');
    }
    return results;
  }

  /// 酷我音乐搜索 - 使用cenguigui API
  Future<List<Track>> _searchKuwo(String keyword, int limit) async {
    final results = <Track>[];
    try {
      final url =
          'https://kw-api.cenguigui.cn/?name=${Uri.encodeComponent(keyword)}&page=1&limit=$limit';
      final response = await _dio.get(url);
      final json = _parseJsonResponse(response);

      if (json != null && json['code'] == 200 && json['data'] is List) {
        int idx = 0;
        for (final item in json['data']) {
          final rid = item['rid']?.toString();
          if (rid == null) continue;

          final uid = 'kuwo-$rid';
          results.add(
            Track(
              uid: uid,
              source: 'kuwo',
              songId: rid,
              title: item['name'] ?? '',
              artist: item['artist'] ?? '',
              album: item['album'] ?? '',
              cover: item['pic'],
              keyword: keyword,
              displayIndex: idx + 1,
              detailsLoaded: false,
            ),
          );
          idx++;
        }
      }
    } catch (e) {
      debugPrint('Kuwo search error: $e');
    }
    return results;
  }

  /// JOOX 搜索：替换上游已经移除且无法返回播放链接的咪咕源。
  Future<List<Track>> _searchJoox(String keyword, int limit) async {
    final results = <Track>[];
    try {
      final url =
          'https://apicx.asia/api/joox_music?msg=${Uri.encodeComponent(keyword)}&token=${Uri.encodeComponent(_jooxToken)}&br=$_jooxBitrate';
      final response = await _dio.get(url);
      final json = _parseJsonResponse(response);
      final songs =
          json is Map &&
              json['code'] == 200 &&
              json['data'] is Map &&
              (json['data'] as Map)['songs'] is List
          ? (json['data'] as Map)['songs'] as List
          : const [];

      for (var idx = 0; idx < songs.length && idx < limit; idx++) {
        final item = Map<String, dynamic>.from(songs[idx] as Map);
        final songMid = item['songmid']?.toString() ?? '';
        final songId = item['歌曲ID']?.toString() ?? songMid;
        if (songId.isEmpty) continue;
        results.add(
          Track(
            uid: 'joox-${songMid.isNotEmpty ? songMid : songId}',
            source: 'joox',
            songId: songId,
            title: item['歌曲名称']?.toString() ?? '',
            artist: item['歌手']?.toString() ?? '',
            album: item['专辑']?.toString() ?? '',
            keyword: keyword,
            displayIndex: idx + 1,
          ),
        );
      }
    } catch (e) {
      debugPrint('JOOX search error: $e');
    }
    return results;
  }

  /// 加载歌曲详情（音频URL、歌词等）
  Future<void> loadTrackDetails(Track track) async {
    if (track.detailsLoaded && track.audioUrl != null) {
      // 如果只缺歌词，尝试加载歌词
      if (track.lrc == null && track.lrcUrl != null) {
        await _loadLrcFromUrl(track);
      }
      return;
    }

    switch (track.source) {
      case 'migu':
        await _loadMiguDetails(track);
        break;
      case 'netease':
        await _loadNeteaseDetails(track);
        break;
      case 'qq':
        await _loadQQDetails(track);
        break;
      case 'kuwo':
        await _loadKuwoDetails(track);
        break;
      case 'joox':
        await _loadJooxDetails(track);
        break;
    }
  }

  /// 加载咪咕详情
  Future<void> _loadMiguDetails(Track track) async {
    try {
      final url =
          'https://api.xcvts.cn/api/music/migu?gm=${Uri.encodeComponent(track.keyword ?? track.title)}&n=${track.displayIndex}&num=20&type=json';
      final response = await _dio.get(url);
      final json = _parseJsonResponse(response);

      if (json != null && json['code'] == 200) {
        track.title = json['title'] ?? track.title;
        track.artist = json['singer'] ?? track.artist;
        track.cover = json['cover'] ?? track.cover;
        track.audioUrl = _validHttpUrl(json['music_url']);
        track.lrcUrl = json['lrc_url'];
        track.detailsLoaded = track.audioUrl != null;

        if (track.lrcUrl != null && track.lrc == null) {
          await _loadLrcFromUrl(track);
        }
      }
    } catch (e) {
      debugPrint('Migu legacy detail error: $e');
    }
  }

  /// 加载网易云详情
  Future<void> _loadNeteaseDetails(Track track) async {
    try {
      final songId = track.songId;
      if (songId != null && songId.isNotEmpty) {
        track.audioUrl ??= _validHttpUrl(
          'https://api.qijieya.cn/meting/?server=netease&type=url&id=${Uri.encodeComponent(songId)}',
        );
        track.lrcUrl ??= _validHttpUrl(
          'https://api.qijieya.cn/meting/?server=netease&type=lrc&id=${Uri.encodeComponent(songId)}',
        );
      }

      if (track.lrc == null && track.lrcUrl != null) {
        await _loadLrcFromUrl(track);
      }
      track.quality = _inferQualityFromUrl(track.audioUrl);
      track.detailsLoaded = track.audioUrl != null;
    } catch (e) {
      debugPrint('Netease detail error: $e');
    }
  }

  /// 加载 QQ 音乐详情：根据 song_mid 获取多档播放链接和歌词。
  Future<void> _loadQQDetails(Track track) async {
    try {
      final msg = (track.qqSearchKey ?? track.keyword ?? '').trim().isNotEmpty
          ? (track.qqSearchKey ?? track.keyword ?? '')
          : '${track.title} ${track.artist}'.trim();
      final mid = await _resolveQQSongMid(track, msg);
      if (mid == null) return;

      final url =
          'https://tang.api.s01s.cn/music_open_api.php?msg=${Uri.encodeComponent(msg)}&type=json&mid=${Uri.encodeComponent(mid)}';

      final response = await _dio.get(url);
      final json = _parseJsonResponse(response);

      if (json is! Map || json['song_mid'] == null) return;
      final data = Map<String, dynamic>.from(json);
      final best = _pickQQAudio(data);

      track.title =
          data['song_title']?.toString() ??
          data['song_name']?.toString() ??
          track.title;
      track.artist = data['singer_name']?.toString() ?? track.artist;
      track.album =
          data['album_name']?.toString() ??
          data['album_title']?.toString() ??
          track.album;
      track.cover =
          _validHttpUrl(data['album_pic']) ??
          _validHttpUrl(data['singer_pic']) ??
          track.cover;
      track.audioUrl = best.url ?? track.audioUrl;
      track.lrc =
          data['song_lyric']?.toString() ??
          data['lyric']?.toString() ??
          track.lrc;
      track.quality = best.quality ?? _inferQualityFromUrl(track.audioUrl);
      track.detailsLoaded = track.audioUrl != null;
    } catch (e) {
      debugPrint('QQ detail error: $e');
    }
  }

  /// 加载酷我详情
  Future<void> _loadKuwoDetails(Track track) async {
    try {
      final url =
          'https://kw-api.cenguigui.cn/?id=${track.songId}&type=song&level=zp&format=json';
      final response = await _dio.get(url);
      final json = _parseJsonResponse(response);

      if (json != null && json['code'] == 200 && json['data'] != null) {
        final data = json['data'];
        track.title = data['name'] ?? track.title;
        track.artist = data['artist'] ?? track.artist;
        track.album = data['album'] ?? track.album;
        track.cover = data['pic'] ?? track.cover;
        track.audioUrl = _validHttpUrl(data['url']);
        track.lrc = data['lyric'];
        track.quality = _kuwoQualityToTag(
          data['quality'],
          data['url'],
          data['level']?['actual'],
        );
        track.detailsLoaded = track.audioUrl != null;
      }
    } catch (e) {
      debugPrint('Kuwo detail error: $e');
    }
  }

  Future<void> _loadJooxDetails(Track track) async {
    try {
      final keyword = (track.keyword ?? track.title).trim();
      final index = track.displayIndex > 0 ? track.displayIndex : 1;
      final url =
          'https://apicx.asia/api/joox_music?msg=${Uri.encodeComponent(keyword)}&n=$index&token=${Uri.encodeComponent(_jooxToken)}&br=$_jooxBitrate';
      final response = await _dio.get(url);
      final json = _parseJsonResponse(response);
      if (json is! Map || json['code'] != 200 || json['data'] is! Map) return;

      final data = Map<String, dynamic>.from(json['data'] as Map);
      final links = data['播放链接'] is Map
          ? Map<String, dynamic>.from(data['播放链接'] as Map)
          : const <String, dynamic>{};
      final best = await _pickJooxAudio(links);

      track.title = data['歌曲名称']?.toString() ?? track.title;
      track.artist = data['歌手']?.toString() ?? track.artist;
      track.album = data['专辑']?.toString() ?? track.album;
      track.audioUrl = best.url ?? track.audioUrl;
      track.lrc = data['歌词内容']?.toString() ?? track.lrc;
      track.quality = best.quality ?? _inferQualityFromUrl(track.audioUrl);
      track.detailsLoaded = track.audioUrl != null;
    } catch (e) {
      debugPrint('JOOX detail error: $e');
    }
  }

  /// 从URL加载歌词
  Future<void> _loadLrcFromUrl(Track track) async {
    if (track.lrcUrl == null) return;
    try {
      final response = await _dio.get(track.lrcUrl!);
      final data = response.data;
      if (data is String) {
        try {
          final json = jsonDecode(data);
          track.lrc = _extractLyric(json) ?? data;
        } catch (_) {
          track.lrc = data;
        }
      } else {
        track.lrc = _extractLyric(data);
      }
    } catch (e) {
      debugPrint('Load lrc error: $e');
    }
  }

  Future<String?> _resolveQQSongMid(Track track, String keyword) async {
    final existing = track.songId?.trim() ?? '';
    if (existing.isNotEmpty &&
        RegExp(r'^[a-zA-Z0-9]{10,}$').hasMatch(existing) &&
        RegExp(r'[a-zA-Z]').hasMatch(existing)) {
      return existing;
    }

    final url =
        'https://tang.api.s01s.cn/music_open_api.php?msg=${Uri.encodeComponent(keyword)}&type=json';
    final response = await _dio.get(url);
    final json = _parseJsonResponse(response);
    final data = json is List
        ? json
        : json is Map && json['data'] is List
        ? json['data'] as List
        : const [];
    if (data.isEmpty) return null;

    final normalizedTitle = _normalizeText(track.title);
    final normalizedArtist = _normalizeText(track.artist);
    for (final value in data) {
      final item = Map<String, dynamic>.from(value as Map);
      if (_normalizeText(item['song_title']) == normalizedTitle &&
          _normalizeText(item['singer_name']).contains(normalizedArtist)) {
        return item['song_mid']?.toString();
      }
    }

    final index = (track.qqIndex ?? track.displayIndex) - 1;
    final fallback = data[index.clamp(0, data.length - 1)] as Map;
    return fallback['song_mid']?.toString();
  }

  _ResolvedAudio _pickQQAudio(Map<String, dynamic> data) {
    final compatibilityOrder = <(String, String)>[
      ('song_play_url_hq', 'hq'),
      ('song_play_url_standard', 'normal'),
      ('song_play_url', 'normal'),
      ('song_play_url_fq', 'normal'),
      ('song_play_url_sq', 'lossless'),
      ('song_play_url_pq', 'lossless'),
      ('song_play_url_accom', 'hq'),
    ];
    final qualityOrder = <(String, String)>[
      ('song_play_url_sq', 'lossless'),
      ('song_play_url_pq', 'lossless'),
      ('song_play_url_accom', 'hq'),
      ('song_play_url_hq', 'hq'),
      ('song_play_url_standard', 'normal'),
      ('song_play_url_fq', 'normal'),
      ('song_play_url', 'normal'),
    ];
    final candidates =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? compatibilityOrder
        : qualityOrder;

    for (final candidate in candidates) {
      final url = _validHttpUrl(data[candidate.$1]);
      if (url != null) return _ResolvedAudio(url, candidate.$2);
    }
    return const _ResolvedAudio(null, null);
  }

  Future<_ResolvedAudio> _pickJooxAudio(Map<String, dynamic> links) async {
    final compatibilityOrder = <String>[
      'AAC 192',
      'MP3 320',
      'MP3 128',
      'AAC 96',
      'OGG 320',
      '无损FLAC',
      'Hi-Res无损',
      '母带无损',
      'Atmos全景声',
    ];
    final qualityOrder = <String>[
      'Atmos全景声',
      '无损FLAC',
      'Hi-Res无损',
      '母带无损',
      'OGG 320',
      'MP3 320',
      'AAC 192',
      'OGG 192',
      'MP3 128',
      'AAC 96',
      'AAC 48',
    ];
    final names = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? compatibilityOrder
        : qualityOrder;

    for (final name in names) {
      final url = _validHttpUrl(links[name]);
      if (url == null || !await _probeAudioUrl(url)) continue;
      final quality =
          RegExp(
            r'母带|无损|flac|hi-res|atmos',
            caseSensitive: false,
          ).hasMatch(name)
          ? 'lossless'
          : name.contains('320') || name.contains('192')
          ? 'hq'
          : 'normal';
      return _ResolvedAudio(url, quality);
    }
    return const _ResolvedAudio(null, null);
  }

  Future<bool> _probeAudioUrl(String url) async {
    bool validStatus(int? status) =>
        status != null && status >= 200 && status < 400;
    final options = Options(
      responseType: ResponseType.stream,
      followRedirects: true,
      validateStatus: (status) => status != null && status < 500,
      receiveTimeout: const Duration(seconds: 4),
    );
    try {
      final response = await _dio.head(url, options: options);
      if (validStatus(response.statusCode)) return true;
    } catch (_) {
      // 部分 CDN 不支持 HEAD，继续尝试一个字节的 GET。
    }
    try {
      final response = await _dio.get(
        url,
        options: options.copyWith(headers: {'Range': 'bytes=0-0'}),
      );
      return validStatus(response.statusCode);
    } catch (_) {
      return false;
    }
  }

  String _queryParameter(dynamic rawUrl, String key) {
    final value = rawUrl?.toString() ?? '';
    if (value.isEmpty) return '';
    try {
      return Uri.parse(value).queryParameters[key] ?? '';
    } catch (_) {
      final match = RegExp('[?&]$key=([^&]+)').firstMatch(value);
      return match == null ? '' : Uri.decodeComponent(match.group(1)!);
    }
  }

  String? _validHttpUrl(dynamic value) {
    final raw = value?.toString().trim() ?? '';
    if (raw.isEmpty) return null;
    final uri = Uri.tryParse(raw);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return null;
    }
    return uri.scheme == 'http'
        ? uri.replace(scheme: 'https').toString()
        : uri.toString();
  }

  String _normalizeText(dynamic value) =>
      (value?.toString() ?? '').toLowerCase().replaceAll(RegExp(r'\s+'), '');

  String? _extractLyric(dynamic json) {
    if (json is String) return json;
    if (json is! Map) return null;
    final direct = json['lrc'] ?? json['lyric'];
    if (direct is String) return direct;
    final data = json['data'];
    if (data is String) return data;
    if (data is Map) {
      final nested = data['lrc'] ?? data['lyric'];
      if (nested is String) return nested;
    }
    return null;
  }

  /// 根据音频URL后缀推断音质
  String _inferQualityFromUrl(String? url) {
    if (url == null || url.isEmpty) return 'normal';
    final s = url.toLowerCase();
    // 无损格式
    if (s.contains('.flac') ||
        s.contains('.ape') ||
        s.contains('.wav') ||
        s.contains('.dsd') ||
        s.contains('.alac')) {
      return 'lossless';
    }
    // 高码率MP3也算高品质
    if (s.contains('320') || s.contains('/hq/') || s.contains('sq')) {
      return 'hq';
    }
    return 'normal';
  }

  /// 酷我音质标签转换
  String _kuwoQualityToTag(dynamic quality, dynamic url, dynamic actualLevel) {
    final s1 = (quality ?? '').toString().toLowerCase();
    final s2 = (url ?? '').toString().toLowerCase();
    final s3 = (actualLevel ?? '').toString().toLowerCase();

    if (s3 == 'zp' || s3 == 'lossless') return 'lossless';
    if (RegExp(r'flac|lossless|无损|超高').hasMatch(s1)) return 'lossless';
    if (s2.endsWith('.flac') || s2.contains('.flac?')) return 'lossless';
    return 'normal';
  }

  /// 交错排序各平台结果
  List<Track> _interleaveResults(List<Track> results) {
    final grouped = <String, List<Track>>{
      'netease': [],
      'qq': [],
      'kuwo': [],
      'joox': [],
    };

    for (final track in results) {
      grouped[track.source]?.add(track);
    }

    // 各组按displayIndex排序
    for (final key in grouped.keys) {
      grouped[key]!.sort((a, b) => a.displayIndex.compareTo(b.displayIndex));
    }

    // 交错合并（优先级：网易云 > QQ > 酷我 > JOOX）
    final order = ['netease', 'qq', 'kuwo', 'joox'];
    final indices = <String, int>{'netease': 0, 'qq': 0, 'kuwo': 0, 'joox': 0};
    final output = <Track>[];

    bool added = true;
    while (added) {
      added = false;
      for (final source in order) {
        final list = grouped[source]!;
        final idx = indices[source]!;
        if (idx < list.length) {
          output.add(list[idx]);
          indices[source] = idx + 1;
          added = true;
        }
      }
    }

    return output;
  }

  /// 获取排行榜数据 (Apple Music RSS)
  /// type: hot=华语, new=欧美, soaring=日本, original=韩国
  Future<Map<String, dynamic>?> getSongChart(String type) async {
    String chartName;
    String region;
    switch (type) {
      case 'hot':
        chartName = '华语流行热歌';
        region = 'tw'; // 修改为台湾区以获取完整华语歌单
        break;
      case 'new':
        chartName = '欧美热门单曲';
        region = 'us';
        break;
      case 'soaring':
        chartName = '日本公信热歌';
        region = 'jp';
        break;
      case 'original':
        chartName = '韩国KPop热门';
        region = 'kr';
        break;
      default:
        chartName = '全球热门单曲';
        region = 'us';
    }

    try {
      final url = 'https://itunes.apple.com/$region/rss/topsongs/limit=50/json';
      final response = await _dio.get(url);
      final json = _parseJsonResponse(response);

      if (json != null &&
          json['feed'] != null &&
          json['feed']['entry'] != null) {
        return _parseAppleChartData(json['feed']['entry'], chartName);
      }
    } catch (e) {
      debugPrint('Get Apple chart $type error: $e');
    }

    // 万一所有的 Apple 接口或者网络都不通，Fallback logic
    debugPrint('Using fallback data for chart: $type');
    final fallbackJson = kChartFallbackData[type];
    if (fallbackJson != null && fallbackJson['data'] != null) {
      return _parseOldChartData(fallbackJson['data'], chartName);
    }

    return null;
  }

  /// 解析苹果 RSS 热榜数据
  Map<String, dynamic> _parseAppleChartData(
    dynamic entryList,
    String chartName,
  ) {
    final songs = <Map<String, dynamic>>[];

    final items = entryList is List ? entryList : [entryList];
    for (final item in items) {
      String title = item['im:name']?['label']?.toString() ?? '未知歌曲';
      String artist = item['im:artist']?['label']?.toString() ?? '未知歌手';
      String collectionName =
          item['im:collection']?['im:name']?['label']?.toString() ?? '';

      String cover = '';
      if (item['im:image'] is List && (item['im:image'] as List).isNotEmpty) {
        // Apple 返回的一般有三张图片 55x55 60x60 170x170 取最大或者直接拿原图
        cover = (item['im:image'] as List).last['label']?.toString() ?? '';
        // 可以将封面 url 替换为高清版本（把 170x170bb 替换为更大的 600x600bb）
        cover = cover.replaceAll('170x170bb', '600x600bb');
        cover = cover.replaceAll('55x55bb', '600x600bb');
      }

      songs.add({
        'id': '${title}_$artist',
        'title': title,
        'artist': artist,
        'album': collectionName,
        'cover': cover,
        'duration': 0,
        'url': null,
      });
    }

    return {'name': chartName, 'songs': songs};
  }

  /// 解析老旧的备用本地图表数据
  Map<String, dynamic> _parseOldChartData(dynamic data, String fallbackName) {
    final songs = <Map<String, dynamic>>[];

    if (data['songs'] is List) {
      for (final item in data['songs']) {
        songs.add({
          'id': item['id']?.toString(),
          'title': item['name']?.toString() ?? 'Unknown',
          'artist': item['artistsname']?.toString() ?? 'Unknown',
          'album': item['album']?.toString() ?? '',
          'cover': item['picurl']?.toString() ?? '',
          'duration': item['duration'] is int ? item['duration'] : 0,
          'url': item['url']?.toString(),
        });
      }
    }

    return {
      'name': data['listName']?.toString() ?? fallbackName,
      'songs': songs,
    };
  }
}

class _ResolvedAudio {
  const _ResolvedAudio(this.url, this.quality);

  final String? url;
  final String? quality;
}

/// 在 Dio 检查 MIME 类型之前兼容第三方接口多余的结尾分号。
class _MusicResponseTransformer extends FusedTransformer {
  @override
  Future<dynamic> transformResponse(
    RequestOptions options,
    ResponseBody responseBody,
  ) {
    final values = responseBody.headers[Headers.contentTypeHeader];
    if (values != null) {
      responseBody.headers[Headers.contentTypeHeader] = [
        for (final value in values) value.replaceFirst(RegExp(r'(;\s*)+$'), ''),
      ];
    }
    return super.transformResponse(options, responseBody);
  }
}
