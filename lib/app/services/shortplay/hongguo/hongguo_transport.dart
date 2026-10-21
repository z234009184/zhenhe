import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart' as crypto;
import '../../../utils/network/http_manager.dart';
import '../shortplay_api.dart';
import 'hongguo_device.dart';
import 'hongguo_sign.dart';

/// 红果接口的传输层：设备注册、签名装配、空包换号、取消与阶段化错误。
///
/// 源站按设备号分桶，未注册或落在拒绝桶的设备号只返回 HTTP 200 空包；
/// 因此签名请求前先注册设备，空包时换号重试（最多 3 次）。
/// 弹幕走评论签名，不参与换号；其余接口使用带 installId 的 App 签名。
class HongguoTransport {
  HongguoTransport({
    required Dio dio,
    required HongguoDevice device,
    DateTime Function()? now,
    Random? random,
    Future<HongguoDeviceIdentity> Function()? registrar,
  }) : _dio = dio,
       _device = device,
       _now = now ?? DateTime.now,
       _random = random,
       _registrar = registrar;

  factory HongguoTransport.fromHost() => HongguoTransport(
    dio: Http.createSensitiveClient(),
    device: HongguoDevice(),
  );

  static const host = 'api5-normal-sinfonlineb.fqnovel.com';
  static const registerHost = 'log.snssdk.com';
  static const registerPath = '/service/2/device_register/';
  static const webHost = 'hongguoduanju.com';
  static const maxRotations = 3;
  static const _numericId = r'^[0-9]{14,20}$';
  static const userAgent =
      'com.phoenix.read/73532 (Linux; U; Android 16; zh_CN; 25053RT47C; '
      'Build/BP2A.250605.031.A3; Cronet/TTNetVersion:04657795 2026-01-23 '
      'QuicVersion:c67e9834 2025-09-08)';
  static const webUserAgent =
      'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

  final Dio _dio;
  final HongguoDevice _device;

  /// 仅供数据源复用连接配置；旧签名流程已不再被生产路径调用。
  Dio get dio => _dio;
  final DateTime Function() _now;
  final Random? _random;
  final Future<HongguoDeviceIdentity> Function()? _registrar;
  Future<HongguoDeviceIdentity>? _registering;
  DateTime? _registerPausedUntil;

  /// 调用红果 App JSON 接口。
  ///
  /// [comment] 为真时使用评论签名（弹幕）；否则使用 App 签名，并在空包时
  /// 换设备号重试。
  Future<Map<String, dynamic>> postJson(
    String path,
    Map<String, dynamic> payload, {
    required String stage,
    CancelToken? cancelToken,
    bool comment = false,
    Map<String, String> extraHeaders = const {},
  }) async {
    _checkCancel(cancelToken);
    final body = jsonEncode(payload);
    var identity = comment ? await _device.resolve() : await _ensureDevice();
    var rotations = 0;
    while (true) {
      _checkCancel(cancelToken);
      final now = _now();
      final query = _baseQuery(identity)
        ..['_rticket'] = '${now.millisecondsSinceEpoch}';
      final rawQuery = _encodeQuery(query);
      final seconds = now.millisecondsSinceEpoch ~/ 1000;
      final nonce = HongguoSign.nonce(_random);
      final aid = '${HongguoSign.profile.aid}';
      final headers = <String, dynamic>{
        'User-Agent': userAgent,
        'Accept': 'application/json',
        'X-XS-From-Web': '0',
        'Sdk-Version': '2',
        'Content-Type': 'application/json; charset=utf-8',
        'X-Khronos': '$seconds',
        'X-SS-Req-Ticket': '${now.millisecondsSinceEpoch}',
        'X-Gorgon': comment
            ? HongguoSign.commentGorgon(
                rawQuery: rawQuery,
                seconds: seconds,
                nonce: nonce,
              )
            : HongguoSign.gorgon(
                rawQuery: rawQuery,
                body: body,
                seconds: seconds,
              ),
        'X-SS-STUB': comment ? '' : _hexUpper(_md5(body)),
        ...extraHeaders,
      };
      if (comment) {
        headers['Comment-Source'] = '601';
        headers['Server-Channel'] = '1000';
        headers['X-Argus'] = HongguoSign.argus(
          rawQuery: rawQuery,
          seconds: seconds,
          nonce: nonce,
        );
        headers['X-Ladon'] = HongguoSign.ladon(
          aid: aid,
          seconds: seconds,
          prefix: nonce.sublist(2, 6),
        );
      } else {
        headers['X-Argus'] = HongguoSign.argus(
          rawQuery: rawQuery,
          seconds: seconds,
          nonce: nonce,
          installId: identity.installId,
          body: utf8.encode(body),
        );
        headers['X-Ladon'] = HongguoSign.ladon(
          aid: aid,
          seconds: seconds,
          prefix: nonce.sublist(2, 6),
          playerAid: aid,
        );
      }
      _checkCancel(cancelToken);
      final Response<String> response;
      try {
        response = await _dio.post<String>(
          'https://$host$path?$rawQuery',
          data: body,
          cancelToken: cancelToken,
          options: Options(
            headers: headers,
            contentType: Headers.jsonContentType,
            responseType: ResponseType.plain,
            followRedirects: false,
            extra: const {'sensitive': true},
            validateStatus: (status) =>
                status != null && status >= 200 && status < 300,
          ),
        );
      } on DioException catch (error) {
        if (CancelToken.isCancel(error)) rethrow;
        throw ShortplayApiException(_networkMessage(stage, error));
      }
      _checkCancel(cancelToken);
      final text = response.data?.trim() ?? '';
      if (text.isEmpty) {
        if (!comment && rotations < maxRotations) {
          rotations++;
          await Future<void>.delayed(Duration(milliseconds: 400 * rotations));
          identity = await _ensureDevice(rotate: true);
          continue;
        }
        throw ShortplayApiException('$stage：接口未返回数据');
      }
      Object? decoded;
      try {
        decoded = jsonDecode(text);
      } on FormatException {
        throw ShortplayApiException('$stage：返回结构无效');
      }
      if (decoded is! Map) {
        throw ShortplayApiException('$stage：返回结构无效');
      }
      final result = Map<String, dynamic>.from(decoded);
      final code = result['code'] ?? result['Code'];
      if (code != null && '$code' != '0') {
        throw ShortplayApiException('$stage：接口暂不可用（$code）');
      }
      return result;
    }
  }

