import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../data/shortplay/shortplay_models.dart';
import '../shortplay_api.dart';
import '../js/shortplay_bundle_manager.dart';
import '../js/shortplay_js_runtime.dart';

/// 基于 `ShortplayBundleManager` + `ShortplayJsRuntime`（`third_party/jsf` QuickJS）的
/// 红果播放取流解析器。
///
/// 仅负责播放取流（匿名设备注册 + 多路由播放模型请求 + `fallback_api` + 片源解密），
/// 不涉及目录、搜索、分集列表与弹幕。
class HongguoJsPlaybackResolver {
  HongguoJsPlaybackResolver({
    required Dio dio,
    ShortplayBundleManager? bundleManager,
    Duration totalTimeout = const Duration(seconds: 15),
    Duration bundleRefreshInterval = const Duration(minutes: 30),
  }) : _dio = dio,
       _bundleManager = bundleManager ?? ShortplayBundleManager(dio: dio),
       _totalTimeout = totalTimeout,
       _bundleRefreshInterval = bundleRefreshInterval;

  static const _apiDomains = ['fqnovel.com', 'snssdk.com'];
  static const _mediaDomains = [
    'qznovelvod.com',
    'fqnovelvod.com',
    'douyinvod.com',
  ];

  final Dio _dio;
  final ShortplayBundleManager _bundleManager;
  final Duration _totalTimeout;
  final Duration _bundleRefreshInterval;

  ShortplayJsRuntime? _runtime;
  String? _loadedVersion;
  String? _loadedSha256;
  DateTime? _lastBundleCheckAt;
  BundleLoadResult? _activeBundle;
  bool _disposed = false;

  /// 解析单集片源；返回 [ShortplayMediaSource]。
  Future<ShortplayMediaSource> resolve(
    String vid, {
    String? definition,
    required CancelToken cancelToken,
  }) async {
    if (_disposed) {
      throw const ShortplayApiException('解析：播放解析器已释放');
    }
    if (!RegExp(r'^[0-9]{1,30}$').hasMatch(vid)) {
      throw const ShortplayApiException('解析：分集编号无效');
    }
    _checkCancel(cancelToken);

    final bundle = await _ensureBundle(cancelToken: cancelToken);
    _checkCancel(cancelToken);

    try {
      final result = await _resolveWithBundle(
        bundle,
        vid,
        definition: definition,
        cancelToken: cancelToken,
      );
      _bundleManager.recordRuntimeSuccess(bundle.version);
      return result;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      rethrow;
    } catch (e) {
      // 远端包运行失败时记录失败计数并在触发熔断或非内置包时降级内置包重试一次。
      if (!bundle.isBuiltin) {
        final tripped = _bundleManager.recordRuntimeFailure(bundle.version);
        if (tripped) {
          _activeBundle = null;
        }
        _checkCancel(cancelToken);
        final builtin = await _bundleManager.loadBuiltin(
          source: tripped
              ? BundleLoadSource.circuitBreakerBuiltin
              : BundleLoadSource.fallbackBuiltin,
          reason: 'runtime_error:${e.runtimeType}',
        );
        return _resolveWithBundle(
          builtin,
          vid,
          definition: definition,
          cancelToken: cancelToken,
        );
      }
      if (e is ShortplayApiException) rethrow;
      throw const ShortplayApiException('解析：JS 播放取流失败');
    }
  }

  Future<BundleLoadResult> _ensureBundle({
    required CancelToken cancelToken,
  }) async {
    final now = DateTime.now();
    final cached = _activeBundle;
    if (cached != null &&
        _lastBundleCheckAt != null &&
        now.difference(_lastBundleCheckAt!) < _bundleRefreshInterval &&
        !_bundleManager.isVersionTripped(cached.version)) {
      return cached;
    }
    final loaded = await _bundleManager.load(cancelToken: cancelToken);
    _activeBundle = loaded;
    _lastBundleCheckAt = now;
    return loaded;
  }

  ShortplayJsRuntime _acquireRuntime(BundleLoadResult bundle) {
    final sha = ShortplayBundleManager.sha256OfString(bundle.sourceCode);
    if (_runtime != null &&
        !_runtime!.isDisposed &&
        _loadedVersion == bundle.version &&
        _loadedSha256 == sha) {
      return _runtime!;
    }
    _resetRuntime();
    final next = ShortplayJsRuntime();
    try {
      next.loadBundle(
        bundle.sourceCode,
        filename: 'shortplay_${bundle.version}.bundle.js',
      );
    } catch (_) {
      next.dispose();
      rethrow;
    }
    _runtime = next;
    _loadedVersion = bundle.version;
    _loadedSha256 = sha;
    return next;
  }

  void _resetRuntime() {
    _runtime?.dispose();
    _runtime = null;
    _loadedVersion = null;
    _loadedSha256 = null;
  }

