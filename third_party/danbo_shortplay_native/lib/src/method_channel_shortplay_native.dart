import 'package:flutter/services.dart';

import 'native_types.dart';

/// 原生能力探针：只报告解密库与设备信息，不再提供中转签名。
class MethodChannelShortplayNative {
  static const _channel = MethodChannel('danbo/shortplay_native');

  Future<NativeCapabilities> probe() async {
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>('probe');
      if (map == null) return _unavailable('原生库检查失败，请重试');
      return NativeCapabilities(
        platform: map['platform'] as String? ?? 'unknown',
        abi: map['abi'] as String? ?? 'unknown',
        pageSize: (map['pageSize'] as num?)?.toInt() ?? 0,
        cryptoAvailable: map['cryptoAvailable'] == true,
        reason: switch (map['reason']) {
          'unsupported_abi' => '当前架构不支持，原生库仅提供 ARM64 版本',
          'crypto_unavailable' => '解密库加载或符号检查失败',
          'libraries_unavailable' => '原生库加载或符号检查失败',
          'page_size_unsupported' => '当前页面大小不支持此解密库',
          '' => '',
          _ => '原生库检查失败，请重试',
        },
      );
    } on MissingPluginException {
      return _unavailable('当前平台尚未接入原生库');
    } on PlatformException {
      return _unavailable('原生库检查失败，请重试');
    }
  }

  NativeCapabilities _unavailable(String reason) => NativeCapabilities(
    platform: 'unknown',
    abi: 'unknown',
    pageSize: 0,
    cryptoAvailable: false,
    reason: reason,
  );
}
