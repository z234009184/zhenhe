import 'dart:async';
import 'package:flutter/services.dart';
import 'native_types.dart';

class NativePlaybackHandle {
  const NativePlaybackHandle(this.playerId, this.textureId);
  final int playerId;
  // 桌面后端使用独立 Video 表面，不伪造原生纹理 ID。
  final int? textureId;
}

class NativePlaybackEvent {
  const NativePlaybackEvent({
    required this.requestId,
    required this.generation,
    required this.playerId,
    required this.type,
    this.value,
    this.width,
    this.height,
  });
  final String requestId, type;
  final int generation, playerId;
  final Object? value;
  final int? width, height;
}

abstract interface class ShortplayPlayback {
  Stream<NativePlaybackEvent> get events;
  Future<NativePlaybackHandle> create({
    required String requestId,
    required int generation,
    required String url,
    required String keyHex,
  });
  Future<void> cancelCreate(String requestId);
  Future<void> play(int playerId);
  Future<void> pause(int playerId);
  Future<void> seek(int playerId, int positionMs);
  Future<void> setSpeed(int playerId, double speed);
  Future<void> dispose(int playerId);
  Future<Map<String, int>> resourceStats();
}

abstract interface class ShortplayMutedPlayback {
  Future<void> setMuted(int playerId, bool muted);
}

abstract interface class ShortplayLocalPlayback {
  Future<NativePlaybackHandle> createLocal({
    required String requestId,
    required int generation,
    required String path,
  });
}

class MethodChannelShortplayPlayback
    implements
        ShortplayPlayback,
        ShortplayLocalPlayback,
        ShortplayMutedPlayback {
  static const _channel = MethodChannel('danbo/shortplay_playback');
  static const _events = EventChannel('danbo/shortplay_playback/events');
  static final Stream<NativePlaybackEvent> _stream = _events
      .receiveBroadcastStream()
      .map((raw) {
        final m = Map<String, dynamic>.from(raw as Map);
        return NativePlaybackEvent(
          requestId: m['requestId'] as String,
          generation: (m['generation'] as num).toInt(),
          playerId: (m['playerId'] as num).toInt(),
          type: m['type'] as String,
          value: m['value'],
        );
      });
  @override
  Stream<NativePlaybackEvent> get events => _stream;
  Future<T?> _call<T>(String method, Map<String, Object> args) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on PlatformException {
      throw const ShortplayNativeException('原生播放操作失败，请重试');
    } on MissingPluginException {
      throw const ShortplayNativeException('当前平台尚未接入播放');
    }
  }

  @override
  Future<NativePlaybackHandle> create({
    required String requestId,
    required int generation,
    required String url,
    required String keyHex,
  }) async {
    final result = await _call<Map>('create', {
      'requestId': requestId,
      'generation': generation,
      'url': url,
      'keyHex': keyHex,
    });
    final player = (result?['playerId'] as num?)?.toInt(),
        texture = (result?['textureId'] as num?)?.toInt();
    if (player == null || player <= 0 || texture == null || texture < 0) {
      throw const ShortplayNativeException('原生播放器创建失败');
    }
    return NativePlaybackHandle(player, texture);
  }

  @override
  Future<NativePlaybackHandle> createLocal({
    required String requestId,
    required int generation,
    required String path,
  }) async {
    final map = await _call<Map>('createLocal', {
      'requestId': requestId,
      'generation': generation,
      'path': path,
    });
    final player = (map?['playerId'] as num?)?.toInt(),
        texture = (map?['textureId'] as num?)?.toInt();
    if (player == null || player <= 0 || texture == null || texture < 0) {
      throw const ShortplayNativeException('本地播放器创建失败');
    }
    return NativePlaybackHandle(player, texture);
  }

  @override
  Future<void> cancelCreate(String requestId) =>
      _call<void>('cancelCreate', {'requestId': requestId});
  @override
  Future<void> setMuted(int playerId, bool muted) =>
      _call<void>('setMuted', {'playerId': playerId, 'muted': muted});
  @override
  Future<void> play(int playerId) =>
      _call<void>('play', {'playerId': playerId});
  @override
  Future<void> pause(int playerId) =>
      _call<void>('pause', {'playerId': playerId});
  @override
  Future<void> seek(int playerId, int positionMs) =>
      _call<void>('seek', {'playerId': playerId, 'positionMs': positionMs});
  @override
  Future<void> setSpeed(int playerId, double speed) {
    if (!speed.isFinite || speed < 0.5 || speed > 2) {
      throw ArgumentError.value(speed, 'speed');
    }
    return _call<void>('setSpeed', {'playerId': playerId, 'speed': speed});
  }

  @override
  Future<void> dispose(int playerId) =>
      _call<void>('dispose', {'playerId': playerId});
  @override
  Future<Map<String, int>> resourceStats() async {
    final map = await _call<Map>('debugResourceStats', {});
    if (map == null ||
        ![
          'activePlayers',
          'pendingCreates',
          'openStreams',
          'activeRequests',
          'activeTextures',
        ].every((key) => map[key] is num)) {
      throw const ShortplayNativeException('原生资源统计不可用');
    }
    return {
      for (final entry in map.entries)
        if (entry.key is String && entry.value is num)
          entry.key as String: (entry.value as num).toInt(),
    };
  }
}
