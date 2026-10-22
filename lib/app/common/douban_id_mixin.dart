import 'package:zhenhe/app/data/douban_movie_detail_entity.dart';
import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/services/douban_load_models.dart';
import 'package:zhenhe/app/services/douban_movie_service.dart';
import 'package:zhenhe/app/services/douban_photo_service.dart';
import 'package:zhenhe/app/services/douban_review_service.dart';
import 'package:zhenhe/app_session.dart';
import 'package:get/get.dart';

mixin DoubanIdMixin on GetxController {
  final DoubanReviewService _reviewService = DoubanReviewService();
  final DoubanMovieService _movieService = DoubanMovieService();
  final DoubanPhotoService _photoService = DoubanPhotoService();
  int _detailRequestToken = 0;

  final RxBool isLoadingDoubanId = false.obs;
  final RxString cachedDoubanId = ''.obs;
  final Rx<DoubanMovieDetailEntity?> doubanMovieDetail =
      Rx<DoubanMovieDetailEntity?>(null);
  final RxBool isLoadingDoubanMovie = false.obs;
  final RxBool isLoadingDoubanExtras = false.obs;

  final Rx<DoubanSectionState<DoubanMovieDetailEntity>> doubanDetailState =
      const DoubanSectionState<DoubanMovieDetailEntity>().obs;
  final Rx<DoubanSectionState<List<DoubanCelebritySimple>>> doubanCastState =
      const DoubanSectionState<List<DoubanCelebritySimple>>().obs;
  final Rx<DoubanSectionState<List<String>>> doubanPhotoState =
      const DoubanSectionState<List<String>>().obs;

  MovieDetailEntity get movieEntity;

  void updateMovieEntityDoubanId(String doubanId);

  Future<void> checkAndFetchDoubanId() async {
    final currentDoubanId = movieEntity.vodDoubanId?.toString() ?? '';
    if (currentDoubanId.isNotEmpty && currentDoubanId != '0') {
      cachedDoubanId.value = currentDoubanId;
      logger.i('豆瓣ID已存在: $currentDoubanId');
      return;
    }
    if (isLoadingDoubanId.value) return;

    final movieName = movieEntity.vodName;
    final vodId = movieEntity.vodId ?? 0;
    if (movieName == null || movieName.isEmpty || vodId == 0) {
      logger.w('影视信息不完整，无法搜索豆瓣ID');
      return;
    }

    try {
      isLoadingDoubanId.value = true;
      final doubanId = await _reviewService.searchDoubanId(
        vodId: vodId,
        movieName: movieName,
        year: movieEntity.vodYear,
        movieType: movieEntity.vodClass,
      );
      if (doubanId != null && doubanId.isNotEmpty && doubanId != '0') {
        cachedDoubanId.value = doubanId;
        updateMovieEntityDoubanId(doubanId);
      }
    } catch (error) {
      logger.e('搜索豆瓣ID失败: $error');
    } finally {
      isLoadingDoubanId.value = false;
    }
  }

  String? getEffectiveDoubanId() {
    if (cachedDoubanId.value.isNotEmpty && cachedDoubanId.value != '0') {
      return cachedDoubanId.value;
    }
    final entityDoubanId = movieEntity.vodDoubanId?.toString() ?? '';
    if (entityDoubanId.isNotEmpty && entityDoubanId != '0') {
      return entityDoubanId;
    }
    return null;
  }

  Future<void> loadDoubanMovieDetail() async {
    final doubanId = getEffectiveDoubanId();
    if (doubanId == null || isLoadingDoubanMovie.value) return;

    final requestToken = ++_detailRequestToken;
    isLoadingDoubanMovie.value = true;
    doubanDetailState.value = doubanDetailState.value.toLoading();
    try {
      final result = await _movieService.fetchMovieDetail(doubanId);
      if (!_isCurrent(requestToken)) return;

      doubanDetailState.value = DoubanSectionState.fromResult(
        result,
        isEmpty: (detail) => detail.title?.isEmpty ?? true,
      );
      final detail = result.data;
      if (detail == null) return;

      doubanMovieDetail.value = detail;
      _seedSupplementalStates(detail, result);
      await _loadMissingSupplementalContent(
        doubanId,
        requestToken: requestToken,
      );
    } finally {
      if (_isCurrent(requestToken)) {
        isLoadingDoubanMovie.value = false;
      }
    }
  }

  Future<void> _loadMissingSupplementalContent(
    String doubanId, {
    required int requestToken,
    bool forceCast = false,
    bool forcePhotos = false,
  }) async {
    final detail = doubanMovieDetail.value;
    final loadCast =
        forceCast || detail?.actors == null || detail!.actors!.length < 6;
    final loadPhotos =
        forcePhotos || detail?.photos == null || detail!.photos!.length < 4;
    if (!loadCast && !loadPhotos) return;

    isLoadingDoubanExtras.value = true;
    try {
      if (loadCast) {
        await _loadCast(
          doubanId,
          requestToken: requestToken,
          forceRefresh: forceCast,
        );
      }
      if (_isCurrent(requestToken) && loadPhotos) {
        await _loadPhotos(
          doubanId,
          requestToken: requestToken,
          forceRefresh: forcePhotos,
        );
      }
    } finally {
      if (_isCurrent(requestToken)) {
        isLoadingDoubanExtras.value = false;
      }
    }
  }

  Future<void> _loadCast(
    String doubanId, {
    required int requestToken,
    required bool forceRefresh,
  }) async {
    doubanCastState.value = doubanCastState.value.toLoading();
    final result = await _photoService.fetchCast(
      doubanId,
      forceRefresh: forceRefresh,
    );
    if (!_isCurrent(requestToken)) return;

    doubanCastState.value = DoubanSectionState.fromResult(
      result,
      isEmpty: (cast) => cast.isEmpty,
    );
    final cast = result.data;
    if (cast != null && cast.isNotEmpty && doubanMovieDetail.value != null) {
      doubanMovieDetail.value = _copyDetail(
        doubanMovieDetail.value!,
        actors: cast,
      );
      _movieService.saveMovieDetail(doubanId, doubanMovieDetail.value!);
    }
  }

  Future<void> _loadPhotos(
    String doubanId, {
    required int requestToken,
    required bool forceRefresh,
  }) async {
    doubanPhotoState.value = doubanPhotoState.value.toLoading();
    final result = await _photoService.fetchPhotos(
      doubanId,
      forceRefresh: forceRefresh,
    );
    if (!_isCurrent(requestToken)) return;

    doubanPhotoState.value = DoubanSectionState.fromResult(
      result,
      isEmpty: (photos) => photos.isEmpty,
    );
    final photos = result.data;
    if (photos != null &&
        photos.isNotEmpty &&
        doubanMovieDetail.value != null) {
      doubanMovieDetail.value = _copyDetail(
        doubanMovieDetail.value!,
        photos: photos,
      );
      _movieService.saveMovieDetail(doubanId, doubanMovieDetail.value!);
    }
  }

  Future<void> refreshDoubanCast() async {
    final doubanId = getEffectiveDoubanId();
    if (doubanId == null || isLoadingDoubanExtras.value) return;
    final requestToken = ++_detailRequestToken;
    isLoadingDoubanExtras.value = true;
    try {
      await _loadCast(doubanId, requestToken: requestToken, forceRefresh: true);
    } finally {
      if (_isCurrent(requestToken)) {
        isLoadingDoubanExtras.value = false;
      }
    }
  }

  Future<void> refreshDoubanPhotos() async {
    final doubanId = getEffectiveDoubanId();
    if (doubanId == null || isLoadingDoubanExtras.value) return;
    final requestToken = ++_detailRequestToken;
    isLoadingDoubanExtras.value = true;
    try {
      await _loadPhotos(
        doubanId,
        requestToken: requestToken,
        forceRefresh: true,
      );
    } finally {
      if (_isCurrent(requestToken)) {
        isLoadingDoubanExtras.value = false;
      }
    }
  }

  Future<void> refreshDoubanSupplementalContent({
    bool forceRefresh = true,
  }) async {
    final doubanId = getEffectiveDoubanId();
    if (doubanId == null || isLoadingDoubanExtras.value) return;
    final requestToken = ++_detailRequestToken;
    await _loadMissingSupplementalContent(
      doubanId,
      requestToken: requestToken,
      forceCast: forceRefresh,
      forcePhotos: forceRefresh,
    );
  }

  Future<void> refreshDoubanMovieDetail() async {
    final doubanId = getEffectiveDoubanId();
    if (doubanId == null || isLoadingDoubanMovie.value) return;

    final requestToken = ++_detailRequestToken;
    isLoadingDoubanMovie.value = true;
    doubanDetailState.value = doubanDetailState.value.toLoading();
    try {
      final result = await _movieService.fetchMovieDetail(
        doubanId,
        forceRefresh: true,
      );
      if (!_isCurrent(requestToken)) return;
      doubanDetailState.value = DoubanSectionState.fromResult(
        result,
        isEmpty: (detail) => detail.title?.isEmpty ?? true,
      );
      final detail = result.data;
      if (detail == null) return;
      doubanMovieDetail.value = detail;
      _seedSupplementalStates(detail, result);
      await _loadMissingSupplementalContent(
        doubanId,
        requestToken: requestToken,
      );
    } finally {
      if (_isCurrent(requestToken)) {
        isLoadingDoubanMovie.value = false;
      }
    }
  }

  void _seedSupplementalStates(
    DoubanMovieDetailEntity detail,
    DoubanLoadResult<DoubanMovieDetailEntity> source,
  ) {
    final actors = detail.actors ?? const <DoubanCelebritySimple>[];
    if (actors.isNotEmpty) {
      doubanCastState.value = DoubanSectionState(
        phase: DoubanSectionPhase.data,
        data: actors,
        failure: source.failure,
        fromCache: source.fromCache,
        isStale: source.isStale,
        updatedAt: source.updatedAt,
      );
    }
    final photos = detail.photos ?? const <String>[];
    if (photos.isNotEmpty) {
      doubanPhotoState.value = DoubanSectionState(
        phase: DoubanSectionPhase.data,
        data: photos,
        failure: source.failure,
        fromCache: source.fromCache,
        isStale: source.isStale,
        updatedAt: source.updatedAt,
      );
    }
  }

  DoubanMovieDetailEntity _copyDetail(
    DoubanMovieDetailEntity source, {
    List<DoubanCelebritySimple>? actors,
    List<String>? photos,
  }) {
    return DoubanMovieDetailEntity(
      id: source.id,
      title: source.title,
      originalTitle: source.originalTitle,
      year: source.year,
      rating: source.rating,
      ratingCount: source.ratingCount,
      genres: source.genres,
      duration: source.duration,
      countries: source.countries,
      languages: source.languages,
      releaseDate: source.releaseDate,
      summary: source.summary,
      poster: source.poster,
      directors: source.directors,
      writers: source.writers,
      actors: actors ?? source.actors,
      photos: photos ?? source.photos,
    );
  }

  bool _isCurrent(int requestToken) {
    return !isClosed && requestToken == _detailRequestToken;
  }

  void disposeDoubanLoading() {
    _detailRequestToken++;
  }
}
