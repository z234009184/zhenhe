import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../data/shortplay/shortplay_danmaku.dart';
import '../../../data/shortplay/shortplay_models.dart';
import '../shortplay_api.dart';
import 'shortplay_resolver_client.dart';
import 'shortplay_resolver_config.dart';

typedef ShortplayResolverLogger =
    void Function(ShortplayResolverFailureLevel level, String message);

/// 裁剪版「服务优先」短剧数据源装饰器（一期仅接入取流 resolve 与分集 episodes）。
///
/// - **取流（resolve / resolveQuality）**：resolver 优先；任意失败（400/401/404/
///   502/503/超时/网络/空流/解析失败）或冷却中均自动回落 [inner]；
/// - **非数字 ID 守卫**：`series_id` / `episode_id` 不满足纯数字 4–25 位时直接跳过
///   resolver（零请求、不计熔断）走 [inner]；
/// - **熔断冷却**：400/401 连续 2 次、其余失败连续 3 次进入 5 分钟冷却（两类独立计数）；
///   冷却到期自动清零半开重试；
/// - **busy 重试**：仅 `503 busy` 在剩余预算足够时退避 200ms 重试一次，每次尝试超时取
///   `min(config.timeoutMs, 剩余预算)`，两次失败只计一次；
/// - **分集（fetchEpisodes / fetchEpisodeDirectory）**：独立开关
///   `shortplay_resolver_episodes_enabled` 默认关；开启时 200 空列表（total==0）
///   返回空结果且**不回落**，404/400/401/502/503/超时/网络/解析失败回落 [inner]；
/// - **其余能力**：目录、搜索、分享及弹幕（保持 zhenhe 现有「暂不可用」桩）全部直通 [inner]。
class ResolverShortplayApi implements ShortplaySource {
  ResolverShortplayApi({
    required ShortplaySource inner,
    required ShortplayResolverClient client,
    required ShortplayResolverConfig config,
    int severeFailureThreshold = 2,
    int failureThreshold = 3,
    Duration cooldown = const Duration(minutes: 5),
    DateTime Function()? now,
    ShortplayResolverLogger? log,
  }) : _inner = inner,
       _client = client,
       _config = config,
       _severeFailureThreshold = severeFailureThreshold,
       _failureThreshold = failureThreshold,
       _cooldown = cooldown,
       _now = now ?? DateTime.now,
       _log =
           log ??
           ((level, message) => debugPrint('[短剧取址/${level.name}] $message'));

  /// 服务端对 `series_id` / `episode_id` 的硬约束：纯数字 4–25 位。
  static final RegExp numericIdPattern = RegExp(r'^[0-9]{4,25}$');

  /// 服务端 `503 busy` 退避重试等待间隔；其它失败不重试。
  static const Duration busyRetryBackoff = Duration(milliseconds: 200);

  final ShortplaySource _inner;
  final ShortplayResolverClient _client;
  final ShortplayResolverConfig _config;
  final int _severeFailureThreshold;
  final int _failureThreshold;
  final Duration _cooldown;
  final DateTime Function() _now;
  final ShortplayResolverLogger _log;

  /// 400/401 连续失败计数。
  int _severeFailures = 0;

  /// 404/502/503/超时/网络/解析/空流 连续失败计数。
  int _transientFailures = 0;

  DateTime? _cooldownUntil;
  bool _closed = false;

  bool get _configured => _config.enabled && _config.baseUrl != null;

  void _check(CancelToken token) {
    if (token.isCancelled) throw token.cancelError!;
    if (_closed) throw const ShortplayApiException('短剧来源已关闭');
  }

