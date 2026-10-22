import 'package:zhenhe/app/services/casting/cast_models.dart';
import 'package:zhenhe/app/services/casting/cast_provider.dart';
import 'package:zhenhe/app/services/casting/cast_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android 首选发现有设备时不会启动 Dart Provider', () async {
    final native = _FakeProvider(CastProviderKind.androidJupnp)
      ..discoveryDevices = const <CastDevice>[
        CastDevice(
          id: 'tv',
          udn: 'uuid:tv',
          name: '电视',
          endpoint: '192.168.1.2:1400',
          provider: CastProviderKind.androidJupnp,
        ),
      ];
    final dart = _FakeProvider(CastProviderKind.dartDlna);
    final service = CastService(
      androidProvider: native,
      dartProvider: dart,
      isAndroid: true,
      androidPrimaryDiscoveryWindow: const Duration(milliseconds: 20),
    );

    await service.startDiscovery();
    await Future<void>.delayed(const Duration(milliseconds: 40));

    expect(native.startDiscoveryCount, 1);
    expect(dart.startDiscoveryCount, 0);
    expect(service.devices.single.udn, 'uuid:tv');
    service.onClose();
  });

  test('Android 首选无设备时先释放再启动 Dart Provider', () async {
    final native = _FakeProvider(CastProviderKind.androidJupnp);
    final dart = _FakeProvider(CastProviderKind.dartDlna);
    final service = CastService(
      androidProvider: native,
      dartProvider: dart,
      isAndroid: true,
      androidPrimaryDiscoveryWindow: const Duration(milliseconds: 10),
    );

    await service.startDiscovery();
    await Future<void>.delayed(const Duration(milliseconds: 40));

    expect(native.disposeCount, 1);
    expect(dart.startDiscoveryCount, 1);
    expect(native.disposedBefore(dart.startedAt), isTrue);
    service.onClose();
  });

  test('远端确认播放后才暂停本地播放器', () async {
    final dart = _FakeProvider(CastProviderKind.dartDlna)
      ..snapshots.addAll(const <CastPlaybackSnapshot>[
        CastPlaybackSnapshot(state: CastSessionState.loading),
        CastPlaybackSnapshot(state: CastSessionState.playing),
      ]);
    final service = CastService(
      dartProvider: dart,
      androidProvider: _FakeProvider(CastProviderKind.androidJupnp),
      isAndroid: false,
      receiverStartTimeout: const Duration(seconds: 3),
    );
    var pauseCount = 0;
    final success = await service.startCast(
      const CastDevice(
        id: 'tv',
        name: '电视',
        endpoint: '192.168.1.2:1400',
        provider: CastProviderKind.dartDlna,
      ),
      const CastMediaRequest(
        url: 'https://example.com/video.mp4',
        title: '测试视频',
        mimeType: 'video/mp4',
        isLive: false,
      ),
      pauseLocal: () async => pauseCount++,
    );

    expect(success, isTrue);
    expect(pauseCount, 1);
    expect(dart.playbackCount, 2);
    expect(service.state.value, CastSessionState.playing);
    service.onClose();
  });

  test('Android 原生 SOAP 失败后释放并匹配 Dart 设备重试', () async {
    final native = _FakeProvider(CastProviderKind.androidJupnp)
      ..setMediaError = const CastException(CastFailureStage.setUri, '不兼容');
    final dart = _FakeProvider(CastProviderKind.dartDlna)
      ..discoveryDevices = const <CastDevice>[
        CastDevice(
          id: 'dart-tv',
          name: '客厅电视',
          endpoint: 'http://192.168.1.2:1400',
          provider: CastProviderKind.dartDlna,
        ),
      ]
      ..snapshots.add(
        const CastPlaybackSnapshot(state: CastSessionState.playing),
      );
    final service = CastService(
      androidProvider: native,
      dartProvider: dart,
      isAndroid: true,
    );

    final success = await service.startCast(
      const CastDevice(
        id: 'native-tv',
        udn: 'uuid:tv',
        name: '客厅电视',
        endpoint: '192.168.1.2:1400',
        provider: CastProviderKind.androidJupnp,
      ),
      const CastMediaRequest(
        url: 'https://example.com/video.mp4',
        title: '测试视频',
        mimeType: 'video/mp4',
        isLive: false,
      ),
    );

    expect(success, isTrue);
    expect(native.disposeCount, 1);
    expect(dart.setMediaCount, 1);
    service.onClose();
  });
}

class _FakeProvider implements CastProvider {
  _FakeProvider(this.kind);

  @override
  final CastProviderKind kind;
  List<CastDevice> discoveryDevices = <CastDevice>[];
  final List<CastPlaybackSnapshot> snapshots = <CastPlaybackSnapshot>[];
  int startDiscoveryCount = 0;
  int disposeCount = 0;
  int playbackCount = 0;
  int setMediaCount = 0;
  CastException? setMediaError;
  DateTime? startedAt;
  DateTime? disposedAt;

  bool disposedBefore(DateTime? other) =>
      disposedAt != null && other != null && !disposedAt!.isAfter(other);

  @override
  Future<void> startDiscovery(void Function(List<CastDevice>) onDevices) async {
    startDiscoveryCount++;
    startedAt = DateTime.now();
    onDevices(discoveryDevices);
  }

  @override
  Future<CastPlaybackSnapshot> playback(CastDevice device) async {
    final index = playbackCount++;
    return snapshots[index.clamp(0, snapshots.length - 1)];
  }

  @override
  Future<void> dispose() async {
    disposeCount++;
    disposedAt = DateTime.now();
  }

  @override
  Future<void> pause(CastDevice device) async {}

  @override
  Future<void> play(CastDevice device) async {}

  @override
  Future<void> seek(CastDevice device, Duration position) async {}

  @override
  Future<void> setMedia(CastDevice device, CastMediaRequest media) async {
    setMediaCount++;
    final error = setMediaError;
    if (error != null) throw error;
  }

  @override
  Future<void> stop(CastDevice device) async {}

  @override
  Future<void> stopDiscovery() async {}
}
