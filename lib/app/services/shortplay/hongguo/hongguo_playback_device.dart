// SPDX-License-Identifier: GPL-3.0-only
// 匿名设备注册移植自 jackotom/hongguo-drama src/native/playback-device.js，
// 其来源为 tsukiyo-zero/hongguoTV DeviceRegister.kt（GPL-3.0-only）。
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:dio/dio.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:uuid/uuid.dart';

import '../shortplay_api.dart';

class HongguoPlaybackIdentity {
  const HongguoPlaybackIdentity(this.deviceId, this.installId, this.cdid);
  final String deviceId;
  final String installId;
  final String cdid;
}

/// 明确拒绝不能继续用旧身份取流；临时网络失败仍允许有界恢复。
class HongguoPlaybackRegistrationException extends ShortplayApiException {
  const HongguoPlaybackRegistrationException({this.rejected = false})
    : super('匿名播放设备注册失败，请检查网络，10 秒后重试');

  final bool rejected;
}

class HongguoPlaybackDevice {
  HongguoPlaybackDevice({required Dio dio}) : _dio = dio;
  final Dio _dio;
  Future<HongguoPlaybackIdentity>? _pending;
  DateTime? _retryAfter;
  DateTime? _renewAfter;
  static const _url =
      'https://log5-applog-lf.fqnovel.com/service/2/device_register/?tt_data=a&cronet_version=8d40f833_2026-03-03&ttnet_version=4.2.243.31-douyin&use_store_region_cookie=1';
  static const _salt =
      '4dd4c2e6b83162090e52b3c7a6733ba41cb2462b829ab58a196b39db57177524f49baf7f08e8d68d26a72e37c1a95a2f1f05a51892aef2949732b62a38aadd58';

  Future<HongguoPlaybackIdentity> resolve({
    HongguoPlaybackIdentity? rejected,
  }) async {
    if (_retryAfter != null && DateTime.now().isAfter(_retryAfter!)) {
      _pending = null;
      _retryAfter = null;
    }
    if (rejected != null && _pending != null) {
      final old = _pending!;
      final current = await old;
      if (identical(_pending, old) &&
          identical(current, rejected) &&
          (_renewAfter == null || DateTime.now().isAfter(_renewAfter!))) {
        _renewAfter = DateTime.now().add(const Duration(minutes: 1));
        final renewal = _register();
        _pending = renewal;
        try {
          return await renewal;
        } catch (_) {
          if (identical(_pending, renewal)) _pending = old;
          rethrow;
        }
      }
    }
    return _pending ??= _register().catchError((Object error) {
      _retryAfter = DateTime.now().add(const Duration(seconds: 10));
      throw error;
    });
  }

  DateTime? _registerRetryAfter;
  HongguoPlaybackRegistrationException? _lastRegistrationFailure;

