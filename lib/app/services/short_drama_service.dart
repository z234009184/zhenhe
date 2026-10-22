import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/data/short_drama_source_entity.dart';
import 'package:zhenhe/app/services/short_drama_repository.dart';
import 'package:get/get.dart';

/// 旧调用兼容 facade；新代码直接依赖 [ShortDramaRepository]。
class ShortDramaService {
  ShortDramaService({ShortDramaRepository? repository})
    : _repository =
          repository ??
          (Get.isRegistered<ShortDramaRepository>()
              ? Get.find<ShortDramaRepository>()
              : Get.put(ShortDramaRepository()));

  final ShortDramaRepository _repository;

  Future<List<ShortDramaSourceEntity>> fetchSources() =>
      _repository.refreshSourceConfigs();

  Future<List<MovieDetailEntity>> fetchFromSource(
    ShortDramaSourceEntity source,
    int page,
  ) async {
    final result = await _repository.fetchTheaterPage(page);
    return result.items;
  }

  Future<List<MovieDetailEntity>> fetchFromAllSources(
    Map<String, int> pageMap,
  ) async {
    final page = pageMap.values.isEmpty ? 1 : pageMap.values.first;
    final result = await _repository.fetchTheaterPage(page);
    return result.items;
  }

  Future<String> parsePlayUrl(String url, {String? parseUrl}) async {
    final source = _repository.activeSource;
    if (source == null) return url;
    final placeholder = MovieDetailEntity()
      ..vodId = 0
      ..vodName = '短剧'
      ..vodPlayUrl = '第1集\$$url'
      ..isShortDrama = true
      ..shortDramaSourceCode = source.code;
    return _repository.resolveEpisode(placeholder, 0);
  }

  Future<String> getFirstEpisodeUrl(MovieDetailEntity movie) =>
      _repository.resolveEpisode(movie, 0);

  Future<String> getEpisodeUrl(MovieDetailEntity movie, int episodeIndex) =>
      _repository.resolveEpisode(movie, episodeIndex);

  List<ShortDramaSourceEntity> get sources => _repository.sources;
}
