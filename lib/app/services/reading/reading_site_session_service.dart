import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../data/reading/reading_source.dart';

abstract class ReadingSecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// HTTP 请求只在当前阅读会话内暂存 Cookie；持久登录态由设备 WebView 管理。
class ReadingMemorySecretStore implements ReadingSecretStore {
  final _values = <String, String>{};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }
}

class ReadingSiteCookie {
  const ReadingSiteCookie({
    required this.name,
    required this.value,
    required this.domain,
    this.path = '/',
    this.expiresAt,
    this.secure = true,
    this.httpOnly = false,
  });

  final String name;
  final String value;
  final String domain;
  final String path;
  final DateTime? expiresAt;
  final bool secure;
  final bool httpOnly;

  bool matchesHost(String host) {
    final cookieDomain = domain.toLowerCase().replaceFirst(RegExp(r'^\.'), '');
    if (cookieDomain.split('.').length < 2) return false;
    final normalized = host.toLowerCase();
    return normalized == cookieDomain || normalized.endsWith('.$cookieDomain');
  }

  bool get isExpired =>
      expiresAt != null && !expiresAt!.isAfter(DateTime.now());

  bool appliesTo(Uri url) {
    return matchesHost(url.host) &&
        (url.path.isEmpty ? '/' : url.path).startsWith(path) &&
        (!secure || url.scheme == 'https') &&
        !isExpired;
  }

  Map<String, Object?> toJson() => {
    'name': name,
    'value': value,
    'domain': domain,
    'path': path,
    'expiresAt': expiresAt?.millisecondsSinceEpoch,
    'secure': secure,
    'httpOnly': httpOnly,
  };

  factory ReadingSiteCookie.fromJson(Map<String, dynamic> json) =>
      ReadingSiteCookie(
        name: json['name'] as String,
        value: json['value'] as String,
        domain: json['domain'] as String,
        path: json['path'] as String? ?? '/',
        expiresAt: json['expiresAt'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(json['expiresAt'] as int),
        secure: json['secure'] as bool? ?? true,
        httpOnly: json['httpOnly'] as bool? ?? false,
      );
}

/// 一次阅读会话只属于固定 Danbo 用户；站点 Cookie 持久化由 WebView 负责。
class ReadingSiteSessionService {
  ReadingSiteSessionService({
    required this.userId,
    required this.currentUserId,
    required this.storage,
  });

  final String userId;
  final String? Function() currentUserId;
  final ReadingSecretStore storage;
  final Map<String, List<ReadingSiteCookie>> _cache = {};
  bool _closed = false;

  bool get active => !_closed && currentUserId() == userId;

  void check() {
    if (!active) throw StateError('阅读站点会话已失效');
  }

  String _key(ReadingSource source) =>
      'reading_site_v1_${sha256.convert(utf8.encode('$userId\n${source.id}'))}';

  Future<List<ReadingSiteCookie>> cookies(ReadingSource source) async {
    check();
    final cached = _cache[source.id];
    if (cached != null) return List.unmodifiable(cached);
    final raw = await storage.read(_key(source));
    check();
    if (raw == null) return const [];
    try {
      final value = jsonDecode(raw);
      if (value is! List) throw const FormatException();
      final result = value
          .map(
            (item) => ReadingSiteCookie.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .where(
            (cookie) =>
                cookie.name.isNotEmpty &&
                cookie.value.isNotEmpty &&
                !cookie.isExpired &&
                source.authHosts.any(cookie.matchesHost),
          )
          .toList();
      _cache[source.id] = result;
      return List.unmodifiable(result);
    } catch (_) {
      throw const FormatException('阅读站点会话数据损坏，请退出该站点登录');
    }
  }

  Future<bool> hasSession(ReadingSource source) async =>
      (await cookies(source)).any((cookie) => !cookie.isExpired);

  Future<String?> cookieHeader(ReadingSource source, Uri url) async {
    check();
    if (!source.enabledCookieJar || source.authPolicy == 'none') return null;
    if (url.scheme != 'https' || !source.allowsAuthHost(url.host)) return null;
    final values = (await cookies(source))
        .where((cookie) => cookie.appliesTo(url))
        .map((cookie) => '${cookie.name}=${cookie.value}')
        .toList();
    check();
    return values.isEmpty ? null : values.join('; ');
  }

  Future<void> save(
    ReadingSource source,
    Iterable<ReadingSiteCookie> incoming,
  ) async {
    check();
    final result = <String, ReadingSiteCookie>{};
    for (final cookie in await cookies(source)) {
      result['${cookie.domain}\n${cookie.path}\n${cookie.name}'] = cookie;
    }
    for (final cookie in incoming) {
      if (cookie.name.isEmpty ||
          cookie.value.isEmpty ||
          cookie.name.contains(RegExp(r'[\r\n;]')) ||
          cookie.value.contains(RegExp(r'[\r\n;]')) ||
          cookie.isExpired ||
          !source.authHosts.any(cookie.matchesHost)) {
        continue;
      }
      result['${cookie.domain}\n${cookie.path}\n${cookie.name}'] = cookie;
    }
    check();
    final next = result.values.toList();
    await storage.write(
      _key(source),
      jsonEncode(next.map((e) => e.toJson()).toList()),
    );
    check();
    _cache[source.id] = next;
  }

  Future<void> clear(ReadingSource source) async {
    check();
    await storage.delete(_key(source));
    check();
    _cache.remove(source.id);
  }

  void invalidate() {
    _closed = true;
    _cache.clear();
  }
}
