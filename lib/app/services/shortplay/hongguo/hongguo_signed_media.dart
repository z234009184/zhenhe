// SPDX-License-Identifier: GPL-3.0-only
//
// 移植自 hongguo-drama `src/native/app-source.js`（GPL-3.0-only），
// 来源与修改说明见 `hongguo_media_codec.dart` 文件头。
//
// 本文件负责新版 App 签名请求、`fallback_api` 取流与片源校验；
// 字节级算法全部在 [HongguoMediaCodec] 中。

import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../data/shortplay/shortplay_models.dart';
import '../shortplay_api.dart';
import 'hongguo_media_codec.dart';
import 'hongguo_playback_device.dart';

/// 一次签名请求的 URL、头与请求体。
class HongguoSignedRequest {
  const HongguoSignedRequest({
    required this.url,
    required this.headers,
    required this.body,
  });

  final String url;
  final Map<String, String> headers;
  final Uint8List body;
}

/// 红果新版 App 取流：`multi_video_model/v1` + `fallback_api`。
class HongguoSignedMedia {
  HongguoSignedMedia({
    Dio? dio,
    DateTime Function()? now,
    HongguoMediaRandom? random,
    String? processNonce,
    int? processStarted,
    Future<HongguoPlaybackIdentity> Function({
      HongguoPlaybackIdentity? rejected,
    })?
    identityProvider,
  }) : _dio = dio ?? _defaultClient(),
       _now = now ?? DateTime.now,
       _random = random ?? HongguoMediaRandom(),
       _processStarted =
           processStarted ?? (now ?? DateTime.now)().millisecondsSinceEpoch,
       _processNonce = processNonce ?? _randomNonce(),
       _identityProvider = identityProvider;

  static const _apiDomains = ['fqnovel.com', 'snssdk.com'];
  static const _mediaDomains = [
    'qznovelvod.com',
    'fqnovelvod.com',
    'douyinvod.com',
  ];
  static final _definition = RegExp(r'^[0-9]{3,4}p$');

  final Dio _dio;
  final DateTime Function() _now;
  final HongguoMediaRandom _random;
  final String _processNonce;
  final int _processStarted;
  final Future<HongguoPlaybackIdentity> Function({
    HongguoPlaybackIdentity? rejected,
  })?
  _identityProvider;
  late final HongguoPlaybackDevice _playbackDevice = HongguoPlaybackDevice(
    dio: _dio,
  );

  Future<HongguoPlaybackIdentity> _identity({
    HongguoPlaybackIdentity? rejected,
  }) =>
      _identityProvider?.call(rejected: rejected) ??
      _playbackDevice.resolve(rejected: rejected);

