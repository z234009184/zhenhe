import 'dart:async';
import 'dart:math';

import 'package:get_storage/get_storage.dart';

import '../../../../app_session.dart';

/// 红果接口要求的设备标识。
///
/// 源站会按设备号分桶，未注册或落在拒绝桶的设备号只能拿到 HTTP 200 空包；
/// 因此首次请求前需要通过 `device_register` 换取正式设备号，并在空包时
/// 换号重试。这里只负责持久化，注册请求由传输层发起。
class HongguoDevice {
  HongguoDevice({GetStorage? storage, Random? random})
    : _storage = storage,
      _random = random;

  static const storageKey = 'shortplay_hongguo_device_v1';
  static final _valid = RegExp(r'^[1-9][0-9]{14,19}$');

  final GetStorage? _storage;
  final Random? _random;
  Future<HongguoDeviceIdentity>? _pending;

  GetStorage get _box => _storage ?? app.storage;

  bool get registered {
    final raw = _box.read(storageKey);
    return raw is Map && raw['registered'] == true;
  }

  Future<HongguoDeviceIdentity> resolve() =>
      _pending ??= Future.sync(_load).catchError((Object error) {
        _pending = null;
        throw error;
      });

  /// 注册成功后写入正式设备号；并发读取立即命中新值。
  Future<void> save(HongguoDeviceIdentity identity) async {
    _pending = Future.value(identity);
    try {
      await _box.write(storageKey, {
        'deviceId': identity.deviceId,
        'installId': identity.installId,
        'registered': true,
      });
    } catch (_) {
      // 写入失败不阻断本次请求，下次启动会重新注册。
    }
  }

  HongguoDeviceIdentity _load() {
    final raw = _box.read(storageKey);
    if (raw is Map) {
      final deviceId = '${raw['deviceId'] ?? ''}';
      final installId = '${raw['installId'] ?? ''}';
      if (_valid.hasMatch(deviceId) && _valid.hasMatch(installId)) {
        return HongguoDeviceIdentity(deviceId, installId);
      }
    }
    final identity = HongguoDeviceIdentity(_generate(), _generate());
    try {
      _box.write(storageKey, {
        'deviceId': identity.deviceId,
        'installId': identity.installId,
        'registered': false,
      });
    } catch (_) {}
    return identity;
  }

  String _generate() {
    final random = _random ?? Random.secure();
    final buffer = StringBuffer(1 + random.nextInt(9));
    for (var i = 0; i < 18; i++) {
      buffer.write(random.nextInt(10));
    }
    return buffer.toString();
  }
}

class HongguoDeviceIdentity {
  const HongguoDeviceIdentity(this.deviceId, this.installId);
  final String deviceId;
  final String installId;
}
