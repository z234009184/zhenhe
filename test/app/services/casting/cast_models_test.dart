import 'package:zhenhe/app/services/casting/cast_diagnostics.dart';
import 'package:zhenhe/app/services/casting/cast_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('设备优先按 UDN 去重', () {
    const first = CastDevice(
      id: 'a',
      udn: 'UUID:TV-1',
      name: '客厅电视',
      endpoint: 'http://192.168.1.2:1400',
      provider: CastProviderKind.androidJupnp,
    );
    const second = CastDevice(
      id: 'b',
      udn: 'uuid:tv-1',
      name: '另一个名称',
      endpoint: 'http://192.168.1.3:1400',
      provider: CastProviderKind.dartDlna,
    );

    expect(first.deduplicationKey, second.deduplicationKey);
  });

  test('媒体类型识别忽略查询参数', () {
    expect(
      CastMediaRequest.inferMimeType(
        'https://example.com/live.m3u8?token=secret',
      ),
      'application/vnd.apple.mpegurl',
    );
  });

  test('诊断摘要不包含媒体地址和设备信息', () {
    final diagnostics = CastDiagnostics(capacity: 1);
    diagnostics.add(
      CastDiagnosticRecord(
        createdAt: DateTime(2026),
        protocol: CastProtocol.dlna,
        provider: CastProviderKind.dartDlna,
        isLive: false,
        mimeType: 'video/mp4',
        usedRelay: true,
        elapsed: const Duration(milliseconds: 1200),
        failureStage: CastFailureStage.receiver,
        errorCode: 'timeout https://secret.example/video.mp4?token=abc',
      ),
    );

    final summary = diagnostics.latest!.summary;
    expect(summary, contains('失败:receiver'));
    expect(summary, isNot(contains('secret.example')));
    expect(summary, isNot(contains('token=abc')));
  });
}
