import 'dart:async';

import 'package:media_cast_dlna/media_cast_dlna.dart' as native;

import '../cast_models.dart';
import '../cast_provider.dart';

class AndroidDlnaCastProvider implements CastProvider {
  final native.MediaCastDlnaApi _api = native.MediaCastDlnaApi();
  final Map<String, native.DlnaDevice> _nativeDevices =
      <String, native.DlnaDevice>{};
  native.MediaCastDlnaDiscoveryEvents? _events;
  StreamSubscription<native.DlnaDevice>? _foundSubscription;
  StreamSubscription<native.DeviceUdn>? _lostSubscription;
  void Function(List<CastDevice>)? _onDevices;

  @override
  CastProviderKind get kind => CastProviderKind.androidJupnp;

  @override
  Future<void> startDiscovery(void Function(List<CastDevice>) onDevices) async {
    await stopDiscovery();
    _onDevices = onDevices;
    try {
      await _api.initializeUpnpService();
      _events = native.MediaCastDlnaDiscoveryEvents();
      _foundSubscription = _events!.onDeviceFound.listen((device) {
        _nativeDevices[device.udn.value] = device;
        _emitDevices();
      });
      _lostSubscription = _events!.onDeviceLost.listen((udn) {
        _nativeDevices.remove(udn.value);
        _emitDevices();
      });
      await _api.startDiscovery(
        native.DiscoveryOptions(
          searchTarget: native.SearchTarget(
            target: 'urn:schemas-upnp-org:device:MediaRenderer:1',
          ),
          timeout: native.DiscoveryTimeout(seconds: 8),
        ),
      );
    } catch (error) {
      await _shutdown();
      throw CastException(
        CastFailureStage.discovery,
        'Android 原生 DLNA 设备发现失败',
        code: error.runtimeType.toString(),
      );
    }
  }

  void _emitDevices() {
    _onDevices?.call(
      _nativeDevices.values
          .map((device) {
            final endpoint = '${device.ipAddress.value}:${device.port.value}';
            return CastDevice(
              id: device.udn.value,
              udn: device.udn.value,
              name: device.friendlyName,
              endpoint: endpoint,
              provider: kind,
            );
          })
          .toList(growable: false),
    );
  }

  native.DlnaDevice _device(CastDevice device) {
    final result = _nativeDevices[device.id];
    if (result == null) {
      throw const CastException(CastFailureStage.receiver, '投屏设备已经离线');
    }
    return result;
  }

  @override
  Future<void> setMedia(CastDevice device, CastMediaRequest media) async {
    try {
      await _api.setMediaUri(
        _device(device).udn,
        native.Url(value: media.url),
        native.VideoMetadata(title: media.title),
      );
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
      await _api.play(_device(device).udn);
    } catch (error) {
      throw CastException(
        CastFailureStage.play,
        '电视未能开始播放',
        code: error.runtimeType.toString(),
      );
    }
  }

  @override
  Future<void> pause(CastDevice device) => _api.pause(_device(device).udn);

  @override
  Future<void> stop(CastDevice device) => _api.stop(_device(device).udn);

  @override
  Future<void> seek(CastDevice device, Duration position) {
    return _api.seek(
      _device(device).udn,
      native.TimePosition(seconds: position.inSeconds),
    );
  }

  @override
  Future<CastPlaybackSnapshot> playback(CastDevice device) async {
    try {
      final udn = _device(device).udn;
      final state = await _api.getTransportState(udn);
      Duration position = Duration.zero;
      try {
        final currentPosition = await _api.getCurrentPosition(udn);
        position = Duration(seconds: currentPosition.seconds);
      } catch (_) {
        // 直播与部分电视不支持进度查询。
      }
      final mappedState = switch (state) {
        native.TransportState.playing => CastSessionState.playing,
        native.TransportState.paused => CastSessionState.paused,
        native.TransportState.stopped ||
        native.TransportState.noMediaPresent => CastSessionState.stopped,
        native.TransportState.transitioning => CastSessionState.loading,
      };
      return CastPlaybackSnapshot(state: mappedState, position: position);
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
    try {
      await _api.stopDiscovery();
    } catch (_) {
      // 未完成初始化时 stopDiscovery 可能没有对应原生通道状态。
    }
    await _foundSubscription?.cancel();
    await _lostSubscription?.cancel();
    _foundSubscription = null;
    _lostSubscription = null;
    await _events?.dispose();
    _events = null;
    _onDevices = null;
  }

  Future<void> _shutdown() async {
    await stopDiscovery();
    try {
      await _api.shutdownUpnpService();
    } catch (_) {
      // 保证 Provider 切换仍可继续。
    }
    _nativeDevices.clear();
  }

  @override
  Future<void> dispose() => _shutdown();
}
