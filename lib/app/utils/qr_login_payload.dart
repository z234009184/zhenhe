import 'dart:convert';

class QrLoginPayload {
  static const typeName = 'zhenhe_qr_login';
  static const currentVersion = 1;

  QrLoginPayload({
    required this.url,
    required this.token,
    required this.expiresAt,
    this.version = currentVersion,
  });

  final int version;
  final String url;
  final String token;
  final DateTime expiresAt;

  bool get isExpired => DateTime.now().toUtc().isAfter(expiresAt.toUtc());

  String encode() {
    return jsonEncode({
      'type': typeName,
      'version': version,
      'url': url,
      'token': token,
      'expiresAt': expiresAt.toUtc().millisecondsSinceEpoch,
    });
  }

  static QrLoginPayload? tryParse(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      if (decoded['type'] != typeName) return null;

      final version = decoded['version'];
      final url = decoded['url'];
      final token = decoded['token'];
      final expiresAt = decoded['expiresAt'];

      if (version is! int ||
          url is! String ||
          url.isEmpty ||
          token is! String ||
          token.isEmpty ||
          expiresAt is! int) {
        return null;
      }

      return QrLoginPayload(
        version: version,
        url: url,
        token: token,
        expiresAt: DateTime.fromMillisecondsSinceEpoch(expiresAt, isUtc: true),
      );
    } catch (_) {
      return null;
    }
  }
}