  /// 抓取站点 HTML（搜索页），限制响应大小，避免异常页面占满内存。
  Future<String> fetchHtml(
    String url, {
    required String stage,
    CancelToken? cancelToken,
    int maxBytes = 2 * 1024 * 1024,
  }) async {
    _checkCancel(cancelToken);
    final Response<String> response;
    try {
      response = await _dio.get<String>(
        url,
        cancelToken: cancelToken,
        options: Options(
          headers: {
            'User-Agent': webUserAgent,
            'Referer': 'https://$webHost/',
            'Accept': 'text/html,application/xhtml+xml',
          },
          responseType: ResponseType.plain,
          followRedirects: false,
          extra: const {'sensitive': true},
          validateStatus: (status) =>
              status != null && status >= 200 && status < 300,
        ),
      );
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) rethrow;
      throw ShortplayApiException(_networkMessage(stage, error));
    }
    _checkCancel(cancelToken);
    final text = response.data ?? '';
    if (text.isEmpty) throw ShortplayApiException('$stage：页面为空');
    if (text.length > maxBytes) {
      throw ShortplayApiException('$stage：页面过大');
    }
    return text;
  }

  void close() => _dio.close(force: true);

  /// 首次请求前注册设备；[rotate] 为真时强制换新设备号。
  Future<HongguoDeviceIdentity> _ensureDevice({bool rotate = false}) async {
    final current = await _device.resolve();
    if (!rotate && _device.registered) return current;
    final now = _now();
    final paused = _registerPausedUntil;
    if (paused != null && now.isBefore(paused)) return current;
    final pending = _registering;
    if (pending != null) return pending;
    final future = (_registrar ?? _registerDevice)();
    _registering = future;
    try {
      final identity = await future;
      await _device.save(identity);
      _registerPausedUntil = null;
      return identity;
    } catch (error) {
      // 注册失败沿用原设备号，10 分钟内不再重试。
      _registerPausedUntil = now.add(const Duration(minutes: 10));
      return current;
    } finally {
      if (identical(_registering, future)) _registering = null;
    }
  }

  Future<HongguoDeviceIdentity> _registerDevice() async {
    final now = _now();
    final query = _baseQuery(null)
      ..remove('device_id')
      ..remove('iid')
      ..['req_id'] = _uuid()
      ..['_rticket'] = '${now.millisecondsSinceEpoch}';
    final body = jsonEncode({
      'magic_tag': 'ss_app_log',
      'header': {
        'display_name': '红果免费短剧',
        'aid': HongguoSign.profile.aid,
        'app_version': HongguoSign.profile.versionName,
        'version_code': HongguoSign.profile.versionCode,
        'manifest_version_code': HongguoSign.profile.versionCode,
        'update_version_code': HongguoSign.profile.versionCode,
        'channel': 'update_64',
        'package': 'com.phoenix.read',
        'app_language': 'zh',
        'os': 'Android',
        'os_version': '16',
        'os_api': 36,
        'device_model': '25053RT47C',
        'device_brand': 'Redmi',
        'device_manufacturer': 'Xiaomi',
        'cpu_abi': 'arm64-v8a',
        'density_dpi': 520,
        'display_density': 'xxhdpi',
        'resolution': '2772x1280',
        'language': 'zh',
        'timezone': 8,
        'access': 'wifi',
        'openudid': _hex(_secureBytes(8)),
        'clientudid': _uuid(),
        'cdid': _uuid(),
        'region': 'CN',
        'tz_name': 'Asia/Shanghai',
        'tz_offset': 28800,
        'sim_region': 'cn',
        'device_platform': 'android',
        'not_request_sender': 0,
        'is_system_app': 0,
        'sdk_flavor': 'china',
        'rom': 'OS2.0',
        'rom_version': 'BP2A.250605.031.A3',
      },
      '_gen_time': now.millisecondsSinceEpoch,
    });
    final Response<String> response;
    try {
      response = await _dio.post<String>(
        'https://$registerHost$registerPath?${_encodeQuery(query)}',
        data: body,
        options: Options(
          headers: {
            'User-Agent': userAgent,
            'Accept': 'application/json',
            'Content-Type': 'application/json; charset=utf-8',
          },
          responseType: ResponseType.plain,
          followRedirects: false,
          extra: const {'sensitive': true},
          validateStatus: (status) =>
              status != null && status >= 200 && status < 300,
        ),
      );
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) rethrow;
      throw const ShortplayApiException('设备注册：网络连接失败');
    }
    final text = response.data?.trim() ?? '';
    if (text.isEmpty) throw const ShortplayApiException('设备注册：接口未返回数据');
    Map<String, dynamic> result;
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map) throw const FormatException();
      result = Map<String, dynamic>.from(decoded);
    } on FormatException {
      throw const ShortplayApiException('设备注册：返回结构无效');
    }
    final deviceId = '${result['device_id_str'] ?? result['device_id'] ?? ''}';
    final installId =
        '${result['install_id_str'] ?? result['install_id'] ?? ''}';
    if (!RegExp(_numericId).hasMatch(deviceId) ||
        !RegExp(_numericId).hasMatch(installId) ||
        deviceId == '0' ||
        installId == '0') {
      throw const ShortplayApiException('设备注册：未返回设备号');
    }
    return HongguoDeviceIdentity(deviceId, installId);
  }

  Map<String, String> _baseQuery(HongguoDeviceIdentity? identity) => {
    'aid': '${HongguoSign.profile.aid}',
    'app_name': HongguoSign.profile.appName,
    'version_code': '${HongguoSign.profile.versionCode}',
    'version_name': HongguoSign.profile.versionName,
    'manifest_version_code': '${HongguoSign.profile.versionCode}',
    'update_version_code': '${HongguoSign.profile.versionCode}',
    'channel': 'update_64',
    'device_platform': 'android',
    'os': 'android',
    'ssmix': 'a',
    'device_type': '25053RT47C',
    'device_brand': 'Redmi',
    'language': 'zh',
    'os_api': '36',
    'os_version': '16',
    'resolution': '1280*2772',
    'dpi': '520',
    'ac': 'wifi',
    if (identity != null) 'device_id': identity.deviceId,
    if (identity != null) 'iid': identity.installId,
  };

  String _networkMessage(String stage, DioException error) {
    final status = error.response?.statusCode;
    if (status != null) return '$stage：HTTP $status';
    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout => '$stage：网络连接超时',
      _ => '$stage：网络连接失败',
    };
  }

  void _checkCancel(CancelToken? token) {
    if (token != null && token.isCancelled) throw token.cancelError!;
  }

  String _encodeQuery(Map<String, String> query) {
    final keys = query.keys.toList()..sort();
    return keys
        .map(
          (key) =>
              '${Uri.encodeQueryComponent(key)}=${Uri.encodeQueryComponent(query[key]!)}',
        )
        .join('&');
  }

  String _uuid() {
    final text = _hex(_secureBytes(16));
    return '${text.substring(0, 8)}-${text.substring(8, 12)}-'
        '${text.substring(12, 16)}-${text.substring(16, 20)}-'
        '${text.substring(20)}';
  }

  List<int> _secureBytes(int length) {
    final random = _random ?? Random.secure();
    return List<int>.generate(length, (_) => random.nextInt(256));
  }

  String _hex(List<int> bytes) =>
      bytes.map((value) => value.toRadixString(16).padLeft(2, '0')).join();

  String _hexUpper(List<int> bytes) => _hex(bytes).toUpperCase();

  List<int> _md5(String value) => _md5Bytes(utf8.encode(value));

  List<int> _md5Bytes(List<int> value) => crypto.md5.convert(value).bytes;
}
