import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'cast_models.dart';

class CastMediaRelay {
  HttpServer? _server;
  HttpClient? _client;
  late String _token;
  late CastMediaRequest _media;
  String? _receiverHost;
  InternetAddress? _advertisedAddress;

  bool get isRunning => _server != null;

  Future<String> start({
    required CastMediaRequest media,
    required String receiverEndpoint,
  }) async {
    await stop();
    _media = media;
    _receiverHost = _hostFromEndpoint(receiverEndpoint);
    _token = base64Url
        .encode(List<int>.generate(24, (_) => Random.secure().nextInt(256)))
        .replaceAll('=', '');
    _advertisedAddress = await _findLanAddress();
    if (_advertisedAddress == null) {
      throw const CastException(CastFailureStage.relay, '未找到可供电视访问的局域网地址');
    }
    _client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    _server = await HttpServer.bind(InternetAddress.anyIPv4, 0, shared: false);
    _server!.listen(_handleRequest, onError: (_) {});
    return _proxyUrl(Uri.parse(media.url));
  }

  Future<void> stop() async {
    final server = _server;
    _server = null;
    await server?.close(force: true);
    _client?.close(force: true);
    _client = null;
    _receiverHost = null;
    _advertisedAddress = null;
  }

  Future<void> _handleRequest(HttpRequest request) async {
    final response = request.response;
    try {
      if (!_isAllowed(request)) {
        response.statusCode = HttpStatus.forbidden;
        await response.close();
        return;
      }
      if (request.method != 'GET' && request.method != 'HEAD') {
        response.statusCode = HttpStatus.methodNotAllowed;
        await response.close();
        return;
      }
      final encoded = request.uri.queryParameters['url'];
      final target = encoded == null ? null : _decodeUrl(encoded);
      if (target == null ||
          (target.scheme != 'http' && target.scheme != 'https')) {
        response.statusCode = HttpStatus.badRequest;
        await response.close();
        return;
      }
      await _forward(request, target);
    } catch (_) {
      try {
        response.statusCode = HttpStatus.badGateway;
      } catch (_) {
        // 响应头已发送时只能关闭连接。
      }
      await response.close();
    }
  }

  bool _isAllowed(HttpRequest request) {
    if (request.uri.pathSegments.length != 2 ||
        request.uri.pathSegments.first != 'cast' ||
        request.uri.pathSegments.last != _token) {
      return false;
    }
    final expected = _receiverHost;
    if (expected == null || expected.isEmpty) return true;
    return request.connectionInfo?.remoteAddress.address == expected;
  }

  Future<void> _forward(HttpRequest incoming, Uri target) async {
    final client = _client;
    if (client == null) throw StateError('relay stopped');
    final upstream = await client.openUrl(incoming.method, target);
    upstream.followRedirects = true;
    _media.headers.forEach(upstream.headers.set);
    final range = incoming.headers.value(HttpHeaders.rangeHeader);
    if (range != null) upstream.headers.set(HttpHeaders.rangeHeader, range);
    final upstreamResponse = await upstream.close();
    final outgoing = incoming.response;
    outgoing.statusCode = upstreamResponse.statusCode;
    _copyHeader(upstreamResponse, outgoing, HttpHeaders.acceptRangesHeader);
    _copyHeader(upstreamResponse, outgoing, HttpHeaders.contentRangeHeader);
    _copyHeader(upstreamResponse, outgoing, HttpHeaders.etagHeader);
    _copyHeader(upstreamResponse, outgoing, HttpHeaders.lastModifiedHeader);

    final contentType = upstreamResponse.headers.contentType;
    final isHls = _isHls(target, contentType?.mimeType);
    if (isHls && incoming.method != 'HEAD') {
      final body = await utf8.decoder.bind(upstreamResponse).join();
      outgoing.headers.contentType = ContentType(
        'application',
        'vnd.apple.mpegurl',
        charset: 'utf-8',
      );
      outgoing.write(_rewritePlaylist(body, target));
    } else {
      if (contentType != null) outgoing.headers.contentType = contentType;
      final length = upstreamResponse.contentLength;
      if (length >= 0) outgoing.contentLength = length;
      if (incoming.method != 'HEAD') await upstreamResponse.pipe(outgoing);
    }
    await outgoing.close();
  }

  void _copyHeader(
    HttpClientResponse source,
    HttpResponse target,
    String name,
  ) {
    final value = source.headers.value(name);
    if (value != null) target.headers.set(name, value);
  }

  String _rewritePlaylist(String content, Uri playlistUri) {
    return content
        .split('\n')
        .map((rawLine) {
          final line = rawLine.trim();
          if (line.isEmpty) return rawLine;
          if (!line.startsWith('#')) {
            return _proxyUrl(playlistUri.resolve(line));
          }
          return rawLine.replaceAllMapped(
            RegExp(r'URI="([^"]+)"'),
            (match) =>
                'URI="${_proxyUrl(playlistUri.resolve(match.group(1)!))}"',
          );
        })
        .join('\n');
  }

  bool _isHls(Uri uri, String? mimeType) {
    final normalizedMime = mimeType?.toLowerCase() ?? '';
    return uri.path.toLowerCase().endsWith('.m3u8') ||
        normalizedMime.contains('mpegurl');
  }

  String _proxyUrl(Uri target) {
    final address = _advertisedAddress;
    final server = _server;
    if (address == null || server == null) throw StateError('relay stopped');
    final encoded = base64Url.encode(utf8.encode(target.toString()));
    return Uri(
      scheme: 'http',
      host: address.address,
      port: server.port,
      pathSegments: <String>['cast', _token],
      queryParameters: <String, String>{'url': encoded},
    ).toString();
  }

  Uri? _decodeUrl(String encoded) {
    try {
      return Uri.tryParse(
        utf8.decode(base64Url.decode(base64Url.normalize(encoded))),
      );
    } catch (_) {
      return null;
    }
  }

  String? _hostFromEndpoint(String endpoint) {
    final uri = Uri.tryParse(
      endpoint.contains('://') ? endpoint : 'http://$endpoint',
    );
    return uri?.host.isNotEmpty == true ? uri!.host : null;
  }

  Future<InternetAddress?> _findLanAddress() async {
    final interfaces = await NetworkInterface.list(
      includeLoopback: false,
      includeLinkLocal: false,
      type: InternetAddressType.IPv4,
    );
    for (final interface in interfaces) {
      for (final address in interface.addresses) {
        if (!address.isLoopback && !address.isLinkLocal) return address;
      }
    }
    return null;
  }
}
