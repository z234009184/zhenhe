import 'dart:convert';
import 'dart:io';
import 'package:zhenhe/app/services/reading/reading_supabase_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// 本机 HTTP 契约测试，所有账号与令牌均为测试桩，不连接线上认证服务。
void main() {
  late HttpServer server;
  late SupabaseClient client;
  var offsets = <int>[];
  var failSecond = false;
  setUp(() async {
    offsets = [];
    failSecond = false;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      await request.drain<void>();
      request.response.headers.contentType = ContentType.json;
      if (request.uri.path == '/auth/v1/token') {
        request.response.write(
          jsonEncode({
            'access_token':
                '${base64Url.encode(utf8.encode('{"alg":"none"}'))}.${base64Url.encode(utf8.encode('{"sub":"test-user","exp":4102444800}'))}.test',
            'refresh_token': 'local-test-only',
            'token_type': 'bearer',
            'expires_in': 3600,
            'user': {
              'id': 'test-user',
              'app_metadata': {},
              'user_metadata': {},
              'aud': 'authenticated',
              'created_at': '2026-01-01T00:00:00Z',
            },
          }),
        );
      } else {
        final offset = int.parse(request.uri.queryParameters['offset'] ?? '0');
        offsets.add(offset);
        expect(request.uri.path, '/rest/v1/reading_sources');
        expect(request.uri.queryParameters['enabled'], 'eq.true');
        expect(
          request.uri.queryParameters['order'],
          'sort_order.asc.nullslast,id.asc.nullslast',
        );
        if (failSecond && offset > 0) {
          request.response.statusCode = 403;
          request.response.write(
            jsonEncode({'code': '42501', 'message': 'permission denied'}),
          );
        } else {
          request.response.write(
            jsonEncode(
              List.generate(
                offset == 0 ? 200 : 1,
                (i) => {'id': '${offset + i}'},
              ),
            ),
          );
        }
      }
      await request.response.close();
    });
    client = SupabaseClient(
      'http://127.0.0.1:${server.port}',
      'local-test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
  });
  tearDown(() async {
    await client.dispose();
    await server.close(force: true);
  });
  Future<void> login() => client.auth
      .signInWithPassword(
        email: 'reader@example.invalid',
        password: 'local-test-only',
      )
      .then((_) {});
  test('未登录直接拒绝，不发书源请求', () async {
    await expectLater(
      ReadingSupabaseLoader(client, 'test-user').call(),
      throwsStateError,
    );
    expect(offsets, isEmpty);
  });
  test('已登录分页取得完整快照', () async {
    await login();
    final rows = await ReadingSupabaseLoader(client, 'test-user').call();
    expect(rows, hasLength(201));
    expect(offsets, [0, 200]);
  });
  test('后一页权限失败向上传递，不交付不完整快照', () async {
    await login();
    failSecond = true;
    await expectLater(
      ReadingSupabaseLoader(client, 'test-user').call(),
      throwsA(isA<PostgrestException>()),
    );
  });
}
