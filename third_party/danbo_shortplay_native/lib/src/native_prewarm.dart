import 'package:flutter/services.dart';

enum ShortplayNetwork { unknown, none, wifi, cellular, other }

abstract interface class ShortplayPrewarm {
  Stream<ShortplayNetwork> get networks;
  Future<bool> warm({
    required String requestId,
    required String url,
    required String keyHex,
    required String mode,
  });
  Future<void> cancel(String requestId);
  Future<Map<String, int>> resourceStats();
}

class MethodChannelShortplayPrewarm implements ShortplayPrewarm {
  static const _channel = MethodChannel('danbo/shortplay_prewarm');
  static const _events = EventChannel('danbo/shortplay_prewarm/network');
  @override
  Stream<ShortplayNetwork> get networks => _events.receiveBroadcastStream().map(
    (raw) => ShortplayNetwork.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => ShortplayNetwork.unknown,
    ),
  );
  @override
  Future<bool> warm({
    required String requestId,
    required String url,
    required String keyHex,
    required String mode,
  }) async =>
      await _channel.invokeMethod<bool>('warm', {
        'requestId': requestId,
        'url': url,
        'keyHex': keyHex,
        'mode': mode,
      }) ??
      false;
  @override
  Future<void> cancel(String requestId) =>
      _channel.invokeMethod<void>('cancel', {'requestId': requestId});
  @override
  Future<Map<String, int>> resourceStats() async {
    final raw = await _channel.invokeMapMethod<String, num>('stats');
    return {
      for (final e in (raw ?? <String, num>{}).entries) e.key: e.value.toInt(),
    };
  }
}
