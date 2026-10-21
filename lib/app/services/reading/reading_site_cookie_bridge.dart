import 'dart:io';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../data/reading/reading_source.dart';
import 'reading_rule_exception.dart';
import 'reading_site_session_service.dart';

/// 使用设备 WebView 默认 Cookie 存储；同设备账号可能共用站点登录态。
class ReadingSiteCookieBridge {
  const ReadingSiteCookieBridge();

  bool get supported =>
      Platform.isAndroid || Platform.isIOS || Platform.isMacOS;

  Future<int> capture(
    ReadingSource source,
    ReadingSiteSessionService sessions,
  ) async {
    if (!supported) throw const ReadingRuleException('当前平台暂不支持站点登录');
    sessions.check();
    final jar = CookieManager.instance();
    final collected = <String, ReadingSiteCookie>{};
    final urls = <String>{
      for (final host in source.authHosts) 'https://$host/',
      if (source.loginUrl != null) source.loginUrl!,
    };
    for (final url in urls) {
      final host = Uri.parse(url).host;
      final cookies = await jar.getCookies(url: WebUri(url));
      sessions.check();
      for (final cookie in cookies) {
        final value = cookie.value?.toString() ?? '';
        if (value.isEmpty) continue;
        final item = ReadingSiteCookie(
          name: cookie.name,
          value: value,
          domain: cookie.domain ?? host,
          path: cookie.path ?? '/',
          expiresAt: cookie.expiresDate == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(cookie.expiresDate!),
          secure: cookie.isSecure ?? true,
          httpOnly: cookie.isHttpOnly ?? false,
        );
        if (item.matchesHost(host) && !item.isExpired) {
          collected['${item.domain}\n${item.path}\n${item.name}'] = item;
        }
      }
    }
    // 设备 CookieJar 是会话真源，避免另一个 Danbo 账号退出站点后恢复旧快照。
    await sessions.clear(source);
    if (collected.isNotEmpty) await sessions.save(source, collected.values);
    return collected.length;
  }

  Future<void> logout(
    ReadingSource source,
    ReadingSiteSessionService sessions,
  ) async {
    if (!supported) throw const ReadingRuleException('当前平台暂不支持站点登录');
    sessions.check();
    final jar = CookieManager.instance();
    for (final cookie in await sessions.cookies(source)) {
      await jar.deleteCookie(
        url: WebUri(
          'https://${cookie.domain.replaceFirst(RegExp(r'^\.'), '')}${cookie.path}',
        ),
        name: cookie.name,
        domain: cookie.domain,
        path: cookie.path,
      );
      sessions.check();
    }
    for (final host in source.authHosts) {
      await jar.deleteCookies(url: WebUri('https://$host/'));
      sessions.check();
    }
    await sessions.clear(source);
  }
}
