import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'hls_ad_filter.dart';
import 'playback_timeline.dart';

/// 一个播放表面的媒体准备结果。主播放器与 PiP 分别持有使用权。
class PreparedHlsPlayback {
  PreparedHlsPlayback.original(
    this.sourceUri, {
    Map<String, String> headers = const {},
    this.preparationFailure,
  }) : playbackUri = sourceUri,
       headers = Map.unmodifiable(headers),
       timeline = const PlaybackTimeline.identity(),
       removedSegmentCount = 0;
  PreparedHlsPlayback._(
    this.sourceUri,
    this.playbackUri,
    this.headers,
    this.timeline,
    this.removedSegmentCount,
    this._server,
  ) : preparationFailure = null;

  final Uri sourceUri;
  final Uri playbackUri;
  final Map<String, String> headers;
  final PlaybackTimeline timeline;
  final int removedSegmentCount;
  final String? preparationFailure;
  HttpServer? _server;
  int _users = 1;
  bool _ownerReleased = false;
  bool get isFiltered => removedSegmentCount > 0;
  bool get isDisposed => _users == 0;

  HlsPlaybackLease retain() {
    if (isDisposed) throw StateError('媒体准备结果已释放');
    _users++;
    return HlsPlaybackLease._(this);
  }

  Future<void> release() async {
    if (_ownerReleased) return;
    _ownerReleased = true;
    await _releaseUser();
  }

  Future<void> _releaseUser() async {
    if (--_users != 0) return;
    final server = _server;
    _server = null;
    await server?.close(force: true);
  }

  static Future<PreparedHlsPlayback> filtered(
    Uri source,
    HlsAdFilterResult result, {
    Map<String, String> headers = const {},
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final random = Random.secure();
    final path =
        '/${base64Url.encode(List.generate(18, (_) => random.nextInt(256)))}/index.m3u8';
    final body = utf8.encode(result.playlist);
    server.listen((request) async {
      final response = request.response;
      try {
        if (request.uri.path != path) {
          response.statusCode = HttpStatus.notFound;
        } else if (request.method != 'GET' && request.method != 'HEAD') {
          response.statusCode = HttpStatus.methodNotAllowed;
        } else {
          response.headers.contentType = ContentType(
            'application',
            'vnd.apple.mpegurl',
            charset: 'utf-8',
          );
          response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
          response.contentLength = body.length;
          if (request.method == 'GET') response.add(body);
        }
        await response.close();
      } catch (_) {
        // 会话释放或播放器取消请求时，关闭此响应即可。
        response
            .detachSocket()
            .then((socket) => socket.destroy())
            .catchError((_) {});
      }
    }, onError: (Object _) {});
    return PreparedHlsPlayback._(
      source,
      Uri.parse('http://127.0.0.1:${server.port}$path'),
      Map.unmodifiable(headers),
      result.timeline,
      result.removedSegmentCount,
      server,
    );
  }
}

class HlsPlaybackLease {
  HlsPlaybackLease._(this.playback);
  final PreparedHlsPlayback playback;
  bool _released = false;
  Future<void> release() async {
    if (_released) return;
    _released = true;
    await playback._releaseUser();
  }
}

/// 网络与内容限制只作用于预处理；无法处理时仍由原播放器加载原片源。
class HlsPlaybackPreparer {
  HlsPlaybackPreparer({
    required this.dio,
    this.requestOptions,
    this.budget = const Duration(seconds: 3),
    this.maxBytes = 1024 * 1024,
  });
  final Dio dio;
  final Options? requestOptions;
  final Duration budget;
  final int maxBytes;

  Future<PreparedHlsPlayback> prepare(
    String url, {
    Map<String, String> headers = const {},
    CancelToken? cancelToken,
  }) async {
    final source = Uri.parse(url);
    PreparedHlsPlayback original() =>
        PreparedHlsPlayback.original(source, headers: headers);
    _checkCancelled(cancelToken);
    if ((source.scheme != 'http' && source.scheme != 'https') ||
        !source.path.toLowerCase().endsWith('.m3u8')) {
      return original();
    }
    final token = CancelToken();
    cancelToken?.whenCancel.then((error) {
      if (!token.isCancelled) token.cancel(error);
    });
    try {
      return await _prepare(source, headers, token).timeout(
        budget,
        onTimeout: () {
          token.cancel('广告列表检查超时');
          throw TimeoutException('广告列表检查超时');
        },
      );
    } catch (error) {
      _checkCancelled(cancelToken);
      // 仅保留错误分类，禁止携带 URL、请求头或响应体。
      final failure = error is DioException
          ? '${error.type.name}/${error.error.runtimeType}'
          : error.runtimeType.toString();
      return PreparedHlsPlayback.original(
        source,
        headers: headers,
        preparationFailure: failure,
      );
    } finally {
      if (!token.isCancelled) token.cancel('广告列表检查结束');
    }
  }

