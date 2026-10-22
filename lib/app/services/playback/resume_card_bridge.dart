import 'dart:async';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

abstract interface class ShortplayResumeCardBridge {
  Stream<void> get clicks;
  Future<bool> available();
  Future<bool> requestPermission();
  Future<bool> prepare(Map<String, Object?> payload);
  Future<bool> show(Map<String, Object?> payload);
  Future<void> dismiss();
  Future<void> invalidate();
  Future<String?> takePendingClick();
}

class MethodChannelShortplayResumeCard implements ShortplayResumeCardBridge {
  static const _channel = MethodChannel('zhenhe/shortplay_resume_card');
  final _clicks = StreamController<void>.broadcast();
  final externalPlayback = RxnBool();
  MethodChannelShortplayResumeCard() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onClick') _clicks.add(null);
      if (call.method == 'onExternalPlaybackChanged') {
        externalPlayback.value = call.arguments is bool
            ? call.arguments as bool
            : null;
      }
    });
  }
  @override
  Stream<void> get clicks => _clicks.stream;
  Future<bool> _bool(String method, [Map<String, Object?>? payload]) async =>
      await _channel.invokeMethod<bool>(method, payload) ?? false;
  @override
  Future<bool> available() => _bool('available');
  @override
  Future<bool> requestPermission() => _bool('requestPermission');
  @override
  Future<bool> prepare(Map<String, Object?> payload) =>
      _bool('prepare', payload);
  @override
  Future<bool> show(Map<String, Object?> payload) => _bool('show', payload);
  @override
  Future<void> dismiss() => _channel.invokeMethod<void>('dismiss');
  @override
  Future<void> invalidate() => _channel.invokeMethod<void>('invalidate');
  @override
  Future<String?> takePendingClick() =>
      _channel.invokeMethod<String>('takePendingClick');
  Future<bool?> queryExternalPlayback() async {
    try {
      externalPlayback.value = await _channel.invokeMethod<bool>(
        'externalPlaybackActive',
      );
    } catch (_) {
      externalPlayback.value = null;
    }
    return externalPlayback.value;
  }

  Future<void> close() async {
    _channel.setMethodCallHandler(null);
    await _clicks.close();
  }
}
