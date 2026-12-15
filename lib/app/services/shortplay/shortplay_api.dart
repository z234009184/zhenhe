import 'package:dio/dio.dart';

import '../../data/shortplay/shortplay_danmaku.dart';
import '../../data/shortplay/shortplay_models.dart';

/// 短剧模块的数据契约。UI 与控制器只依赖这些接口，不依赖具体站源。
abstract interface class ShortplayApi {
  Future<List<ShortplaySeries>> fetchSeries({required CancelToken cancelToken});
  Future<List<ShortplayEpisode>> fetchEpisodes(
    String seriesId, {
    required CancelToken cancelToken,
  });
  Future<ShortplayMediaSource> resolve(
    ShortplayEpisode episode, {
    required CancelToken cancelToken,
  });
  void dispose();
}

abstract interface class ShortplayQualityApi {
  Future<ShortplayMediaSource> resolveQuality(
    ShortplayEpisode episode, {
    required String definition,
    required CancelToken cancelToken,
  });
}

abstract interface class ShortplayDanmakuApi {
  Future<ShortplayDanmakuPage> fetchDanmaku({
    required String episodeId,
    String? seriesId,
    required int durationMs,
    int startOffsetMs = 0,
    String? cursor,
    required CancelToken cancelToken,
  });
}

abstract interface class ShortplayCatalogApi {
  Future<ShortplayCatalogPage> fetchCatalog({
    required ShortplayCategory category,
    required ShortplayAudience audience,
    ShortplayCursor? cursor,
    required CancelToken cancelToken,
  });
  void dispose();
}

abstract interface class ShortplayDirectoryApi {
  Future<ShortplayEpisodeDirectory> fetchEpisodeDirectory(
    String seriesId, {
    required CancelToken cancelToken,
  });
}

abstract interface class ShortplaySearchApi {
  Future<ShortplaySearchPage> searchSeries(
    String keyword, {
    int offset = 0,
    required CancelToken cancelToken,
  });
  void dispose();
}

abstract interface class ShortplayShareApi {
  Future<ShortplayShareInfo> fetchShareInfo(
    String text, {
    required CancelToken cancelToken,
  });
  void dispose();
}

/// 聚合短剧数据源契约（一期不含分季、前台取流等未接入能力）。
abstract interface class ShortplaySource
    implements
        ShortplayApi,
        ShortplayCatalogApi,
        ShortplayDirectoryApi,
        ShortplaySearchApi,
        ShortplayQualityApi,
        ShortplayDanmakuApi,
        ShortplayShareApi {}

class ShortplayApiException implements Exception {
  const ShortplayApiException(this.message);
  final String message;
  @override
  String toString() => message;
}