  Future<ShortplayMediaSource> _resolveWithBundle(
    BundleLoadResult bundle,
    String vid, {
    String? definition,
    required CancelToken cancelToken,
  }) async {
    final requestToken = CancelToken();
    var finished = false;
    var timedOut = false;
    cancelToken.whenCancel.then((error) {
      if (!finished) requestToken.cancel(error);
    });
    final deadline = DateTime.now().add(_totalTimeout);
    final timer = Timer(_totalTimeout, () {
      timedOut = true;
      requestToken.cancel();
    });

    try {
      final runtime = _acquireRuntime(bundle);

      // 1. 匿名设备注册
      final regReq = runtime.buildRegisterRequest();
      final regBody = await _sendHttp(
        url: regReq['url'] as String,
        method: regReq['method'] as String? ?? 'POST',
        headers: _stringHeaders(regReq['headers']),
        bodyBytes: _optionalHexToBytes(regReq['bodyHex']),
        deadline: deadline,
        cancelToken: requestToken,
      );
      if (regBody.isEmpty) {
        throw const ShortplayApiException('解析：匿名设备注册返回空响应');
      }
      final identity = runtime.parseRegisterResponse(
        regBody,
        regReq['cdid'] as String,
      );

      // 2. 构建多路由播放取流请求并依次探测
      final routes = runtime.buildPlaybackRoutes(identity, vid);
      for (final route in routes) {
        _checkCancel(requestToken);
        final bodyText = await _sendHttp(
          url: route['url'] as String,
          method: route['method'] as String? ?? 'POST',
          headers: _stringHeaders(route['headers']),
          bodyBytes: _optionalHexToBytes(route['bodyHex']),
          deadline: deadline,
          cancelToken: requestToken,
          allowEmpty: true,
        );
        if (bodyText.trim().isEmpty) continue;

        final parsed = runtime.parsePlaybackResponse(
          bodyText,
          vid,
          definition: definition,
        );
        final status = parsed['status'] as String?;
        if (status == 'ok' && parsed['result'] is Map) {
          return _toMediaSource(
            Map<String, dynamic>.from(parsed['result'] as Map),
          );
        }
        if (status == 'need_fallback') {
          final fallbackUrl = (parsed['fallbackUrl'] as String? ?? '').trim();
          if (fallbackUrl.isEmpty) continue;
          final fbBody = await _sendHttp(
            url: fallbackUrl,
            method: 'GET',
            headers: _stringHeaders(parsed['fallbackHeaders']),
            deadline: deadline,
            cancelToken: requestToken,
            allowEmpty: true,
          );
          if (fbBody.trim().isEmpty) continue;
          final fbResult = runtime.parseFallbackResponse(
            fbBody,
            definition: definition,
          );
          return _toMediaSource(fbResult);
        }
      }
      throw const ShortplayApiException('解析：播放接口未返回可用片源');
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        _checkCancel(cancelToken);
        if (timedOut) {
          throw const ShortplayApiException('解析：片源请求超时');
        }
      }
      rethrow;
    } finally {
      finished = true;
      timer.cancel();
    }
  }

  Future<String> _sendHttp({
    required String url,
    required String method,
    required Map<String, String> headers,
    Uint8List? bodyBytes,
    required DateTime deadline,
    required CancelToken cancelToken,
    bool allowEmpty = false,
  }) async {
    _checkCancel(cancelToken);
    final uri = _checkedUri(url, _apiDomains);
    if (uri == null) {
      throw const ShortplayApiException('解析：接口返回了不受支持的服务地址');
    }
    final remaining = deadline.difference(DateTime.now());
    if (remaining <= Duration.zero) {
      throw const ShortplayApiException('解析：片源请求超时');
    }
    final response = await _dio.request<String>(
      uri.toString(),
      data: bodyBytes,
      cancelToken: cancelToken,
      options: Options(
        method: method,
        headers: headers,
        sendTimeout: remaining,
        receiveTimeout: remaining,
        responseType: ResponseType.plain,
        followRedirects: false,
        validateStatus: (_) => true,
        extra: const {'sensitive': true},
      ),
    );
    final status = response.statusCode ?? 0;
    if (status != 200) {
      if (allowEmpty) return '';
      throw ShortplayApiException('解析：片源请求失败（HTTP $status）');
    }
    final text = response.data ?? '';
    if (text.length > 2 * 1024 * 1024) {
      throw const ShortplayApiException('解析：接口返回内容过大');
    }
    return text;
  }

  ShortplayMediaSource _toMediaSource(Map<String, dynamic> map) {
    final rawUrl = (map['url'] as String? ?? '').trim();
    final uri = _checkedUri(rawUrl, _mediaDomains);
    if (uri == null) {
      throw const ShortplayApiException('解析：媒体地址不在白名单域名内');
    }
    final keyHex = (map['keyHex'] as String? ?? '').trim();
    if (keyHex.isNotEmpty && !RegExp(r'^[0-9a-fA-F]{32}$').hasMatch(keyHex)) {
      throw const ShortplayApiException('解析：片源密钥格式无效');
    }
    final codec = (map['codec'] as String? ?? '').trim();
    final definition = (map['definition'] as String? ?? '').trim();
    final definitions = (map['definitions'] is List)
        ? (map['definitions'] as List)
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList(growable: false)
        : const <String>[];
    return ShortplayMediaSource(
      url: uri,
      keyHex: keyHex.toLowerCase(),
      codec: codec,
      definition: definition,
      definitions: List.unmodifiable(definitions),
    );
  }

  static Uri? _checkedUri(String value, List<String> domains) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.userInfo.isNotEmpty ||
        (uri.hasPort && uri.port != 443)) {
      return null;
    }
    final host = uri.host.toLowerCase();
    final allowed = domains.any(
      (domain) => host == domain || host.endsWith('.$domain'),
    );
    return allowed ? uri : null;
  }

  static Map<String, String> _stringHeaders(Object? raw) {
    if (raw is! Map) return const {};
    return {
      for (final entry in raw.entries)
        entry.key.toString(): entry.value?.toString() ?? '',
    };
  }

  static Uint8List? _optionalHexToBytes(Object? raw) {
    if (raw is! String || raw.trim().isEmpty) return null;
    final clean = raw.trim();
    final out = Uint8List(clean.length ~/ 2);
    for (var i = 0; i < out.length; i++) {
      out[i] = int.parse(clean.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return out;
  }

  void _checkCancel(CancelToken token) {
    if (token.isCancelled) throw token.cancelError!;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _resetRuntime();
  }
}
