import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_playback_device.dart';
import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_signed_media.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api.dart';

const vid = '7700946421087751193';
const fallback = 'https://api5-normal-sinfonlineb.fqnovel.com/fallback';
Map<String, dynamic> row({Object? encrypt = false, int size = 1080}) => {
  'codec_type': 'h264',
  'vwidth': size,
  'vheight': size * 2,
  'quality_desc': '${size}p',
  'main_url': 'https://qznovelvod.com/test.mp4',
  if (encrypt != null) 'encrypt_info': {'encrypt': encrypt},
};
Map<String, dynamic> model({
  Object? rows,
  String id = 'same',
  double duration = 60,
}) => {
  'video_id': id,
  'video_duration': duration,
  'video_list': rows ?? {'hd': row()},
};
ResponseBody json(Object value) =>
    ResponseBody.fromString(jsonEncode(value), 200);
ResponseBody nested(Object value) => json({
  'code': 0,
  'data': {
    '1004': {
      vid: {'video_model': value},
    },
  },
});
const legacyPath = '/novel/player/multi_video_model/v1/';
bool isLegacy(RequestOptions request) => request.uri.path == legacyPath;

class Adapter implements HttpClientAdapter {
  Adapter(this.handler);
  final FutureOr<ResponseBody> Function(RequestOptions) handler;
  final calls = <RequestOptions>[];
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancelFuture,
  ) async {
    calls.add(options);
    return await handler(options);
  }

  @override
  void close({bool force = false}) {}
}

HongguoSignedMedia signer(Adapter adapter) => HongguoSignedMedia(
  dio: Dio()..httpClientAdapter = adapter,
  identityProvider: ({rejected}) async =>
      const HongguoPlaybackIdentity('123', '456', 'fixture'),
);