  Future<ShortplayMediaSource> _resolve(
    ShortplayEpisode episode,
    String? definition,
    CancelToken token,
    Future<ShortplayMediaSource> Function() fallback,
  ) async {
    _check(token);
    if (!_configured) {
      _config.warnIfMisconfigured();
      return fallback();
    }

    final seriesId = episode.seriesId.trim();
    final episodeId = episode.videoId.trim();
    if (!numericIdPattern.hasMatch(seriesId) ||
        !numericIdPattern.hasMatch(episodeId)) {
      // 日志不打印具体 id，且客户端输入守卫不计入服务端熔断计数。
      _log(ShortplayResolverFailureLevel.warn, '取址 id 格式不符，回落本地链路');
      return fallback();
    }

    final until = _cooldownUntil;
    if (until != null) {
      if (_now().isBefore(until)) {
        _log(ShortplayResolverFailureLevel.debug, '取址服务冷却中，直接使用本地链路');
        return fallback();
      }
      _resetFailures();
      _log(ShortplayResolverFailureLevel.debug, '取址服务冷却到期，重新尝试');
    }

    final watch = Stopwatch()..start();
    try {
      final source = await _serviceResolve(episode, definition, token, watch);
      _check(token);
      _resetFailures();
      _log(
        ShortplayResolverFailureLevel.debug,
        '取址成功 ${source.definition} ${watch.elapsedMilliseconds}ms',
      );
      return source;
    } on DioException catch (error) {
      if (CancelToken.isCancel(error) || token.isCancelled) {
        throw token.isCancelled ? token.cancelError! : error;
      }
      _record(ShortplayResolverFailureLevel.warn, '网络', error.type.name, watch);
    } on ShortplayResolverException catch (error) {
      final status =
          error.statusCode?.toString() ??
          (error.code.isEmpty ? '无状态码' : error.code);
      _record(error.level, status, error.message, watch);
    } catch (error) {
      _record(
        ShortplayResolverFailureLevel.warn,
        '未知',
        error.runtimeType.toString(),
        watch,
      );
    }

    _check(token);
    final source = await fallback();
    _log(ShortplayResolverFailureLevel.debug, '取址回落本地链路 ${source.definition}');
    return source;
  }

  /// 单次取址；仅 `503 busy` 在剩余预算足够时退避 200ms 重试一次。
  Future<ShortplayMediaSource> _serviceResolve(
    ShortplayEpisode episode,
    String? definition,
    CancelToken token,
    Stopwatch watch,
  ) async {
    Duration attemptBudget() {
      final remaining = _client.budget - watch.elapsed;
      final cap = Duration(milliseconds: _config.timeoutMs);
      return remaining < cap ? remaining : cap;
    }

    try {
      return await _client.resolve(
        episode,
        definition: definition,
        cancelToken: token,
        budget: attemptBudget(),
      );
    } on ShortplayResolverException catch (error) {
      if (!_isBusy(error)) rethrow;
      final remaining = _client.budget - watch.elapsed;
      if (remaining <= busyRetryBackoff) {
        _log(
          ShortplayResolverFailureLevel.debug,
          '取址服务忙，剩余预算 ${remaining.inMilliseconds}ms 不足，不重试',
        );
        rethrow;
      }
      _log(
        ShortplayResolverFailureLevel.debug,
        '取址服务忙，${busyRetryBackoff.inMilliseconds}ms 后重试一次',
      );
      await Future<void>.delayed(busyRetryBackoff);
      _check(token);
      final retryBudget = attemptBudget();
      if (retryBudget <= Duration.zero) rethrow;
      return _client.resolve(
        episode,
        definition: definition,
        cancelToken: token,
        budget: retryBudget,
      );
    }
  }

  static bool _isBusy(ShortplayResolverException error) =>
      error.statusCode == 503 && error.code.trim().toLowerCase() == 'busy';

  void _resetFailures() {
    _severeFailures = 0;
    _transientFailures = 0;
    _cooldownUntil = null;
  }

  void _record(
    ShortplayResolverFailureLevel level,
    String status,
    String detail,
    Stopwatch watch,
  ) {
    if (level == ShortplayResolverFailureLevel.error) {
      _severeFailures++;
    } else {
      _transientFailures++;
    }
    final reachedCooldown =
        _severeFailures >= _severeFailureThreshold ||
        _transientFailures >= _failureThreshold;
    if (reachedCooldown) {
      _cooldownUntil = _now().add(_cooldown);
      _log(
        ShortplayResolverFailureLevel.debug,
        '取址服务连续失败，冷却 ${_cooldown.inMinutes} 分钟',
      );
    }
    _log(level, '取址失败 status=$status $detail ${watch.elapsedMilliseconds}ms');
  }

