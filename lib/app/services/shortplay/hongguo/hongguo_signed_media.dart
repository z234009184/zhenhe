// SPDX-License-Identifier: GPL-3.0-only
//
// 移植自 hongguo-drama `src/native/app-source.js`（GPL-3.0-only），
// 来源与修改说明见 `hongguo_media_codec.dart` 文件头。
//
// 本文件负责新版 App 签名请求、`fallback_api` 取流与片源校验；
// 字节级算法全部在 [HongguoMediaCodec] 中。

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../data/shortplay/shortplay_models.dart';
import '../shortplay_api.dart';
import 'hongguo_js_playback_resolver.dart';
import 'hongguo_media_codec.dart';
import 'hongguo_playback_device.dart';
import 'hongguo_playback_signature.dart';
import 'hongguo_playback_v5.dart';

/// 一次签名请求的 URL、头与请求体。
class HongguoSignedRequest {
  const HongguoSignedRequest({
    required this.url,
    required this.headers,
    required this.body,
    this.method = 'POST',
  });

  final String url;
  final Map<String, String> headers;
  final Uint8List body;
  final String method;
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
    HongguoJsPlaybackResolver? jsResolver,
    bool fallbackToDartOnJsError = true,
  }) : _dio = dio ?? _defaultClient(),
       _now = now ?? DateTime.now,
       _random = random ?? HongguoMediaRandom(),
       _processStarted =
           processStarted ?? (now ?? DateTime.now)().millisecondsSinceEpoch,
       _processNonce = processNonce ?? _randomNonce(),
       _identityProvider = identityProvider,
       _jsResolver = jsResolver,
       _fallbackToDartOnJsError = fallbackToDartOnJsError;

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
  final HongguoJsPlaybackResolver? _jsResolver;
  final bool _fallbackToDartOnJsError;
  late final HongguoPlaybackDevice _playbackDevice = HongguoPlaybackDevice(
    dio: _dio,
  );

  Future<HongguoPlaybackIdentity> _identity({
    HongguoPlaybackIdentity? rejected,
    required CancelToken cancelToken,
  }) =>
      _identityProvider?.call(rejected: rejected) ??
      _playbackDevice.register(cancelToken: cancelToken);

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

  /// 播放接口 UA：与参考项目 `PLAYBACK_UA` 一致。
  static const playbackUserAgent =
      'com.phoenix.read/74332 (Linux; U; Android 16; zh_CN; 25053RT47C; '
      'Build/BP2A.250605.031.A3; Cronet/TTNetVersion:04657795 2026-01-23 '
      'QuicVersion:c67e9834 2025-09-08)';

  static const playerUserAgent =
      'com.phoenix.read/73932 (Linux; U; Android 12; zh_CN_#Hans; PGT-AN10; '
      'Build/V417IR;tt-ok/3.12.13.20)';

  static const playerApi =
      'https://api5-normal-sinfonlineb.fqnovel.com/novel/player/multi_video_model/player/v1';
  static const playerAlternateApi =
      'https://api5-normal-sinfonlinea.fqnovel.com/novel/player/multi_video_model/player/v1';

  /// 组装播放请求。
  ///
  /// [videoId] 非空时使用 v5 `player/v1` gzip POST（上游当前可用的协议），
  /// [alternate] 切到备用 API 域名；为空时退回旧 `multi_video_model/v1` 签名。
  HongguoSignedRequest playbackRequest(
    String payload,
    HongguoPlaybackIdentity identity, {
    String? videoId,
    bool alternate = false,
  }) {
    if (videoId != null) {
      final body = Uint8List.fromList(gzip.encode(utf8.encode(payload)));
      final signed = HongguoPlaybackV5.sign(
        base: alternate ? playerAlternateApi : playerApi,
        values: {
          'aid': '8662',
          'app_name': 'novelread',
          'version_code': '74332',
          'version_name': '7.4.3.32',
          'channel': 'vivo_8662_64',
          'device_platform': 'android',
          'device_type': 'PGT-AN10',
          'os_version': '12',
          'update_version_code': '74332',
          'iid': identity.installId,
          'cdid': identity.cdid,
          'device_id': identity.deviceId,
        },
        body: body,
        nowMs: _now().millisecondsSinceEpoch,
      );
      return HongguoSignedRequest(
        url: signed.url,
        headers: {
          'User-Agent': playerUserAgent,
          'Accept': 'application/json',
          'Content-Type': 'application/json; charset=utf-8',
          'Content-Encoding': 'gzip',
          ...signed.headers,
        },
        body: body,
      );
    }
    final versionCode = '74332';
    final versionName = '7.4.3.32';
    final device = <String, String>{
      ...HongguoMediaCodec.device,
      'version_code': versionCode,
      'version_name': versionName,
      'manifest_version_code': versionCode,
      'update_version_code': versionCode,
      'pv_player': versionCode,
      'device_id': identity.deviceId,
      'iid': identity.installId,
      'cdid': identity.cdid,
    };
    final body = Uint8List.fromList(gzip.encode(utf8.encode(payload)));
    final nowMs = _now().millisecondsSinceEpoch;
    final khronos = nowMs ~/ 1000;
    final query = HongguoMediaCodec.pythonUrlEncode({
      ...device,
      'ts': '$khronos',
      '_rticket': '$nowMs',
    });
    final url = '${HongguoMediaCodec.videoApi}?$query';
    final signature = HongguoPlaybackSignature.sign(
      query: query,
      body: body,
      seconds: khronos,
      randomField: ByteData.sublistView(
        _random.bytes(4),
      ).getInt32(0, Endian.little),
      ladonRandom: _random.bytes(4),
    );
    final headers = <String, String>{
      'User-Agent': playbackUserAgent,
      'Accept': 'application/json; charset=utf-8,application/x-protobuf',
      'Content-Type': 'application/json; charset=UTF-8',
      'Content-Encoding': 'gzip',
      'passport-sdk-version': '5051452',
      'x-ss-dp': HongguoMediaCodec.aid,
      'sdk-version': '2',
      'x-xs-from-web': '0',
      ...signature,
      'x-tt-dt': '',
      'x-tt-store-region': 'cn',
      'x-tt-store-region-src': 'did',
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
    if (_jsResolver != null) {
      try {
        return await _jsResolver.resolve(
          vid,
          definition: definition,
          cancelToken: cancelToken,
        );
      } on DioException catch (error) {
        if (CancelToken.isCancel(error)) rethrow;
        if (!_fallbackToDartOnJsError) rethrow;
      } catch (_) {
        if (!_fallbackToDartOnJsError) rethrow;
      }
      _checkCancel(cancelToken);
    }
    final payload = jsonEncode({
      'biz_param': {
        'detail_page_version': 0,
        'device_level': 3,
        'disable_digg_stat': false,
        'disable_video_relate_book': false,
        'need_all_video_definition': true,
        'need_mp4_align': false,
        'use_os_player': false,
        'use_server_dns': false,
        'video_platform': 1024,
      },
      'mixed_video_id_map': {
        '1004': [vid],
      },
      'dr_scene': 'player',
    });
    // 播放身份可能只能使用一次：每次取流都注册新身份（与参考项目 5.4+ 一致）。
    final identity = await _identity(cancelToken: cancelToken);
    _checkCancel(cancelToken);
    final requestToken = CancelToken();
    var disposed = false;
    var timedOut = false;
    cancelToken.whenCancel.then((error) {
      if (!disposed) requestToken.cancel(error);
    });
    final deadline = _now().add(const Duration(seconds: 12));
    final timer = Timer(const Duration(seconds: 12), () {
      timedOut = true;
      requestToken.cancel();
    });
    try {
      return await _fetchModel(
        vid,
        payload,
        identity,
        definition,
        requestToken,
        deadline,
      );
    } on _EmptyPlaybackResponse {
      throw const ShortplayApiException('解析：播放接口返回空数据，请稍后重试');
    } on DioException {
      _checkCancel(cancelToken);
      if (timedOut) throw const ShortplayApiException('解析：片源请求超时');
      rethrow;
    } finally {
      disposed = true;
      timer.cancel();
    }
  }

  Future<ShortplayMediaSource> _fetchModel(
    String vid,
    String payload,
    HongguoPlaybackIdentity identity,
    String? definition,
    CancelToken cancelToken,
    DateTime deadline,
  ) async {
    Map<String, dynamic> response;
    for (var attempt = 0; ; attempt++) {
      // 依次尝试 v5 主域名、v5 备用域名；仍为空包才允许一次旧 POST 恢复。
      final signed = playbackRequest(
        payload,
        identity,
        videoId: attempt < 2 ? vid : null,
        alternate: attempt == 1,
      );
      try {
        response = await _requestJson(
          signed.url,
          method: signed.method,
          headers: {...signed.headers, if (attempt > 0) 'Connection': 'close'},
          data: signed.body,
          deadline: deadline,
          domains: _apiDomains,
          cancelToken: cancelToken,
        );
        break;
      } on _EmptyPlaybackResponse {
        if (attempt >= 2 || deadline.difference(_now()).inMilliseconds < 1000) {
          throw const ShortplayApiException('解析：播放接口返回空数据，请稍后重试');
        }
        if (attempt == 0) continue;
        if (deadline.difference(_now()).inMilliseconds >= 8000) {
          try {
            identity = await _identity(
              rejected: identity,
              cancelToken: cancelToken,
            );
          } on HongguoPlaybackRegistrationException catch (error) {
            if (error.rejected) rethrow;
          } on ShortplayApiException {
            // 临时注册失败仍保留原身份，明确拒绝或取消则停止恢复。
          }
        }
        if (deadline.difference(_now()).inMilliseconds < 1500) {
          throw const ShortplayApiException('解析：片源请求超时');
        }
        _checkCancel(cancelToken);
        // 与上游一致限制恢复请求节奏；取消时立即退出并清理计时器。
        final ready = Completer<void>();
        final pause = Timer(const Duration(seconds: 1), ready.complete);
        try {
          await Future.any<void>([
            ready.future,
            cancelToken.whenCancel.then<void>((error) => throw error),
          ]);
        } finally {
          pause.cancel();
        }
        _checkCancel(cancelToken);
      }
    }
    if (_number(response['Code'] ?? response['code'] ?? 0) != 0) {
      throw const ShortplayApiException('解析：接口暂未提供本集播放信息');
    }
    final data = _map(response['data']);
    final entries = _map(data['1004'] ?? data['video_model_data'] ?? data);
    final entry = _map(entries[vid]);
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
    final inline = model['video_list'];
    final hasInline =
        (inline is List && inline.isNotEmpty) ||
        (inline is Map && inline.isNotEmpty);
    Future<Map<String, dynamic>> readFallback() async {
      final fallback = _parseFallback(model['fallback_api']);
      if (fallback.isEmpty) {
        throw const ShortplayApiException('解析：App 接口未返回本集片源地址');
      }
      final outer = await _requestJson(
        fallback,
        headers: {'User-Agent': HongguoMediaCodec.videoUserAgent},
        domains: _apiDomains,
        cancelToken: cancelToken,
        deadline: deadline,
      );
      final videoInfo = _map(outer['video_info']);
      if (_number(outer['Code'] ?? outer['code'] ?? 0) != 0 ||
          _number(videoInfo['Code'] ?? videoInfo['code'] ?? 0) != 0) {
        throw const ShortplayApiException('解析：接口暂未提供本集播放信息');
      }
      return _map(videoInfo['data']);
    }

    if (!hasInline) {
      return _parseModel(await readFallback(), definition, cancelToken);
    }
    try {
      return await _parseModel(
        _map(model),
        definition,
        cancelToken,
        requireEncryption: true,
      );
    } on _IncompleteEncryptionMetadata catch (error) {
      final duration = double.tryParse(_text(model['video_duration'])) ?? 0;
      if (model['video_id'] is! String ||
          _text(model['video_id']).isEmpty ||
          !duration.isFinite ||
          duration <= 0 ||
          error.minimumPixels <= 0 ||
          _parseFallback(model['fallback_api']).isEmpty) {
        throw const ShortplayApiException('解析：本集片源缺少有效解密信息');
      }
      final info = await readFallback();
      final fallbackDuration =
          double.tryParse(_text(info['video_duration'])) ?? 0;
      if (info['video_id'] != model['video_id'] ||
          !fallbackDuration.isFinite ||
          fallbackDuration <= 0 ||
          (fallbackDuration - duration).abs() > 0.5) {
        throw const ShortplayApiException('解析：备用片源编号或完整时长无法确认');
      }
      try {
        return await _parseModel(
          info,
          definition,
          cancelToken,
          requireEncryption: true,
          minimumPixels: error.minimumPixels,
        );
      } on _IncompleteEncryptionMetadata {
        throw const ShortplayApiException('解析：备用片源缺少有效解密信息');
      }
    }
  }

  Future<ShortplayMediaSource> _parseModel(
    Map<String, dynamic> info,
    String? definition,
    CancelToken cancelToken, {
    bool requireEncryption = false,
    int minimumPixels = 0,
  }) async {
    if (info.isEmpty) {
      throw const ShortplayApiException('解析：App 接口未返回本集片源模型');
    }
    final rows = _rows(info).where((row) {
      if (minimumPixels <= 0) return true;
      final dimensions = _dimensions(row.item, _map(row.item['video_meta']));
      return min(dimensions.$1, dimensions.$2) >= minimumPixels;
    }).toList();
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
    // 内联/补全模型不能因最佳档缺密钥而静默降档；交给受校验的 fallback。
    final matches = definition == null || definition.isEmpty
        ? requireEncryption
              ? rows.where((row) => row.pixels >= rows.first.pixels).toList()
              : rows
        : rows.where((row) => row.quality == definition).toList();
    if (matches.isEmpty) {
      throw const ShortplayApiException('本集暂无所选清晰度，请选择可用档位');
    }
    var incompleteEncryption = false;
    for (final row in matches) {
      _checkCancel(cancelToken);
      final spade = _spade(row.item);
      final encrypt =
          _map(row.item['encrypt_info'])['encrypt'] ?? row.item['encrypt'];
      if (requireEncryption &&
          spade.isEmpty &&
          ![false, 0, '0', 'false'].contains(encrypt)) {
        if (encrypt == null) incompleteEncryption = true;
        continue;
      }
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
    if (incompleteEncryption) {
      final size = _dimensions(
        matches.first.item,
        _map(matches.first.item['video_meta']),
      );
      throw _IncompleteEncryptionMetadata(min(size.$1, size.$2));
    }
    throw const ShortplayApiException('解析：本集片源地址或密钥无法解析');
  }

  String _spade(Map<String, dynamic> item) => _text(item['spade_a']).isNotEmpty
      ? _text(item['spade_a'])
      : _text(_map(item['encrypt_info'])['spade_a']);

  Future<(Uri, String)?> _resolveRow(_MediaRow row, Uint8List? keySeed) async {
    final spade = _spade(row.item);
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
    required DateTime deadline,
  }) async {
    var current = url;
    for (var redirects = 0; redirects < 4; redirects++) {
      _checkCancel(cancelToken);
      final uri = _checkedUri(current, domains);
      if (uri == null) {
        throw const ShortplayApiException('解析：接口返回了不受支持的服务地址');
      }
      final remaining = deadline.difference(_now());
      if (remaining <= Duration.zero) {
        throw const ShortplayApiException('解析：片源请求超时');
      }
      final Response<String> response;
      try {
        response = await _dio.request<String>(
          uri.toString(),
          data: data,
          cancelToken: cancelToken,
          options: Options(
            method: method,
            sendTimeout: remaining,
            receiveTimeout: remaining,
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
        // 播放签名与最终 URL 绑定，不能跟随跳转后转发旧签名。
        final signed = headers.keys.any(
          (key) => key.toLowerCase() == 'x-argus',
        );
        if (method == 'POST' ||
            signed ||
            location == null ||
            location.isEmpty) {
          throw const ShortplayApiException('解析：接口发生不支持的跳转');
        }
        current = uri.resolve(location).toString();
        continue;
      }
      if (status != 200) {
        throw ShortplayApiException('解析：App 片源请求失败（HTTP $status）');
      }
      final text = response.data ?? '';
      if (text.trim().isEmpty) {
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

  void dispose() {
    _jsResolver?.dispose();
    _dio.close(force: true);
  }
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

class _IncompleteEncryptionMetadata implements Exception {
  const _IncompleteEncryptionMetadata(this.minimumPixels);
  final int minimumPixels;
}
