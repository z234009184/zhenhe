import 'dart:async';
import 'dart:io';

import 'package:get/get.dart';

import 'cast_diagnostics.dart';
import 'cast_media_relay.dart';
import 'cast_models.dart';
import 'cast_provider.dart';
import 'cast_relay_background.dart';
import 'providers/android_dlna_cast_provider.dart';
import 'providers/dart_dlna_cast_provider.dart';

class CastService extends GetxService {
  CastService({
    CastProvider? dartProvider,
    CastProvider? androidProvider,
    CastMediaRelay? relay,
    bool? isAndroid,
    this.receiverStartTimeout = const Duration(seconds: 15),
    this.androidPrimaryDiscoveryWindow = const Duration(seconds: 6),
  }) : _dartProvider = dartProvider ?? DartDlnaCastProvider(),
       _androidProvider = androidProvider ?? AndroidDlnaCastProvider(),
       _relay = relay ?? CastMediaRelay(),
       _isAndroid = isAndroid ?? Platform.isAndroid;

  final CastProvider _dartProvider;
  final CastProvider _androidProvider;
  final CastMediaRelay _relay;
  final bool _isAndroid;
  final Duration receiverStartTimeout;
  final Duration androidPrimaryDiscoveryWindow;
  final CastDiagnostics diagnostics = CastDiagnostics();

  final devices = <CastDevice>[].obs;
  final state = CastSessionState.idle.obs;
  final statusMessage = ''.obs;
  final isUsingRelay = false.obs;

  Timer? _fallbackTimer;
  CastProvider? _discoveryProvider;
  CastProvider? _activeProvider;
  CastDevice? _activeDevice;
  CastMediaRequest? _activeMedia;
  int _generation = 0;

  CastDiagnosticRecord? get latestDiagnostic => diagnostics.latest;
  bool get hasActiveSession => _activeDevice != null;

  Future<CastService> initialize() async {
    CastRelayBackground.configure(stopCast);
    return this;
  }

  Future<void> startDiscovery() async {
    final generation = ++_generation;
    await _stopDiscoveryOnly();
    final activeDevice = _activeDevice;
    if (activeDevice != null) {
      devices.assignAll(<CastDevice>[activeDevice]);
      state.value = CastSessionState.playing;
      statusMessage.value = '正在 ${activeDevice.name} 上播放';
      return;
    }
    devices.clear();
    state.value = CastSessionState.discovering;
    statusMessage.value = '正在搜索同一网络中的投屏设备…';

    if (_isAndroid) {
      try {
        _discoveryProvider = _androidProvider;
        await _androidProvider.startDiscovery(
          (found) => _acceptDevices(generation, found),
        );
        _fallbackTimer = Timer(androidPrimaryDiscoveryWindow, () {
          if (generation == _generation && devices.isEmpty) {
            unawaited(_startDartFallback(generation));
          }
        });
        return;
      } catch (_) {
        await _startDartFallback(generation);
        return;
      }
    }
    await _startDartProvider(generation);
  }

  Future<void> _startDartFallback(int generation) async {
    if (generation != _generation) return;
    _fallbackTimer?.cancel();
    _fallbackTimer = null;
    await _androidProvider.dispose();
    if (generation != _generation) return;
    statusMessage.value = '正在使用兼容模式继续搜索…';
    await _startDartProvider(generation);
  }

  Future<void> _startDartProvider(int generation) async {
    _discoveryProvider = _dartProvider;
    try {
      await _dartProvider.startDiscovery(
        (found) => _acceptDevices(generation, found),
      );
    } catch (error) {
      if (generation != _generation) return;
      state.value = CastSessionState.failed;
      statusMessage.value = '未能启动设备搜索，请检查本地网络权限';
      _recordFailure(
        provider: CastProviderKind.dartDlna,
        media: _activeMedia,
        stage: CastFailureStage.discovery,
        error: error,
        startedAt: DateTime.now(),
      );
    }
  }

