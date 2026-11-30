import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../data/shortplay/shortplay_models.dart';
import '../js/shortplay_bundle_manager.dart';
import '../js/shortplay_js_runtime.dart';
import '../shortplay_api.dart';

/// 语义化双入口解析器别名，方便跨项目（如 `danbo` B 轨）按统一名称复用。
typedef HongguoJsResolver = HongguoJsPlaybackResolver;

class _RuntimeHolder {
  _RuntimeHolder({
    required this.runtime,
    required this.version,
    required this.sha256,
  });

  final ShortplayJsRuntime runtime;
  final String version;
  final String sha256;
  int _activeLeases = 0;
  bool _retiring = false;

  bool get canReuse => !_retiring && !runtime.isDisposed;
  int get activeLeases => _activeLeases;

  ShortplayJsRuntime acquire() {
    if (_retiring || runtime.isDisposed) {
      throw const ShortplayJsException('runtime_disposed', 'JS 运行时已释放');
    }
    _activeLeases++;
    return runtime;
  }

  void release() {
    if (_activeLeases > 0) {
      _activeLeases--;
    }
    if (_retiring && _activeLeases == 0 && !runtime.isDisposed) {
      runtime.dispose();
    }
  }

  void retire() {
    _retiring = true;
    if (_activeLeases == 0 && !runtime.isDisposed) {
      runtime.dispose();
    }
  }
}

