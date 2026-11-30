import 'package:dio/dio.dart';

import '../../../data/shortplay/shortplay_danmaku.dart';
import '../../../data/shortplay/shortplay_models.dart';
import '../shortplay_api.dart';
import 'hongguo_js_playback_resolver.dart';
import 'hongguo_signed_media.dart';
import 'hongguo_transport.dart';
import 'hongguo_web_api.dart';

/// 红果短剧数据源。
///
/// - 目录：官网 SSR（无签名）；搜索：官网 `/api/search/result` JSON（无签名）
/// - 分集列表与播放解析：QuickJS 热更新双入口（`fetchEpisodeList` + `resolve`），共享同一个
///   `ShortplayBundleManager` 与 `ShortplayJsRuntime`
/// - 弹幕：源站评论接口与新版取流不匹配，暂时关闭
class HongguoShortplayApi
    implements
        ShortplayApi,
        ShortplayCatalogApi,
        ShortplayDirectoryApi,
        ShortplaySearchApi,
        ShortplayQualityApi,
        ShortplayDanmakuApi,
        ShortplayShareApi {
  HongguoShortplayApi({
    Dio? dio,
    HongguoTransport? transport,
    HongguoWebApi? webApi,
    HongguoSignedMedia? signedMedia,
    HongguoJsPlaybackResolver? jsResolver,
    bool fallbackToWebOnJsError = true,
  }) : assert(dio != null || transport != null, '必须提供 Dio 或传输层'),
       _dio = dio ?? transport!.dio,
       _web = webApi ?? HongguoWebApi(dio: dio ?? transport!.dio),
       _signed = signedMedia ?? HongguoSignedMedia(dio: dio ?? transport!.dio),
       _jsResolver = jsResolver,
       _fallbackToWebOnJsError = fallbackToWebOnJsError;

  static const webBase = HongguoWebApi.defaultBaseUrl;
  static final _seriesIdRegExp = RegExp(r'^[0-9]{15,20}$');

  final Dio _dio;
  final HongguoWebApi _web;
  final HongguoSignedMedia _signed;
  final HongguoJsPlaybackResolver? _jsResolver;
  final bool _fallbackToWebOnJsError;
  bool _closed = false;

  // ---- 目录与推荐 ----

  @override
  Future<ShortplayCatalogPage> fetchCatalog({
    required ShortplayCategory category,
    required ShortplayAudience audience,
    ShortplayCursor? cursor,
    required CancelToken cancelToken,
  }) async {
    final page = cursor == null || cursor.offset < 1 ? 1 : cursor.offset;
    return _web.fetchCatalogPage(
      category: category,
      page: page,
      cancelToken: cancelToken,
    );
  }

  @override
  Future<List<ShortplaySeries>> fetchSeries({
    required CancelToken cancelToken,
  }) async => (await fetchCatalog(
    category: ShortplayCategory.recommend,
    audience: ShortplayAudience.all,
    cancelToken: cancelToken,
  )).items;

  // ---- 详情（分集目录） ----

  @override
  Future<ShortplayEpisodeDirectory> fetchEpisodeDirectory(
    String seriesId, {
    required CancelToken cancelToken,
  }) async {
    final cleanId = seriesId.trim();
    if (!_seriesIdRegExp.hasMatch(cleanId)) {
      throw const ShortplayApiException('剧集：短剧标识无效');
    }
    if (cancelToken.isCancelled) throw cancelToken.cancelError!;

    final resolver = _jsResolver;
    if (resolver != null) {
      try {
        return await resolver.fetchEpisodeList(
          cleanId,
          cancelToken: cancelToken,
        );
      } on DioException catch (error) {
        if (CancelToken.isCancel(error)) rethrow;
        if (!_fallbackToWebOnJsError) rethrow;
        return _tryWebDirectoryOrRethrow(cleanId, error, cancelToken);
      } catch (error) {
        if (cancelToken.isCancelled) throw cancelToken.cancelError!;
        if (!_fallbackToWebOnJsError) rethrow;
        return _tryWebDirectoryOrRethrow(cleanId, error, cancelToken);
      }
    }

    return _web.fetchDirectory(cleanId, cancelToken: cancelToken);
  }

  Future<ShortplayEpisodeDirectory> _tryWebDirectoryOrRethrow(
    String seriesId,
    Object primaryError,
    CancelToken cancelToken,
  ) async {
    try {
      return await _web.fetchDirectory(seriesId, cancelToken: cancelToken);
    } catch (webError) {
      if (webError is DioException && CancelToken.isCancel(webError)) {
        rethrow;
      }
      if (cancelToken.isCancelled) throw cancelToken.cancelError!;
      if (primaryError is ShortplayApiException) throw primaryError;
      if (primaryError is DioException) throw primaryError;
      throw const ShortplayApiException('剧集：无法获取完整分集列表');
    }
  }

  @override
  Future<List<ShortplayEpisode>> fetchEpisodes(
    String seriesId, {
    required CancelToken cancelToken,
  }) async => (await fetchEpisodeDirectory(
    seriesId,
    cancelToken: cancelToken,
  )).episodes;

  // ---- 播放解析 ----

  @override
  Future<ShortplayMediaSource> resolve(
    ShortplayEpisode episode, {
    required CancelToken cancelToken,
  }) => _signed.fetchAppPlayUrl(episode.videoId, cancelToken: cancelToken);

  @override
  Future<ShortplayMediaSource> resolveQuality(
    ShortplayEpisode episode, {
    required String definition,
    required CancelToken cancelToken,
  }) => _signed.fetchAppPlayUrl(
    episode.videoId,
    definition: definition,
    cancelToken: cancelToken,
  );

  // ---- 搜索 ----

  @override
  Future<ShortplaySearchPage> searchSeries(
    String keyword, {
    int offset = 0,
    required CancelToken cancelToken,
  }) {
    if (offset < 0) throw const ShortplayApiException('搜索：分页无效');
    return _web.search(keyword, offset: offset, cancelToken: cancelToken);
  }

  // ---- 弹幕 ----

  @override
  Future<ShortplayDanmakuPage> fetchDanmaku({
    required String episodeId,
    String? seriesId,
    required int durationMs,
    int startOffsetMs = 0,
    String? cursor,
    required CancelToken cancelToken,
  }) async => throw const ShortplayApiException('弹幕暂不可用');

  // ---- 分享识别 ----

  @override
  Future<ShortplayShareInfo> fetchShareInfo(
    String text, {
    required CancelToken cancelToken,
  }) => _web.share(
    text,
    cancelToken: cancelToken,
    directoryLoader: fetchEpisodeDirectory,
  );

  @override
  void dispose() {
    if (_closed) return;
    _closed = true;
    _jsResolver?.dispose();
    _signed.dispose();
    _dio.close(force: true);
  }
}
