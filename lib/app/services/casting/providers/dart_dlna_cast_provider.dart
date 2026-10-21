import 'dart:async';

import 'package:dlna_dart/dlna.dart';
import 'package:dlna_dart/xmlParser.dart';

import '../cast_models.dart';
import '../cast_provider.dart';

class DartDlnaCastProvider implements CastProvider {
  final DLNAManager _manager = DLNAManager();
  final Map<String, DLNADevice> _nativeDevices = <String, DLNADevice>{};
  StreamSubscription<Map<String, DLNADevice>>? _subscription;

  @override
  CastProviderKind get kind => CastProviderKind.dartDlna;

  @override
  Future<void> startDiscovery(void Function(List<CastDevice>) onDevices) async {
    await stopDiscovery();
    try {
      final deviceManager = await _manager.start();
      _subscription = deviceManager.devices.stream.listen((devices) {
        _nativeDevices
          ..clear()
          ..addAll(devices);
        onDevices(
          devices.entries
              .map((entry) {
                final endpoint = entry.value.info.URLBase;
                return CastDevice(
                  id: endpoint,
                  name: entry.value.info.friendlyName,
                  endpoint: endpoint,
                  provider: kind,
                );
              })
              .toList(growable: false),
        );
      });
    } catch (error) {
      throw CastException(
        CastFailureStage.discovery,
        'Dart DLNA 设备发现失败',
        code: error.runtimeType.toString(),
      );
    }
  }

  DLNADevice _device(CastDevice device) {
    final result = _nativeDevices[device.id];
    if (result == null) {
      throw const CastException(CastFailureStage.receiver, '投屏设备已经离线');
    }
    return result;
  }

  @override
  Future<void> setMedia(CastDevice device, CastMediaRequest media) async {
    try {
      // dlna_dart 0.1.0 仅支持媒体类别，不支持细分视频 MIME。
      await _device(
        device,
      ).setUrl(media.url, title: media.title, type: PlayType.Video);
    } catch (error) {
      throw CastException(
        CastFailureStage.setUri,
        '电视未接受媒体地址',
        code: error.runtimeType.toString(),
      );
    }
  }

  @override
  Future<void> play(CastDevice device) async {
    try {
      await _device(device).play();
    } catch (error) {
      throw CastException(
        CastFailureStage.play,
        '电视未能开始播放',
        code: error.runtimeType.toString(),
      );
    }
  }

  @override
  Future<void> pause(CastDevice device) => _device(device).pause();

  @override
  Future<void> stop(CastDevice device) => _device(device).stop();

  @override
  Future<void> seek(CastDevice device, Duration position) {
    return _device(device).seek(PositionParser.toStr(position.inSeconds));
  }

  @override
  Future<CastPlaybackSnapshot> playback(CastDevice device) async {
    try {
      final native = _device(device);
      final transport = TransportInfoParser(await native.getTransportInfo());
      Duration position = Duration.zero;
      try {
        position = Duration(
          seconds: PositionParser(await native.position()).RelTimeInt,
        );
      } catch (_) {
        // 某些电视在直播或加载阶段不返回 PositionInfo。
      }
      final state = switch (transport.CurrentTransportState.toUpperCase()) {
        'PLAYING' => CastSessionState.playing,
        'PAUSED_PLAYBACK' => CastSessionState.paused,
        'STOPPED' || 'NO_MEDIA_PRESENT' => CastSessionState.stopped,
        _ => CastSessionState.loading,
      };
      return CastPlaybackSnapshot(state: state, position: position);
    } catch (error) {
      throw CastException(
        CastFailureStage.receiver,
        '无法读取电视播放状态',
        code: error.runtimeType.toString(),
      );
    }
  }

  @override
  Future<void> stopDiscovery() async {
    await _subscription?.cancel();
    _subscription = null;
    _manager.stop();
  }

  @override
  Future<void> dispose() async {
    await stopDiscovery();
    // 0.1.0 的设备请求会自行关闭 HTTP 客户端，无设备级 dispose 接口。
    _nativeDevices.clear();
  }
}
