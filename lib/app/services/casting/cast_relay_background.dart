import 'dart:io';

import 'package:flutter/services.dart';

class CastRelayBackground {
  static const MethodChannel _channel = MethodChannel('zhenhe/cast_relay');

  static void configure(Future<void> Function() onStopRequested) {
    if (!Platform.isAndroid) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onStopRequested') await onStopRequested();
    });
  }

  static Future<void> start() async {
    if (!Platform.isAndroid) return;
    await _channel.invokeMethod<void>('start');
  }

  static Future<void> stop() async {
    if (!Platform.isAndroid) return;
    await _channel.invokeMethod<void>('stop');
  }
}
