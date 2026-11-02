import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_playback_device.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api.dart';

class Adapter implements HttpClientAdapter {
  Adapter({this.fail = false});
  final bool fail;
  int calls = 0;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    if (fail) return ResponseBody.fromString('private response', 500);
    expect(options.uri.path, '/service/2/device_register/');
    expect(options.data, isA<Uint8List>());
    expect((options.data as Uint8List).sublist(0, 6), [
      0x74,
      0x63,
      0x05,
      0x10,
      0,
      0,
    ]);
    return ResponseBody.fromString(
      jsonEncode({
        'device_id_str': '1234567890123456789',
        'install_id_str': '2345678901234567890',
      }),
      200,
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('并发注册只发一次请求并复用匿名身份', () async {
    final adapter = Adapter();
    final device = HongguoPlaybackDevice(
      dio: Dio()..httpClientAdapter = adapter,
    );
    final result = await Future.wait([device.resolve(), device.resolve()]);
    expect(adapter.calls, 1);
    expect(result[0].deviceId, '1234567890123456789');
    expect(result[0].installId, '2345678901234567890');
    expect(result[0].cdid, result[1].cdid);
  });

  test('注册失败时共享错误并在冷却期内不重复请求', () async {
    final adapter = Adapter(fail: true);
    final device = HongguoPlaybackDevice(
      dio: Dio()..httpClientAdapter = adapter,
    );
    for (var i = 0; i < 2; i++) {
      await expectLater(
        device.resolve(),
        throwsA(isA<ShortplayApiException>()),
      );
    }
    expect(adapter.calls, 1);
  });
}