  Future<PreparedHlsPlayback> _prepare(
    Uri source,
    Map<String, String> headers,
    CancelToken token,
  ) async {
    var current = source;
    final visited = <Uri>{};
    for (var depth = 0; depth < 3; depth++) {
      _checkCancelled(token);
      if (!visited.add(current)) break;
      final options = (requestOptions ?? Options()).copyWith(
        responseType: ResponseType.stream,
        headers: headers,
        receiveTimeout: budget,
        sendTimeout: budget,
        followRedirects: true,
        maxRedirects: 3,
        extra: {...?requestOptions?.extra, 'sensitive': true},
      );
      final response = await dio.get<ResponseBody>(
        current.toString(),
        options: options,
        cancelToken: token,
      );
      final body = response.data;
      if (body == null || response.statusCode != 200) break;
      final text = await _read(body.stream, token);
      final actualUri = response.realUri;
      if (!text.replaceFirst('\uFEFF', '').trimLeft().startsWith('#EXTM3U')) {
        break;
      }
      if (text.contains('#EXT-X-STREAM-INF:')) {
        final variant = _singleVariant(text, actualUri);
        if (variant == null) break;
        current = variant;
        continue;
      }
      final result = HlsAdFilter().filter(text, actualUri);
      if (result == null) break;
      _checkCancelled(token);
      final playback = await PreparedHlsPlayback.filtered(
        source,
        result,
        headers: headers,
      );
      // bind 也是异步操作，超时/切集后完成只能释放自己的结果。
      if (token.isCancelled) {
        await playback.release();
        _checkCancelled(token);
      }
      return playback;
    }
    return PreparedHlsPlayback.original(source, headers: headers);
  }

  Future<String> _read(Stream<Uint8List> stream, CancelToken token) async {
    _checkCancelled(token);
    final result = Completer<String>();
    final bytes = BytesBuilder(copy: false);
    late StreamSubscription<Uint8List> subscription;
    subscription = stream.listen(
      (chunk) {
        if (result.isCompleted) return;
        if (bytes.length + chunk.length > maxBytes) {
          result.completeError(const FormatException('播放列表超过大小限制'));
          token.cancel('播放列表超过大小限制');
          return;
        }
        bytes.add(chunk);
      },
      onError: (Object error, StackTrace stack) {
        if (!result.isCompleted) result.completeError(error, stack);
      },
      onDone: () {
        if (result.isCompleted) return;
        try {
          result.complete(utf8.decode(bytes.takeBytes()));
        } catch (error, stack) {
          result.completeError(error, stack);
        }
      },
    );
    token.whenCancel.then((error) async {
      await subscription.cancel();
      if (!result.isCompleted) result.completeError(error);
    });
    try {
      return await result.future;
    } finally {
      await subscription.cancel();
    }
  }

  Uri? _singleVariant(String text, Uri baseUri) {
    String? variant;
    var expectsUri = false;
    for (final line
        in text
            .split(RegExp(r'\r?\n'))
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)) {
      if (line.startsWith('#EXT-X-STREAM-INF:')) {
        if (expectsUri ||
            variant != null ||
            RegExp(
              r'(AUDIO|VIDEO|SUBTITLES|CLOSED-CAPTIONS)=',
            ).hasMatch(line)) {
          return null;
        }
        expectsUri = true;
      } else if (line.startsWith('#EXT')) {
        final tag = line.split(':').first;
        if (!{
          '#EXTM3U',
          '#EXT-X-VERSION',
          '#EXT-X-INDEPENDENT-SEGMENTS',
        }.contains(tag)) {
          return null;
        }
      } else if (!line.startsWith('#')) {
        if (!expectsUri || variant != null) return null;
        variant = line;
        expectsUri = false;
      }
    }
    if (variant == null || expectsUri) return null;
    final uri = baseUri.resolve(variant);
    return uri.scheme == 'http' || uri.scheme == 'https' ? uri : null;
  }
}

void _checkCancelled(CancelToken? token) {
  if (token?.isCancelled == true) throw token!.cancelError!;
}
