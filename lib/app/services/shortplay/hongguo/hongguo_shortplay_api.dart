import 'package:dio/dio.dart';

import '../../../data/shortplay/shortplay_danmaku.dart';
import '../../../data/shortplay/shortplay_models.dart';
import '../shortplay_api.dart';
import 'hongguo_signed_media.dart';
import 'hongguo_transport.dart';
import 'hongguo_web_api.dart';

/// 红果短剧数据源。
///
/// - 目录、分集、分享：官网 SSR（无签名）；搜索：官网 `/api/search/result` JSON（无签名）
/// - 播放解析：新版 App 签名 `multi_video_model/v1` + `fallback_api`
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
  }) : assert(dio != null || transport != null, '必须提供 Dio 或传输层'),
       _dio = dio ?? transport!.dio,
       _web = webApi ?? HongguoWebApi(dio: dio ?? transport!.dio),
       _signed = signedMedia ?? HongguoSignedMedia(dio: dio ?? transport!.dio);

  static const webBase = HongguoWebApi.defaultBaseUrl;

  final Dio _dio;
  final HongguoWebApi _web;
  final HongguoSignedMedia _signed;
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

  // ---- 详情 ----

  @override
  Future<ShortplayEpisodeDirectory> fetchEpisodeDirectory(
    String seriesId, {
    required CancelToken cancelToken,
  }) => _web.fetchDirectory(seriesId, cancelToken: cancelToken);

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
  }) => _web.share(text, cancelToken: cancelToken);

  @override
  void dispose() {
    if (_closed) return;
    _closed = true;
    _signed.dispose();
    _dio.close(force: true);
  }
}