  /// 每次取流注册一个新的匿名身份：源站的播放身份可能只能使用一次。
  ///
  /// 注册失败后 10 秒内直接失败，避免并发或连点时反复打注册接口。
  Future<HongguoPlaybackIdentity> register({CancelToken? cancelToken}) async {
    if (cancelToken?.isCancelled == true) throw cancelToken!.cancelError!;
    final until = _registerRetryAfter;
    if (until != null && DateTime.now().isBefore(until)) {
      throw _lastRegistrationFailure ??
          const HongguoPlaybackRegistrationException();
    }
    try {
      final identity = await _register(cancelToken: cancelToken);
      _registerRetryAfter = null;
      _lastRegistrationFailure = null;
      return identity;
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) rethrow;
      _registerRetryAfter = DateTime.now().add(const Duration(seconds: 10));
      rethrow;
    } on HongguoPlaybackRegistrationException catch (error) {
      _registerRetryAfter = DateTime.now().add(const Duration(seconds: 10));
      _lastRegistrationFailure = error;
      rethrow;
    }
  }

  Future<HongguoPlaybackIdentity> _register({CancelToken? cancelToken}) async {
    if (cancelToken?.isCancelled == true) throw cancelToken!.cancelError!;
    final requestToken = CancelToken();
    var disposed = false;
    cancelToken?.whenCancel.then((error) {
      if (!disposed) requestToken.cancel(error);
    });
    final timer = Timer(
      const Duration(seconds: 8),
      () => requestToken.cancel(),
    );
    try {
      final now = DateTime.now().millisecondsSinceEpoch;
      const uuid = Uuid();
      final cdid = uuid.v4();
      final random = Random.secure();
      Uint8List bytes(int n) =>
          Uint8List.fromList(List.generate(n, (_) => random.nextInt(256)));
      final openudid = bytes(
        8,
      ).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      final header = <String, Object>{
        'display_name': '红果免费短剧',
        'update_version_code': 73932,
        'manifest_version_code': 73932,
        'app_version_minor': '7.3.9.32',
        'aid': 8662,
        'channel': 'update_64',
        'package': 'com.phoenix.read',
        'app_version': '7.3.9.32',
        'version_code': 73932,
        'sdk_version': '3.7.0-rc.34-fanqie-xiaoshuo',
        'sdk_target_version': 29,
        'git_hash': '3a88f4e',
        'os': 'Android',
        'os_version': '16',
        'os_api': 36,
        'device_model': '25053RT47C',
        'device_brand': 'Redmi',
        'device_manufacturer': 'Redmi',
        'cpu_abi': 'arm64-v8a',
        'release_build': 'b5e187f',
        'density_dpi': 520,
        'display_density': 'mdpi',
        'resolution': '1280x2772',
        'language': 'zh',
        'timezone': 8,
        'access': 'wifi',
        'not_request_sender': 0,
        'carrier': 'CHINA MOBILE',
        'mcc_mnc': '46000',
        'rom': 'eng.root.20231116.160340',
        'rom_version': 'W528JS release-keys',
        'cdid': cdid,
        'sig_hash': '56a962410c494bbaf0b58dba20cae56f',
        'openudid': openudid,
        'clientudid': uuid.v4(),
        'ipv6_list': <String>[],
        'region': 'CN',
        'tz_name': 'Asia/Shanghai',
        'tz_offset': 28800,
        'sim_region': 'cn',
        'sim_serial_number': <String>[],
        'oaid_may_support': false,
        'req_id': uuid.v4(),
        'device_platform': 'android',
        'custom': {
          'account_region_src': 'fallback',
          'account_region': 'cn',
          'host_bit': 64,
          'dragon_device_type': 'phone',
        },
        'pre_installed_channel': '',
        'apk_first_install_time': now,
        'is_system_app': 0,
        'sdk_flavor': 'china',
        'guest_mode': 0,
      };
      final compressed = gzip.encode(
        utf8.encode(
          jsonEncode({
            'magic_tag': 'ss_app_log',
            'header': header,
            '_gen_time': now,
          }),
        ),
      );
      final seed = bytes(32);
      final salt = List<int>.generate(
        _salt.length ~/ 2,
        (i) => int.parse(_salt.substring(i * 2, i * 2 + 2), radix: 16),
      );
      final derived = crypto.sha512.convert([
        ...crypto.sha512.convert(seed).bytes,
        ...salt,
      ]).bytes;
      final plain = Uint8List.fromList([
        ...crypto.sha512.convert(compressed).bytes,
        ...compressed,
      ]);
      final cipher = enc.Encrypter(
        enc.AES(
          enc.Key(Uint8List.fromList(derived.sublist(0, 16))),
          mode: enc.AESMode.cbc,
        ),
      );
      final encrypted = cipher
          .encryptBytes(
            plain,
            iv: enc.IV(Uint8List.fromList(derived.sublist(16, 32))),
          )
          .bytes;
      final payload = Uint8List.fromList([
        0x74,
        0x63,
        0x05,
        0x10,
        0,
        0,
        ...seed,
        ...encrypted,
      ]);
      final response = await _dio.post<String>(
        _url,
        data: payload,
        cancelToken: requestToken,
        options: Options(
          responseType: ResponseType.plain,
          followRedirects: false,
          sendTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 8),
          extra: const {'sensitive': true},
          headers: {
            'User-Agent':
                'com.phoenix.read/72232 (Linux; U; Android 16; zh_CN; 25053RT47C; Build/BP2A.250605.031.A3)',
            'Accept': 'application/json',
            'Content-Type': 'application/octet-stream;tt-data=a',
            'log-encode-type': 'gzip',
            'x-ss-dp': '8662',
            'x-ss-req-ticket': '$now',
            'x-vc-bdturing-sdk-version': '4.0.3.cn',
            'lc': '101',
            'sdk-version': '2',
            'passport-sdk-version': '5051452',
            'x-neptune': '-8|50:51:59:30:40:47:49:39',
            'x-ss-stub': crypto.md5.convert(payload).toString().toUpperCase(),
          },
        ),
      );
      final decoded = jsonDecode(response.data ?? '');
      if (decoded is! Map) {
        throw const FormatException();
      }
      if ('${decoded['code'] ?? decoded['Code'] ?? 0}' != '0') {
        throw const HongguoPlaybackRegistrationException(rejected: true);
      }
      String id(String key) {
        final value = decoded['${key}_str'] ?? decoded[key];
        return value is String
            ? value
            : value is int
            ? '$value'
            : '';
      }

      final device = id('device_id');
      final install = id('install_id');
      final valid = RegExp(r'^[0-9]{1,30}$');
      if (!valid.hasMatch(device) ||
          !valid.hasMatch(install) ||
          int.tryParse(device) == 0 ||
          int.tryParse(install) == 0) {
        throw const FormatException();
      }
      return HongguoPlaybackIdentity(device, install, cdid);
    } on HongguoPlaybackRegistrationException {
      rethrow;
    } catch (error) {
      if (cancelToken?.isCancelled == true) throw cancelToken!.cancelError!;
      final status = error is DioException ? error.response?.statusCode : null;
      throw HongguoPlaybackRegistrationException(
        rejected: status == 403 || status == 429,
      );
    } finally {
      disposed = true;
      timer.cancel();
    }
  }
}