  void _acceptDevices(int generation, List<CastDevice> found) {
    if (generation != _generation) return;
    final byKey = <String, CastDevice>{};
    for (final device in found) {
      byKey[device.deduplicationKey] = device;
    }
    devices.assignAll(byKey.values);
    if (devices.isNotEmpty) statusMessage.value = '请选择要投屏的设备';
  }

  Future<bool> startCast(
    CastDevice device,
    CastMediaRequest media, {
    Future<void> Function()? pauseLocal,
    Future<void> Function()? resumeLocal,
  }) async {
    if (media.url.trim().isEmpty) {
      statusMessage.value = '当前媒体没有可投屏地址';
      state.value = CastSessionState.failed;
      return false;
    }
    final startedAt = DateTime.now();
    final generation = ++_generation;
    _fallbackTimer?.cancel();
    _fallbackTimer = null;
    _activeDevice = device;
    _activeMedia = media;
    _activeProvider = _providerFor(device.provider);
    state.value = CastSessionState.connecting;
    statusMessage.value = '正在连接 ${device.name}…';
    isUsingRelay.value = false;

    try {
      await _stopDiscoveryOnly(except: _activeProvider);
      var currentDevice = device;
      var success = false;
      try {
        success = await _attemptCast(generation, currentDevice, media);
      } on CastException catch (error) {
        final canSwitchProvider =
            _isAndroid &&
            currentDevice.provider == CastProviderKind.androidJupnp &&
            (error.stage == CastFailureStage.setUri ||
                error.stage == CastFailureStage.play);
        if (!canSwitchProvider) rethrow;
        final fallbackDevice = await _findDartFallbackDevice(
          generation,
          currentDevice,
        );
        if (fallbackDevice == null) rethrow;
        currentDevice = fallbackDevice;
        _activeDevice = fallbackDevice;
        _activeProvider = _dartProvider;
        statusMessage.value = '正在使用兼容模式重新连接…';
        success = await _attemptCast(generation, currentDevice, media);
      }
      if (!success && generation == _generation) {
        state.value = CastSessionState.loading;
        statusMessage.value = '直连未起播，正在通过本地兼容链路重试…';
        final relayUrl = await _relay.start(
          media: media,
          receiverEndpoint: currentDevice.endpoint,
        );
        await CastRelayBackground.start();
        isUsingRelay.value = true;
        success = await _attemptCast(
          generation,
          currentDevice,
          media.copyWith(url: relayUrl, headers: const <String, String>{}),
        );
      }
      if (!success || generation != _generation) {
        throw const CastException(
          CastFailureStage.receiver,
          '电视在 15 秒内没有进入播放状态',
          code: 'receiver_start_timeout',
        );
      }
      await pauseLocal?.call();
      state.value = CastSessionState.playing;
      statusMessage.value = '已在 ${currentDevice.name} 上播放';
      diagnostics.add(
        CastDiagnosticRecord(
          createdAt: DateTime.now(),
          protocol: CastProtocol.dlna,
          provider: currentDevice.provider,
          isLive: media.isLive,
          mimeType: media.mimeType,
          usedRelay: isUsingRelay.value,
          elapsed: DateTime.now().difference(startedAt),
        ),
      );
      return true;
    } catch (error) {
      await resumeLocal?.call();
      final failure = error is CastException ? error : null;
      state.value = CastSessionState.failed;
      statusMessage.value = failure?.message ?? '投屏失败，请重试';
      _recordFailure(
        provider: device.provider,
        media: media,
        stage: failure?.stage ?? CastFailureStage.receiver,
        error: error,
        startedAt: startedAt,
      );
      await _relay.stop();
      await CastRelayBackground.stop();
      isUsingRelay.value = false;
      return false;
    }
  }

  Future<CastDevice?> _findDartFallbackDevice(
    int generation,
    CastDevice original,
  ) async {
    await _androidProvider.dispose();
    if (generation != _generation) return null;
    final completer = Completer<CastDevice?>();
    final originalHost = _endpointHost(original.endpoint);
    try {
      await _dartProvider.startDiscovery((found) {
        if (generation != _generation || completer.isCompleted) return;
        for (final candidate in found) {
          final sameHost =
              originalHost.isNotEmpty &&
              _endpointHost(candidate.endpoint) == originalHost;
          final sameName =
              candidate.name.trim().toLowerCase() ==
              original.name.trim().toLowerCase();
          if (sameHost || sameName) {
            completer.complete(candidate);
            return;
          }
        }
      });
      return await completer.future.timeout(
        const Duration(seconds: 5),
        onTimeout: () => null,
      );
    } finally {
      await _dartProvider.stopDiscovery();
    }
  }

