import 'package:zhenhe/app/data/reading/reading_source.dart';
import 'package:zhenhe/app/services/reading/reading_site_session_service.dart';
import 'package:flutter_test/flutter_test.dart';

class MemorySecretStore implements ReadingSecretStore {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

ReadingSource fixture() => ReadingSource.fromDefinition({
  'bookSourceName': '测试登录源',
  'bookSourceUrl': 'https://www.example.com',
  'searchUrl': '/search?q={{key}}',
  'authPolicy': 'required',
  'loginUrl': 'https://login.example.com',
  'enabledCookieJar': true,
  'ruleSearch': {'bookList': '.book', 'name': 'h2@text', 'bookUrl': 'a@href'},
  'ruleBookInfo': {'name': 'h1@text'},
  'ruleToc': {
    'chapterList': '.chapters a',
    'chapterName': 'text',
    'chapterUrl': 'href',
  },
  'ruleContent': {'content': '#content@text'},
});

void main() {
  test('Cookie 只发给允许的站点和匹配路径，过期值失效', () async {
    final store = MemorySecretStore();
    final service = ReadingSiteSessionService(
      userId: 'u1',
      currentUserId: () => 'u1',
      storage: store,
    );
    final source = fixture();
    await service.save(source, [
      const ReadingSiteCookie(
        name: 'session',
        value: 'private',
        domain: '.example.com',
        path: '/book',
      ),
      ReadingSiteCookie(
        name: 'old',
        value: 'expired',
        domain: '.example.com',
        expiresAt: DateTime.now().subtract(const Duration(seconds: 1)),
      ),
    ]);
    expect(await service.hasSession(source), isTrue);
    expect(
      await service.cookieHeader(
        source,
        Uri.parse('https://www.example.com/book/1'),
      ),
      'session=private',
    );
    expect(
      await service.cookieHeader(
        source,
        Uri.parse('https://www.example.com/search'),
      ),
      isNull,
    );
    expect(
      await service.cookieHeader(
        source,
        Uri.parse('https://evil.example.com/book/1'),
      ),
      isNull,
    );
    expect(
      await service.cookieHeader(
        source,
        Uri.parse('http://www.example.com/book/1'),
      ),
      isNull,
    );
    expect(store.values.values.single, isNot(contains('expired')));
  });

  test('账号切换使旧会话失效，原账号重新登录后可恢复', () async {
    final store = MemorySecretStore();
    var current = 'u1';
    final source = fixture();
    final first = ReadingSiteSessionService(
      userId: 'u1',
      currentUserId: () => current,
      storage: store,
    );
    await first.save(source, [
      const ReadingSiteCookie(
        name: 'sid',
        value: 'u1-cookie',
        domain: 'www.example.com',
      ),
    ]);
    current = 'u2';
    first.invalidate();
    await expectLater(
      first.cookieHeader(source, Uri.parse(source.sourceUrl)),
      throwsStateError,
    );
    final second = ReadingSiteSessionService(
      userId: 'u2',
      currentUserId: () => current,
      storage: store,
    );
    expect(await second.hasSession(source), isFalse);
    current = 'u1';
    final restored = ReadingSiteSessionService(
      userId: 'u1',
      currentUserId: () => current,
      storage: store,
    );
    expect(
      await restored.cookieHeader(source, Uri.parse(source.sourceUrl)),
      'sid=u1-cookie',
    );
    await restored.clear(source);
    expect(await restored.hasSession(source), isFalse);
  });
}