/// 基于 `ShortplayBundleManager` + `ShortplayJsRuntime`（`third_party/jsf` QuickJS）的
/// 红果短剧双入口热更新解析器：
/// - 入口 1 [fetchEpisodeList]：走红果 App 签名分集接口拉取完整真实数字分集目录与剧集元数据；
/// - 入口 2 [resolve]：走红果 App 签名播放接口拉取加密/直链片源与 32 位 CENC 密钥；
/// - 分集与播放共享同一套 Bundle 管理器、缓存、熔断计数与带租约保护的 QuickJS 运行时。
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
  static final _seriesIdRegExp = RegExp(r'^[0-9]{15,20}$');
  static final _episodeIdRegExp = RegExp(r'^[0-9]{15,20}$');
  static final _playbackVidRegExp = RegExp(r'^[0-9]{1,30}$');

  final Dio _dio;
  final ShortplayBundleManager _bundleManager;
  final Duration _totalTimeout;
  final Duration _bundleRefreshInterval;

  _RuntimeHolder? _activeHolder;
  _RuntimeHolder? _builtinHolder;
  DateTime? _lastBundleCheckAt;
  BundleLoadResult? _activeBundle;
  Future<BundleLoadResult>? _inFlightBundleLoad;
  bool _disposed = false;

  ShortplayBundleManager get bundleManager => _bundleManager;

  /// 双入口之入口 1：拉取整部短剧的全部真实数字分集目录与剧集元数据。
  Future<ShortplayEpisodeDirectory> fetchEpisodeList(
    String seriesId, {
    required CancelToken cancelToken,
  }) async {
    if (_disposed) {
      throw const ShortplayApiException('剧集：解析器已释放');
    }
    final cleanSeriesId = seriesId.trim();
    if (!_seriesIdRegExp.hasMatch(cleanSeriesId)) {
      throw const ShortplayApiException('剧集：短剧标识无效');
    }
    _checkCancel(cancelToken);

    final bundle = await _ensureBundle(cancelToken: cancelToken);
    _checkCancel(cancelToken);

    // 若线上仍托管存量 1.x 单入口包（未导出 fetchEpisodeList），平滑切入内置双入口保底包，
    // 不把合法的旧版单入口包误记为运行时损坏。
    if (!bundle.isBuiltin && !_bundleSupportsEpisodeList(bundle)) {
      final builtin = await _bundleManager.loadBuiltin(
        source: BundleLoadSource.fallbackBuiltin,
        reason: 'remote_bundle_v1_single_entry:${bundle.version}',
      );
      _checkCancel(cancelToken);
      return _fetchEpisodeListWithBundle(
        builtin,
        cleanSeriesId,
        cancelToken: cancelToken,
      );
    }

    try {
      final result = await _fetchEpisodeListWithBundle(
        bundle,
        cleanSeriesId,
        cancelToken: cancelToken,
      );
      _bundleManager.recordRuntimeSuccess(bundle.version);
      return result;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      rethrow;
    } catch (e) {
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
          reason: 'episode_list_runtime_error:${e.runtimeType}',
        );
        return _fetchEpisodeListWithBundle(
          builtin,
          cleanSeriesId,
          cancelToken: cancelToken,
        );
      }
      if (e is ShortplayApiException) rethrow;
      throw const ShortplayApiException('剧集：JS 分集解析失败');
    }
  }

  /// 双入口之入口 2：解析单集片源；返回 [ShortplayMediaSource]。
  Future<ShortplayMediaSource> resolve(
    String vid, {
    String? definition,
    required CancelToken cancelToken,
  }) async {
    if (_disposed) {
      throw const ShortplayApiException('解析：播放解析器已释放');
    }
    if (!_playbackVidRegExp.hasMatch(vid)) {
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

    final pending = _inFlightBundleLoad;
    if (pending != null) {
      return _awaitWithCancel(pending, cancelToken);
    }

    final loadFuture = _bundleManager.load();
    _inFlightBundleLoad = loadFuture;
    try {
      final loaded = await _awaitWithCancel(loadFuture, cancelToken);
      if (!_disposed) {
        _activeBundle = loaded;
        _lastBundleCheckAt = DateTime.now();
      }
      return loaded;
    } finally {
      if (identical(_inFlightBundleLoad, loadFuture)) {
        _inFlightBundleLoad = null;
      }
    }
  }

  Future<T> _awaitWithCancel<T>(
    Future<T> future,
    CancelToken cancelToken,
  ) async {
    _checkCancel(cancelToken);
    return Future.any<T>([
      future,
      cancelToken.whenCancel.then<T>((err) => throw err),
    ]);
  }

  bool _bundleSupportsEpisodeList(BundleLoadResult bundle) {
    try {
      final holder = _obtainHolder(bundle);
      final runtime = holder.acquire();
      try {
        return runtime.supportsEpisodeList;
      } finally {
        holder.release();
      }
    } catch (_) {
      // bundle 自身语法或初始化损坏时返回 true，交给正式执行路径触发熔断并回退内置包。
      return true;
    }
  }

  _RuntimeHolder _obtainHolder(BundleLoadResult bundle) {
    if (_disposed) {
      throw const ShortplayJsException('runtime_disposed', 'JS 运行时已释放');
    }
    final sha = ShortplayBundleManager.sha256OfString(bundle.sourceCode);
    final current = bundle.isBuiltin ? _builtinHolder : _activeHolder;
    if (current != null &&
        current.canReuse &&
        current.version == bundle.version &&
        current.sha256 == sha) {
      return current;
    }

    final nextRuntime = ShortplayJsRuntime();
    try {
      nextRuntime.loadBundle(
        bundle.sourceCode,
        filename: 'shortplay_${bundle.version}.bundle.js',
      );
    } catch (_) {
      nextRuntime.dispose();
      rethrow;
    }

    final nextHolder = _RuntimeHolder(
      runtime: nextRuntime,
      version: bundle.version,
      sha256: sha,
    );
    if (bundle.isBuiltin) {
      _builtinHolder?.retire();
      _builtinHolder = nextHolder;
    } else {
      _activeHolder?.retire();
      _activeHolder = nextHolder;
    }
    return nextHolder;
  }

  Future<ShortplayEpisodeDirectory> _fetchEpisodeListWithBundle(
    BundleLoadResult bundle,
    String seriesId, {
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

    _RuntimeHolder? holder;
    ShortplayJsRuntime? runtime;
    try {
      holder = _obtainHolder(bundle);
      runtime = holder.acquire();

      var lastErrorCode = '';
      // 最多允许在首轮全部返回空响应且时间宽裕时换一次匿名设备号重试首路由
      for (var identityAttempt = 0; identityAttempt < 2; identityAttempt++) {
        _checkCancel(requestToken);
        final identity = await _registerAnonymousDevice(
          runtime: runtime,
          deadline: deadline,
          cancelToken: requestToken,
          stageLabel: '剧集',
        );

        final routes = runtime.buildEpisodeListRoutes(identity, seriesId);
        var sawNonEmpty = false;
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
            maxBytes: 8 * 1024 * 1024,
            stageLabel: '剧集',
          );
          if (bodyText.trim().isEmpty) continue;
          sawNonEmpty = true;

          final parsed = runtime.parseEpisodeListResponse(bodyText, seriesId);
          final status = parsed['status'] as String?;
          if (status == 'ok' && parsed['result'] is Map) {
            return _toEpisodeDirectory(
              seriesId,
              Map<String, dynamic>.from(parsed['result'] as Map),
            );
          }
          lastErrorCode = (parsed['code'] as String? ?? '').trim();
        }

        if (sawNonEmpty ||
            deadline.difference(DateTime.now()) < const Duration(seconds: 4)) {
          break;
        }
      }

      throw ShortplayApiException(_episodeErrorMessage(lastErrorCode));
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        _checkCancel(cancelToken);
        if (timedOut) {
          throw const ShortplayApiException('剧集：分集请求超时');
        }
      }
      rethrow;
    } finally {
      finished = true;
      timer.cancel();
      if (runtime != null) {
        holder?.release();
      }
    }
  }

  static String _episodeErrorMessage(String code) => switch (code) {
    'OBFUSCATED_OR_INVALID_VID' => '剧集：分集标识异常或已被混淆',
    'INCOMPLETE_EPISODE_LIST' => '剧集：返回的分集列表不完整',
    'SERIES_MISMATCH' => '剧集：返回的剧集身份不匹配',
    'DUPLICATE_EPISODE_ID' => '剧集：返回了重复的分集编号',
    'EMPTY_EPISODE_LIST' => '剧集：暂无可播放分集',
    'BUSINESS_REJECTED' => '剧集：详情接口暂不可用',
    _ => '剧集：未获取到完整分集列表',
  };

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

    _RuntimeHolder? holder;
    ShortplayJsRuntime? runtime;
    try {
      holder = _obtainHolder(bundle);
      runtime = holder.acquire();

      // 1. 匿名设备注册
      final identity = await _registerAnonymousDevice(
        runtime: runtime,
        deadline: deadline,
        cancelToken: requestToken,
        stageLabel: '解析',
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
          stageLabel: '解析',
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
            stageLabel: '解析',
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
      if (runtime != null) {
        holder?.release();
      }
    }
  }

  Future<Map<String, dynamic>> _registerAnonymousDevice({
    required ShortplayJsRuntime runtime,
    required DateTime deadline,
    required CancelToken cancelToken,
    required String stageLabel,
  }) async {
    final regReq = runtime.buildRegisterRequest();
    final regBody = await _sendHttp(
      url: regReq['url'] as String,
      method: regReq['method'] as String? ?? 'POST',
      headers: _stringHeaders(regReq['headers']),
      bodyBytes: _optionalHexToBytes(regReq['bodyHex']),
      deadline: deadline,
      cancelToken: cancelToken,
      stageLabel: stageLabel,
    );
    if (regBody.isEmpty) {
      throw ShortplayApiException('$stageLabel：匿名设备注册返回空响应');
    }
    return runtime.parseRegisterResponse(regBody, regReq['cdid'] as String);
  }

  Future<String> _sendHttp({
    required String url,
    required String method,
    required Map<String, String> headers,
    Uint8List? bodyBytes,
    required DateTime deadline,
    required CancelToken cancelToken,
    bool allowEmpty = false,
    int maxBytes = 2 * 1024 * 1024,
    String stageLabel = '解析',
  }) async {
    _checkCancel(cancelToken);
    final uri = _checkedUri(url, _apiDomains);
    if (uri == null) {
      throw ShortplayApiException('$stageLabel：接口返回了不受支持的服务地址');
    }
    final remaining = deadline.difference(DateTime.now());
    if (remaining <= Duration.zero) {
      throw ShortplayApiException('$stageLabel：请求超时');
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
      throw ShortplayApiException('$stageLabel：请求失败（HTTP $status）');
    }
    final text = response.data ?? '';
    if (text.length > maxBytes) {
      throw ShortplayApiException('$stageLabel：接口返回内容过大');
    }
    return text;
  }

  ShortplayEpisodeDirectory _toEpisodeDirectory(
    String expectedSeriesId,
    Map<String, dynamic> map,
  ) {
    final returnedSeriesId = (map['seriesId'] as String? ?? '').trim();
    if (returnedSeriesId.isNotEmpty && returnedSeriesId != expectedSeriesId) {
      throw const ShortplayApiException('剧集：返回的剧集身份不匹配');
    }

    final rawList = map['episodes'];
    if (rawList is! List || rawList.isEmpty) {
      throw const ShortplayApiException('剧集：暂无可播放分集');
    }

    final episodes = <ShortplayEpisode>[];
    final seenVideoIds = <String>{};
    for (var i = 0; i < rawList.length; i++) {
      final item = rawList[i];
      if (item is! Map) {
        throw const ShortplayApiException('剧集：分集结构异常');
      }
      final videoId = (item['videoId'] ?? item['itemId'] ?? item['vid'] ?? '')
          .toString()
          .trim();
      // 宿主侧二次硬门禁：每一集必须是 15~20 位纯数字 ID，零容忍 v1_ 混淆或截断
      if (!_episodeIdRegExp.hasMatch(videoId)) {
        throw const ShortplayApiException('剧集：分集标识无效或已混淆');
      }
      if (!seenVideoIds.add(videoId)) {
        throw const ShortplayApiException('剧集：分集标识存在重复');
      }
      final rawTitle = (item['title'] ?? '').toString().trim();
      episodes.add(
        ShortplayEpisode(
          seriesId: expectedSeriesId,
          videoId: videoId,
          index: i,
          title: rawTitle.isEmpty ? '第${i + 1}集' : rawTitle,
        ),
      );
    }

    final declaredTotal =
        int.tryParse('${map['episodeCount'] ?? map['total'] ?? ''}') ?? 0;
    if (declaredTotal > episodes.length) {
      throw const ShortplayApiException('剧集：返回的分集列表不完整');
    }

    final title = (map['title'] as String? ?? '').trim();
    final coverRaw = (map['cover'] as String? ?? '').trim();
    final coverUri = _httpCoverUri(coverRaw);
    final intro = (map['intro'] as String? ?? '').trim();
    final heat = (map['heat'] as String? ?? '').trim();
    final status = (map['status'] as String? ?? '').trim();
    final tags = (map['tags'] is List)
        ? (map['tags'] as List)
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList(growable: false)
        : const <String>[];

    final series = ShortplaySeries(
      id: expectedSeriesId,
      title: title.isEmpty ? '未命名短剧' : title,
      cover: coverUri,
      intro: intro,
      episodeCount: episodes.length,
      tags: List.unmodifiable(tags),
      heat: heat,
      status: status,
    );

    return ShortplayEpisodeDirectory(
      episodes: List.unmodifiable(episodes),
      series: series,
    );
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

  static Uri? _httpCoverUri(String value) {
    if (value.isEmpty) return null;
    final uri = Uri.tryParse(value);
    if (uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      return null;
    }
    return uri;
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
    _activeHolder?.retire();
    _activeHolder = null;
    _builtinHolder?.retire();
    _builtinHolder = null;
  }
}