  String _endpointHost(String endpoint) {
    final uri = Uri.tryParse(
      endpoint.contains('://') ? endpoint : 'http://$endpoint',
    );
    return uri?.host.toLowerCase() ?? '';
  }

  Future<bool> _attemptCast(
    int generation,
    CastDevice device,
    CastMediaRequest media,
  ) async {
    final provider = _activeProvider;
    if (provider == null) return false;
    await provider.setMedia(device, media);
    if (generation != _generation) return false;
    await provider.play(device);
    final deadline = DateTime.now().add(receiverStartTimeout);
    Duration previousPosition = Duration.zero;
    while (generation == _generation && DateTime.now().isBefore(deadline)) {
      try {
        final snapshot = await provider.playback(device);
        if (snapshot.isPlaying ||
            (!media.isLive && snapshot.position > previousPosition)) {
          return true;
        }
        previousPosition = snapshot.position;
      } catch (_) {
        // 状态接口短暂失败时继续等待，最终由超时统一分类。
      }
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    return false;
  }

  CastProvider _providerFor(CastProviderKind kind) {
    return switch (kind) {
      CastProviderKind.androidJupnp => _androidProvider,
      CastProviderKind.dartDlna => _dartProvider,
      CastProviderKind.airPlayRoutePicker => throw const CastException(
        CastFailureStage.receiver,
        'AirPlay 由系统播放器管理',
      ),
    };
  }

  Future<void> stopCast() async {
    ++_generation;
    final provider = _activeProvider;
    final device = _activeDevice;
    if (provider != null && device != null) {
      try {
        await provider.stop(device);
      } catch (_) {
        // 设备离线时仍继续本地清理。
      }
    }
    await _relay.stop();
    await CastRelayBackground.stop();
    isUsingRelay.value = false;
    _activeProvider = null;
    _activeDevice = null;
    _activeMedia = null;
    state.value = CastSessionState.stopped;
    statusMessage.value = '投屏已停止';
  }

  Future<void> closeDiscovery() async {
    ++_generation;
    await _stopDiscoveryOnly(except: _activeProvider);
    if (!hasActiveSession) {
      state.value = CastSessionState.idle;
      statusMessage.value = '';
    }
  }

  Future<void> _stopDiscoveryOnly({CastProvider? except}) async {
    _fallbackTimer?.cancel();
    _fallbackTimer = null;
    final provider = _discoveryProvider;
    _discoveryProvider = null;
    if (provider != null) await provider.stopDiscovery();
    if (identical(provider, _androidProvider) &&
        !identical(except, _androidProvider) &&
        _isAndroid) {
      await _androidProvider.dispose();
    }
  }

  void _recordFailure({
    required CastProviderKind provider,
    required CastMediaRequest? media,
    required CastFailureStage stage,
    required Object error,
    required DateTime startedAt,
  }) {
    diagnostics.add(
      CastDiagnosticRecord(
        createdAt: DateTime.now(),
        protocol: CastProtocol.dlna,
        provider: provider,
        isLive: media?.isLive ?? false,
        mimeType: media?.mimeType ?? 'unknown',
        usedRelay: isUsingRelay.value,
        elapsed: DateTime.now().difference(startedAt),
        failureStage: stage,
        errorCode: error is CastException
            ? error.code ?? error.runtimeType.toString()
            : error.runtimeType.toString(),
      ),
    );
  }

  @override
  void onClose() {
    ++_generation;
    _fallbackTimer?.cancel();
    unawaited(_relay.stop());
    unawaited(CastRelayBackground.stop());
    unawaited(_dartProvider.dispose());
    unawaited(_androidProvider.dispose());
    super.onClose();
  }
}