  static Dio _defaultClient() => Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 12),
      sendTimeout: const Duration(seconds: 12),
      followRedirects: false,
      extra: const {'sensitive': true},
    ),
  );

  static String _randomNonce() {
    final bytes = Uint8List.fromList(
      List<int>.generate(18, (_) => Random.secure().nextInt(256)),
    );
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  /// 组装 `multi_video_model/v1` 的签名请求。
  HongguoSignedRequest signedVideoRequest(String payload) {
    final device = <String, String>{
      ...HongguoMediaCodec.device,
      'iid': _localId(),
      'device_id': _localId(),
    };
    final khronos = _now().millisecondsSinceEpoch ~/ 1000;
    final ticketBase = _now().millisecondsSinceEpoch;
    final body = Uint8List.fromList(utf8.encode(payload));
    var query = '';
    var url = '';
    var requestTicket = ticketBase;
    // branch 1 的签名变体服务端不认：抖动 _rticket 最多尝试 32 个偏移。
    for (var offset = 0; offset < 32; offset++) {
      requestTicket = ticketBase + offset;
      final values = <String, String>{
        ...device,
        'ts': '$khronos',
        '_rticket': '$requestTicket',
      };
      query = HongguoMediaCodec.pythonUrlEncode(values);
      url = '${HongguoMediaCodec.videoApi}?$query';
      if (HongguoMediaCodec.branchOf(url, body, khronos) != 1) break;
    }
    final random = (_random.nextDouble() * 65536).floor();
    final headers = <String, String>{
      'User-Agent': HongguoMediaCodec.videoUserAgent,
      'Accept': 'application/json; charset=utf-8,application/x-protobuf',
      'Content-Type': 'application/json; charset=UTF-8',
      'x-xs-from-web': '0',
      'x-ss-req-ticket': '$requestTicket',
      'x-tt-request-tag': 't=0;n=0',
      'sdk-version': '2',
      'passport-sdk-version': '50561',
      'x-vc-bdturing-sdk-version': '3.7.2.cn',
      'x-ss-stub': HongguoMediaCodec.md5HexUpper(body),
      'x-gorgon': HongguoMediaCodec.xGorgon(query, body, khronos, random),
      'x-khronos': '$khronos',
      'x-ladon': base64.encode(_be32(khronos)),
      'x-argus': base64.encode(_le32(khronos)),
      'x-helios': HongguoMediaCodec.helios(
        khronos,
        (_random.nextDouble() * 0x100000000).floor(),
      ),
      'x-medusa': HongguoMediaCodec.buildMedusa(
        url: url,
        body: body,
        khronos: khronos,
        deviceId: device['device_id']!,
        versionName: HongguoMediaCodec.versionName,
        nowMs: _now().millisecondsSinceEpoch,
        processNonce: _processNonce,
        processStarted: _processStarted,
        nextDouble: _random.nextDouble,
      ),
      'x-tt-dt': '',
    };
    return HongguoSignedRequest(url: url, headers: headers, body: body);
  }

  /// 解析单集片源；返回带全部清晰度列表的 [ShortplayMediaSource]。
  Future<ShortplayMediaSource> fetchAppPlayUrl(
    String vid, {
    String? definition,
    required CancelToken cancelToken,
  }) async {
    if (!RegExp(r'^[0-9]{1,30}$').hasMatch(vid)) {
      throw const ShortplayApiException('解析：分集编号无效');
    }
    _checkCancel(cancelToken);
    final payload = jsonEncode({
      'biz_param': {
        'detail_page_version': 0,
        'device_level': 3,
        'disable_digg_stat': false,
        'need_all_video_definition': true,
        'need_mp4_align': false,
        'use_os_player': false,
        'use_server_dns': false,
        'video_platform': 1024,
      },
      'mixed_video_id_map': {
        '1004': [vid],
      },
    });
    var identity = await _identity();
    _checkCancel(cancelToken);
    Map<String, dynamic> response;
    for (var attempt = 0; ; attempt++) {
      final query = HongguoMediaCodec.pythonUrlEncode({
        ...HongguoMediaCodec.device,
        'device_id': identity.deviceId,
        'iid': identity.installId,
        'cdid': identity.cdid,
        '_rticket': '${_now().millisecondsSinceEpoch}',
      });
      try {
        response = await _requestJson(
          '${HongguoMediaCodec.videoApi}?$query',
          method: 'POST',
          headers: const {
            'User-Agent':
                'com.phoenix.read/71532 (Linux; U; Android 9; SM-N9860; Build/PQ3A.190705.10241111;tt-ok/3.12.13.20)',
            'Accept': 'application/json; charset=utf-8,application/x-protobuf',
            'Content-Type': 'application/json; charset=UTF-8',
          },
          data: utf8.encode(payload),
          domains: _apiDomains,
          cancelToken: cancelToken,
        );
        break;
      } on _EmptyPlaybackResponse {
        if (attempt > 0) {
          throw const ShortplayApiException('解析：播放接口返回空数据，请稍后重试');
        }
        final renewed = await _identity(rejected: identity);
        _checkCancel(cancelToken);
        if (identical(renewed, identity)) {
          throw const ShortplayApiException('解析：播放接口返回空数据，请稍后重试');
        }
        identity = renewed;
      }
    }
    if (_number(response['Code'] ?? response['code'] ?? 0) != 0) {
      throw const ShortplayApiException('解析：接口暂未提供本集播放信息');
    }
    final data = _map(response['data']);
    final entry = _map(data[vid]);
    var model = entry['video_model'];
    if (model is String) {
      model = _tryJson(model);
    }
    if (model is! Map) {
      throw ShortplayApiException(
        entry['video_model'] is String
            ? '解析：App 返回的片源模型无效'
            : '解析：App 接口未返回所选分集',
      );
    }
    Map<String, dynamic> info;
    final inline = model['video_list'];
    if (inline is List && inline.isNotEmpty) {
      info = Map<String, dynamic>.from(model);
    } else {
      final fallback = _parseFallback(model['fallback_api']);
      if (fallback.isEmpty) {
        throw const ShortplayApiException('解析：App 接口未返回本集片源地址');
      }
      _checkCancel(cancelToken);
      final outer = await _requestJson(
        fallback,
        headers: {'User-Agent': HongguoMediaCodec.videoUserAgent},
        domains: _apiDomains,
        cancelToken: cancelToken,
      );
      final videoInfo = _map(outer['video_info']);
      if (_number(outer['Code'] ?? outer['code'] ?? 0) != 0 ||
          _number(videoInfo['Code'] ?? videoInfo['code'] ?? 0) != 0) {
        throw const ShortplayApiException('解析：接口暂未提供本集播放信息');
      }
      info = _map(videoInfo['data']);
    }
    if (info.isEmpty) {
      throw const ShortplayApiException('解析：App 接口未返回本集片源模型');
    }
    final rows = _rows(info);
    if (rows.isEmpty) {
      throw const ShortplayApiException('解析：本集暂未提供兼容的 H.264/HEVC 片源');
    }
    final keySeed = _base64OrEmpty(info['key_seed']);
    final definitions =
        <String>{
          for (final row in rows)
            if (_definition.hasMatch(row.quality)) row.quality,
        }.toList()..sort(
          (left, right) => int.parse(
            right.replaceAll('p', ''),
          ).compareTo(int.parse(left.replaceAll('p', ''))),
        );
    final matches = definition == null || definition.isEmpty
        ? rows
        : rows.where((row) => row.quality == definition).toList();
    if (matches.isEmpty) {
      throw const ShortplayApiException('本集暂无所选清晰度，请选择可用档位');
    }
    for (final row in matches) {
      _checkCancel(cancelToken);
      final url = await _resolveRow(row, keySeed);
      if (url == null) continue;
      return ShortplayMediaSource(
        url: url.$1,
        keyHex: url.$2,
        codec: row.codec,
        definition: _definition.hasMatch(row.quality) ? row.quality : '',
        definitions: List.unmodifiable(definitions),
      );
    }
    throw const ShortplayApiException('解析：本集片源地址或密钥无法解析');
  }

  Future<(Uri, String)?> _resolveRow(_MediaRow row, Uint8List? keySeed) async {
    final spade = _text(row.item['spade_a']).isNotEmpty
        ? _text(row.item['spade_a'])
        : _text(_map(row.item['encrypt_info'])['spade_a']);
    String key = '';
    try {
      if (spade.isNotEmpty) key = HongguoMediaCodec.deriveContentKey(spade);
    } on FormatException {
      return null;
    }
    final candidates = <Object?>[
      row.item['main_url'],
      row.item['backup_url'],
      ...(row.item['backup_url_list'] is List
          ? row.item['backup_url_list'] as List
          : const []),
    ];
    for (final candidate in candidates) {
      final raw = _text(candidate);
      if (raw.isEmpty) continue;
      try {
        final media = keySeed != null
            ? HongguoMediaCodec.decryptSpadeUrl(raw, keySeed)
            : _cleanUrl(raw);
        final uri = _checkedUri(media, _mediaDomains);
        if (uri == null) continue;
        return (uri, key);
      } on FormatException {
        continue;
      }
    }
    return null;
  }

  /// 解析播放响应中的 `video_list`，按自动/指定清晰度排序。
  List<_MediaRow> _rows(Map<String, dynamic> info) {
    final raw = info['video_list'];
    final values = raw is Map
        ? raw.values.whereType<Map>()
        : raw is List
        ? raw.whereType<Map>()
        : const <Map>[];
    final rows = <_MediaRow>[];
    for (final value in values) {
      final item = Map<String, dynamic>.from(value);
      final meta = _map(item['video_meta']);
      final codec = _text(
        item['codec_type'] ?? meta['codec_type'],
      ).toLowerCase();
      final codecRank = const ['h264', 'avc', 'avc1'].contains(codec)
          ? 0
          : const ['hevc', 'h265', 'hvc1', 'hev1', 'bytevc1'].contains(codec)
          ? 1
          : 2;
      if (codecRank >= 2) continue;
      final quality = _text(
        item['quality_desc'] ??
            item['definition'] ??
            item['height'] ??
            item['vheight'] ??
            meta['definition'],
      );
      final dimensions = _dimensions(item, meta);
      final pixels = dimensions.$1 > 0 && dimensions.$2 > 0
          ? min(dimensions.$1, dimensions.$2)
          : int.tryParse(RegExp(r'\d+').firstMatch(quality)?.group(0) ?? '') ??
                0;
      final hasUrl =
          _text(item['main_url']).isNotEmpty ||
          _text(item['backup_url']).isNotEmpty ||
          item['backup_url_list'] is List;
      if (!hasUrl) continue;
      rows.add(
        _MediaRow(
          item: item,
          codec: codec == 'bytevc1' ? 'hevc' : codec,
          codecRank: codecRank,
          quality: quality,
          pixels: pixels,
        ),
      );
    }
    // auto：先保证编码兼容，再取最高分辨率；指定清晰度：按短边升序。
    rows.sort((left, right) {
      final codecOrder = left.codecRank.compareTo(right.codecRank);
      if (codecOrder != 0) return codecOrder;
      return right.pixels.compareTo(left.pixels);
    });
    return rows;
  }

  (int, int) _dimensions(Map<String, dynamic> item, Map<String, dynamic> meta) {
    for (final pair in [
      [item['vwidth'], item['vheight']],
      [item['width'], item['height']],
      [meta['vwidth'], meta['vheight']],
      [meta['width'], meta['height']],
    ]) {
      final width = int.tryParse(_text(pair[0])) ?? 0;
      final height = int.tryParse(_text(pair[1])) ?? 0;
      if (width > 0 && height > 0) return (width, height);
    }
    return (0, 0);
  }

  Future<Map<String, dynamic>> _requestJson(
    String url, {
    String method = 'GET',
    Map<String, String> headers = const {},
    List<int>? data,
    required List<String> domains,
    required CancelToken cancelToken,
  }) async {
    var current = url;
    for (var redirects = 0; redirects < 4; redirects++) {
      _checkCancel(cancelToken);
      final uri = _checkedUri(current, domains);
      if (uri == null) {
        throw const ShortplayApiException('解析：接口返回了不受支持的服务地址');
      }
      final Response<String> response;
      try {
        response = await _dio.request<String>(
          uri.toString(),
          data: data,
          cancelToken: cancelToken,
          options: Options(
            method: method,
            headers: headers,
            responseType: ResponseType.plain,
            followRedirects: false,
            validateStatus: (_) => true,
            extra: const {'sensitive': true},
          ),
        );
      } on DioException catch (error) {
        if (CancelToken.isCancel(error)) rethrow;
        throw ShortplayApiException(
          error.type == DioExceptionType.connectionTimeout ||
                  error.type == DioExceptionType.receiveTimeout ||
                  error.type == DioExceptionType.sendTimeout
              ? '解析：片源请求超时'
              : '解析：片源网络请求失败，请稍后重试',
        );
      }
      final status = response.statusCode ?? 0;
      if (const [301, 302, 303, 307, 308].contains(status)) {
        final location = response.headers.value('location');
        if (method == 'POST' || location == null || location.isEmpty) {
          throw const ShortplayApiException('解析：接口发生不支持的跳转');
        }
        current = uri.resolve(location).toString();
        continue;
      }
      if (status != 200) {
        throw ShortplayApiException('解析：App 片源请求失败（HTTP $status）');
      }
      final text = response.data ?? '';
      if (text.trim().isEmpty && method == 'POST') {
        throw const _EmptyPlaybackResponse();
      }
      if (text.length > 2 * 1024 * 1024) {
        throw const ShortplayApiException('解析：App 接口返回内容过大');
      }
      final decoded = _tryJson(text);
      if (decoded is! Map) {
        throw const ShortplayApiException('解析：App 接口未返回有效数据');
      }
      return Map<String, dynamic>.from(decoded);
    }
    throw const ShortplayApiException('解析：App 片源跳转次数过多');
  }

  static Uri? _checkedUri(String value, List<String> domains) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.userInfo.isNotEmpty ||
        (uri.hasPort && uri.port != 443)) {
      return null;
    }
    final host = uri.host.toLowerCase();
    final allowed = domains.any(
      (domain) => host == domain || host.endsWith('.$domain'),
    );
    return allowed ? uri : null;
  }

  static Object? _tryJson(String value) {
    try {
      return jsonDecode(value);
    } on FormatException {
      return null;
    }
  }

  static String _parseFallback(Object? value) {
    if (value is String) {
      final parsed = _tryJson(value);
      if (parsed is Map && _text(parsed['fallback_api']).isNotEmpty) {
        return _text(parsed['fallback_api']);
      }
      return value.trim();
    }
    if (value is List) return _text(value.isEmpty ? '' : value.first);
    if (value is Map) return _text(value['fallback_api']);
    return '';
  }

  static String _cleanUrl(String value) => value
      .trim()
      .replaceAll(r'\/', '/')
      .replaceAll(r'\u0026', '&')
      .replaceAll('&amp;', '&');

  static Uint8List? _base64OrEmpty(Object? value) {
    final text = _text(value);
    if (text.isEmpty) return null;
    try {
      return base64.decode(base64.normalize(text));
    } on FormatException {
      return null;
    }
  }

  static Uint8List _le32(int value) {
    final data = ByteData(4)..setUint32(0, value & 0xffffffff, Endian.little);
    return data.buffer.asUint8List();
  }

  static Uint8List _be32(int value) {
    final data = ByteData(4)..setUint32(0, value & 0xffffffff, Endian.big);
    return data.buffer.asUint8List();
  }

  static int _number(Object? value) => int.tryParse(_text(value)) ?? 0;

  static String _text(Object? value) => value?.toString().trim() ?? '';

  static Map<String, dynamic> _map(Object? value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  void _checkCancel(CancelToken token) {
    if (token.isCancelled) throw token.cancelError!;
  }

  String _localId() {
    final bytes = _random.bytes(6);
    var value = 0;
    for (final byte in bytes) {
      value = (value << 8) | byte;
    }
    return '${1000000000000000 + value}';
  }

  void dispose() => _dio.close(force: true);
}

class _EmptyPlaybackResponse implements Exception {
  const _EmptyPlaybackResponse();
}

class _MediaRow {
  const _MediaRow({
    required this.item,
    required this.codec,
    required this.codecRank,
    required this.quality,
    required this.pixels,
  });

  final Map<String, dynamic> item;
  final String codec;
  final int codecRank;
  final String quality;
  final int pixels;
}