  Future<ShortplayEpisodeDirectory?> _tryServiceEpisodes(
    String seriesId,
    CancelToken cancelToken,
  ) async {
    if (!_config.enabled || !_config.episodesEnabled) {
      return null;
    }
    _check(cancelToken);

    if (_config.baseUrl == null) {
      _log(ShortplayResolverFailureLevel.warn, '分集服务已开启但 base_url 未配置，回落本地链路');
      return null;
    }

    final id = seriesId.trim();
    if (!numericIdPattern.hasMatch(id)) {
      // 日志不打印具体 id。
      _log(ShortplayResolverFailureLevel.warn, '分集 id 格式不符，回落本地链路');
      return null;
    }

    final watch = Stopwatch()..start();
    try {
      final directory = await _client.fetchEpisodeDirectory(
        id,
        cancelToken: cancelToken,
      );
      _check(cancelToken);
      _log(
        ShortplayResolverFailureLevel.debug,
        '分集服务端取到 ${directory.episodes.length} 集 ${watch.elapsedMilliseconds}ms',
      );
      return directory;
    } on DioException catch (error) {
      if (CancelToken.isCancel(error) || cancelToken.isCancelled) {
        throw cancelToken.isCancelled ? cancelToken.cancelError! : error;
      }
      _log(
        ShortplayResolverFailureLevel.warn,
        '分集网络失败 ${error.type.name} ${watch.elapsedMilliseconds}ms',
      );
    } on ShortplayResolverException catch (error) {
      _log(
        error.level,
        '分集失败 series=$id status=${error.statusCode ?? '无状态码'} '
        '${error.message} ${watch.elapsedMilliseconds}ms',
      );
    } catch (error) {
      _log(
        ShortplayResolverFailureLevel.warn,
        '分集解析失败 ${error.runtimeType} ${watch.elapsedMilliseconds}ms',
      );
    }

    _check(cancelToken);
    return null;
  }

  @override
  Future<ShortplayMediaSource> resolve(
    ShortplayEpisode episode, {
    required CancelToken cancelToken,
  }) => _resolve(
    episode,
    null,
    cancelToken,
    () => _inner.resolve(episode, cancelToken: cancelToken),
  );

  @override
  Future<ShortplayMediaSource> resolveQuality(
    ShortplayEpisode episode, {
    required String definition,
    required CancelToken cancelToken,
  }) => _resolve(
    episode,
    definition,
    cancelToken,
    () => _inner.resolveQuality(
      episode,
      definition: definition,
      cancelToken: cancelToken,
    ),
  );

  @override
  Future<List<ShortplayEpisode>> fetchEpisodes(
    String seriesId, {
    required CancelToken cancelToken,
  }) async {
    final directory = await _tryServiceEpisodes(seriesId, cancelToken);
    if (directory != null) return directory.episodes;
    return _inner.fetchEpisodes(seriesId, cancelToken: cancelToken);
  }

  @override
  Future<ShortplayEpisodeDirectory> fetchEpisodeDirectory(
    String seriesId, {
    required CancelToken cancelToken,
  }) async {
    final directory = await _tryServiceEpisodes(seriesId, cancelToken);
    if (directory != null) return directory;
    return _inner.fetchEpisodeDirectory(seriesId, cancelToken: cancelToken);
  }

  @override
  Future<List<ShortplaySeries>> fetchSeries({
    required CancelToken cancelToken,
  }) => _inner.fetchSeries(cancelToken: cancelToken);

  @override
  Future<ShortplayCatalogPage> fetchCatalog({
    required ShortplayCategory category,
    required ShortplayAudience audience,
    ShortplayCursor? cursor,
    required CancelToken cancelToken,
  }) => _inner.fetchCatalog(
    category: category,
    audience: audience,
    cursor: cursor,
    cancelToken: cancelToken,
  );

  @override
  Future<ShortplaySearchPage> searchSeries(
    String keyword, {
    int offset = 0,
    required CancelToken cancelToken,
  }) => _inner.searchSeries(keyword, offset: offset, cancelToken: cancelToken);

  @override
  Future<ShortplayShareInfo> fetchShareInfo(
    String text, {
    required CancelToken cancelToken,
  }) => _inner.fetchShareInfo(text, cancelToken: cancelToken);

  /// 弹幕一期不接入 resolver，保持 zhenhe 现有「暂不可用」桩原样透传。
  @override
  Future<ShortplayDanmakuPage> fetchDanmaku({
    required String episodeId,
    String? seriesId,
    required int durationMs,
    int startOffsetMs = 0,
    String? cursor,
    required CancelToken cancelToken,
  }) => _inner.fetchDanmaku(
    episodeId: episodeId,
    seriesId: seriesId,
    durationMs: durationMs,
    startOffsetMs: startOffsetMs,
    cursor: cursor,
    cancelToken: cancelToken,
  );

  @override
  void dispose() {
    if (_closed) return;
    _closed = true;
    try {
      _client.close();
    } finally {
      _inner.dispose();
    }
  }
}