void main() {
  for (final cancel in [false, true]) {
    testWidgets('空包恢复等待一秒，取消立即结束 cancel=$cancel', (tester) async {
      final adapter = Adapter(
        (request) => isLegacy(request)
            ? nested(model())
            : ResponseBody.fromString('', 200),
      );
      final api = signer(adapter);
      addTearDown(api.dispose);
      final token = CancelToken();
      var done = false;
      Object? failure;
      api
          .fetchAppPlayUrl(vid, cancelToken: token)
          .then<void>(
            (_) => done = true,
            onError: (Object error) {
              done = true;
              failure = error;
            },
          );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 999));
      expect(adapter.calls, hasLength(2));
      expect(done, isFalse);
      if (cancel) token.cancel();
      await tester.pump(
        cancel ? Duration.zero : const Duration(milliseconds: 1),
      );
      expect(done, isTrue);
      expect(adapter.calls, hasLength(cancel ? 2 : 3));
      if (cancel) {
        expect(failure, isA<DioException>());
      } else {
        expect(failure, isNull);
      }
    });
  }

  for (final status in [403, 429, 200]) {
    test('二次注册明确拒绝后停止旧接口恢复 status=$status', () async {
      var registrations = 0;
      final adapter = Adapter((request) {
        if (request.uri.path == '/service/2/device_register/') {
          registrations++;
          if (registrations == 1) {
            return json({'device_id_str': '123', 'install_id_str': '456'});
          }
          return ResponseBody.fromString('{"code":1}', status);
        }
        return ResponseBody.fromString('', 200);
      });
      final api = HongguoSignedMedia(dio: Dio()..httpClientAdapter = adapter);
      addTearDown(api.dispose);
      await expectLater(
        api.fetchAppPlayUrl(vid, cancelToken: CancelToken()),
        throwsA(isA<ShortplayApiException>()),
      );
      expect(registrations, 2);
      expect(
        adapter.calls.where(
          (request) => request.uri.path != '/service/2/device_register/',
        ),
        hasLength(2),
      );
      // 冷却期仍保留拒绝性质，不能用旧身份继续取流。
      await expectLater(
        api.fetchAppPlayUrl(vid, cancelToken: CancelToken()),
        throwsA(isA<ShortplayApiException>()),
      );
      expect(adapter.calls, hasLength(4));
    });
  }

  test('签名 POST 不跟随重定向，也不转发签名到新查询串', () async {
    final adapter = Adapter(
      (_) => ResponseBody.fromString(
        '',
        302,
        headers: {
          'location': ['$fallback?changed=1'],
        },
      ),
    );
    final api = signer(adapter);
    addTearDown(api.dispose);
    await expectLater(
      api.fetchAppPlayUrl(vid, cancelToken: CancelToken()),
      throwsA(isA<ShortplayApiException>()),
    );
    expect(adapter.calls, hasLength(1));
    expect(adapter.calls.single.method, 'POST');
  });

  test('旧接口请求压缩正文并对实际传输字节生成摘要', () async {
    final adapter = Adapter(
      (request) => isLegacy(request)
          ? nested(model())
          : ResponseBody.fromString('', 200),
    );
    final api = signer(adapter);
    addTearDown(api.dispose);
    await api.fetchAppPlayUrl(vid, cancelToken: CancelToken());
    final request = adapter.calls.last;
    expect(request.uri.queryParameters['version_code'], '74332');
    expect(
      request.headers['User-Agent'],
      startsWith('com.phoenix.read/74332 '),
    );
    expect(request.headers['Content-Encoding'], 'gzip');
    final body = request.data as List<int>;
    expect(jsonDecode(utf8.decode(gzip.decode(body)))['mixed_video_id_map'], {
      '1004': [vid],
    });
    expect(request.headers['x-ss-stub'], md5.convert(body).toString());
  });

  for (final stringModel in [false, true]) {
    test('优先 v5 player POST 解析嵌套模型 string=$stringModel', () async {
      final adapter = Adapter(
        (_) => nested(stringModel ? jsonEncode(model()) : model()),
      );
      final api = signer(adapter);
      addTearDown(api.dispose);
      final source = await api.fetchAppPlayUrl(vid, cancelToken: CancelToken());
      expect(source.url.path, '/test.mp4');
      expect(source.keyHex, '');
      expect(adapter.calls, hasLength(1));
      final post = adapter.calls.last;
      expect(post.method, 'POST');
      expect(post.uri.path, '/novel/player/multi_video_model/player/v1');
      expect(post.uri.queryParameters, containsPair('aid', '8662'));
      expect(post.uri.queryParameters, containsPair('version_code', '74332'));
      expect(post.uri.queryParameters, containsPair('device_id', '123'));
      expect(post.uri.queryParameters, containsPair('iid', '456'));
      expect(post.headers['User-Agent'], startsWith('com.phoenix.read/73932 '));
      expect(post.headers['Content-Encoding'], 'gzip');
      expect(post.headers, contains('x-medusa'));
      expect(post.headers, contains('x-helios'));
      expect(post.headers, contains('x-khronos'));
      expect(post.headers['x-ss-stub'], isNotNull);
      final body = post.data as List<int>;
      expect(jsonDecode(utf8.decode(gzip.decode(body)))['dr_scene'], 'player');
      expect(
        post.headers['x-ss-stub'],
        md5.convert(body).toString().toUpperCase(),
      );
    });
  }

  test('内联缺少加密信息时仅通过同片同长度备用模型恢复', () async {
    final inline = model(rows: [row(encrypt: null)])
      ..['fallback_api'] = fallback;
    final adapter = Adapter(
      (request) => request.uri.toString() == fallback
          ? json({
              'video_info': {'data': model()},
            })
          : nested(inline),
    );
    final api = signer(adapter);
    addTearDown(api.dispose);
    final source = await api.fetchAppPlayUrl(vid, cancelToken: CancelToken());
    expect(source.url.path, '/test.mp4');
    expect(adapter.calls, hasLength(2));
    expect(adapter.calls.last.uri.toString(), fallback);
  });

  test('内联最佳档缺少解密信息时不能悄悄选择低分辨率', () async {
    final inline = model(rows: [row(encrypt: null), row(size: 720)])
      ..['fallback_api'] = fallback;
    final adapter = Adapter(
      (request) => request.uri.toString() == fallback
          ? json({
              'video_info': {'data': model()},
            })
          : nested(inline),
    );
    final api = signer(adapter);
    addTearDown(api.dispose);
    final source = await api.fetchAppPlayUrl(vid, cancelToken: CancelToken());
    expect(source.definition, '1080p');
    expect(adapter.calls, hasLength(2));
  });

  test('缺少 H264 密钥时仍允许更高分辨率的完整 HEVC 候选', () async {
    final hevc = row()..['codec_type'] = 'hevc';
    final adapter = Adapter(
      (_) => nested(model(rows: [row(encrypt: null, size: 720), hevc])),
    );
    final api = signer(adapter);
    addTearDown(api.dispose);
    final source = await api.fetchAppPlayUrl(vid, cancelToken: CancelToken());
    expect(source.definition, '1080p');
    expect(source.codec, 'hevc');
    expect(adapter.calls, hasLength(1));
  });

  for (final invalid in [
    model(id: 'other'),
    model(duration: 10),
    model(rows: [row(size: 720)]),
    model(rows: [row(encrypt: true)]),
    model(rows: [row(encrypt: null)]),
  ]) {
    test('备用模型不能更换视频、缩短时长、降清晰度或缺少密钥 ${jsonEncode(invalid)}', () async {
      final inline = model(rows: [row(encrypt: null)])
        ..['fallback_api'] = fallback;
      final adapter = Adapter(
        (request) => request.uri.toString() == fallback
            ? json({
                'video_info': {'data': invalid},
              })
            : nested(inline),
      );
      final api = signer(adapter);
      addTearDown(api.dispose);
      await expectLater(
        api.fetchAppPlayUrl(vid, cancelToken: CancelToken()),
        throwsA(isA<ShortplayApiException>()),
      );
      expect(adapter.calls, hasLength(2));
    });
  }

  test('明确加密但缺密钥时不回退也不返回无密钥源', () async {
    final inline = model(rows: [row(encrypt: true)])
      ..['fallback_api'] = fallback;
    final adapter = Adapter((_) => nested(inline));
    final api = signer(adapter);
    addTearDown(api.dispose);
    await expectLater(
      api.fetchAppPlayUrl(vid, cancelToken: CancelToken()),
      throwsA(isA<ShortplayApiException>()),
    );
    expect(adapter.calls, hasLength(1));
  });

  for (final response in [
    ResponseBody.fromString('', 403),
    json({'code': 1}),
    json({'data': {}}),
  ]) {
    test('明确拒绝和缺少指定分集不扩大重试 ${response.statusCode}', () async {
      final adapter = Adapter((_) => response);
      final api = signer(adapter);
      addTearDown(api.dispose);
      await expectLater(
        api.fetchAppPlayUrl(vid, cancelToken: CancelToken()),
        throwsA(isA<ShortplayApiException>()),
      );
      expect(adapter.calls, hasLength(1));
    });
  }

  test('v5 主备域名与旧接口均空响应后停止', () async {
    final adapter = Adapter((_) => ResponseBody.fromString('', 200));
    final api = signer(adapter);
    addTearDown(api.dispose);
    await expectLater(
      api.fetchAppPlayUrl(vid, cancelToken: CancelToken()),
      throwsA(isA<ShortplayApiException>()),
    );
    expect(adapter.calls, hasLength(3));
    expect(adapter.calls[1].uri.host, contains('sinfonlinea'));
  });

  test('模型请求超过总预算时取消传输并停止重试', () async {
    final adapter = Adapter((request) async {
      await request.cancelToken!.whenCancel;
      throw request.cancelToken!.cancelError!;
    });
    final api = signer(adapter);
    addTearDown(api.dispose);
    await expectLater(
      api.fetchAppPlayUrl(vid, cancelToken: CancelToken()),
      throwsA(
        isA<ShortplayApiException>().having(
          (e) => e.toString(),
          '阶段',
          contains('超时'),
        ),
      ),
    );
    expect(adapter.calls, hasLength(1));
    expect(adapter.calls.single.cancelToken!.isCancelled, isTrue);
  });

  testWidgets('注册有独立 8 秒预算，超时后进入冷却且不请求模型', (tester) async {
    final adapter = Adapter((request) async {
      await request.cancelToken!.whenCancel;
      throw request.cancelToken!.cancelError!;
    });
    final api = HongguoSignedMedia(dio: Dio()..httpClientAdapter = adapter);
    addTearDown(api.dispose);
    Object? failure;
    api
        .fetchAppPlayUrl(vid, cancelToken: CancelToken())
        .then<void>(
          (_) => fail('注册超时不能返回片源'),
          onError: (Object error) {
            failure = error;
          },
        );
    await tester.pump();
    await tester.pump(const Duration(seconds: 8));
    expect(failure, isA<ShortplayApiException>());
    expect(adapter.calls.single.uri.path, '/service/2/device_register/');
    await expectLater(
      api.fetchAppPlayUrl(vid, cancelToken: CancelToken()),
      throwsA(isA<ShortplayApiException>()),
    );
    expect(adapter.calls, hasLength(1));
  });

  test('二次注册临时失败仍以原身份尝试一次旧 POST', () async {
    var registrations = 0;
    final adapter = Adapter(
      (request) => isLegacy(request)
          ? nested(model())
          : ResponseBody.fromString('', 200),
    );
    final api = HongguoSignedMedia(
      dio: Dio()..httpClientAdapter = adapter,
      identityProvider: ({rejected}) async {
        registrations++;
        if (rejected != null) throw const ShortplayApiException('注册失败');
        return const HongguoPlaybackIdentity('123', '456', 'fixture');
      },
    );
    addTearDown(api.dispose);
    final source = await api.fetchAppPlayUrl(vid, cancelToken: CancelToken());
    expect(source.url.path, '/test.mp4');
    expect(registrations, 2);
    expect(adapter.calls, hasLength(3));
    expect(adapter.calls.last.uri.queryParameters['device_id'], '123');
  });

  test('模型预算不足以重新注册时仍尝试旧 POST', () async {
    var now = DateTime(2026);
    var registrations = 0;
    final adapter = Adapter((request) {
      if (!isLegacy(request)) {
        now = now.add(const Duration(seconds: 5));
        return ResponseBody.fromString('', 200);
      }
      return nested(model());
    });
    final api = HongguoSignedMedia(
      dio: Dio()..httpClientAdapter = adapter,
      now: () => now,
      identityProvider: ({rejected}) async {
        registrations++;
        return const HongguoPlaybackIdentity('123', '456', 'fixture');
      },
    );
    addTearDown(api.dispose);
    await api.fetchAppPlayUrl(vid, cancelToken: CancelToken());
    expect(registrations, 1);
    expect(adapter.calls, hasLength(3));
    expect(adapter.calls.last.receiveTimeout, const Duration(seconds: 2));
  });

  test('取消正在进行的真实注册传输并允许下次重新注册', () async {
    final started = Completer<void>();
    final adapter = Adapter((request) async {
      if (request.uri.path == '/service/2/device_register/') {
        if (!started.isCompleted) {
          started.complete();
          await request.cancelToken!.whenCancel;
          throw request.cancelToken!.cancelError!;
        }
        return json({'device_id_str': '123', 'install_id_str': '456'});
      }
      return nested(model());
    });
    final api = HongguoSignedMedia(dio: Dio()..httpClientAdapter = adapter);
    addTearDown(api.dispose);
    final token = CancelToken();
    final task = api.fetchAppPlayUrl(vid, cancelToken: token);
    final assertion = expectLater(task, throwsA(isA<DioException>()));
    await started.future;
    token.cancel();
    await assertion;
    final source = await api.fetchAppPlayUrl(vid, cancelToken: CancelToken());
    expect(source.url.path, '/test.mp4');
    expect(
      adapter.calls.where((r) => r.uri.path == '/service/2/device_register/'),
      hasLength(2),
    );
  });
}
