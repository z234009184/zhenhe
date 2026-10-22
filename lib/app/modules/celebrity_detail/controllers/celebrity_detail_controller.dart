import 'package:zhenhe/app/data/douban_movie_detail_entity.dart';
import 'package:zhenhe/app/routes/app_pages.dart';
import 'package:zhenhe/app/services/douban_celebrity_service.dart';
import 'package:zhenhe/app/services/douban_load_models.dart';
import 'package:get/get.dart';
import 'package:logger/logger.dart';

typedef CelebrityDetailLoader =
    Future<DoubanLoadResult<DoubanCelebrityDetailEntity>> Function(
      String celebrityId, {
      bool forceRefresh,
    });

class CelebrityDetailController extends GetxController {
  CelebrityDetailController({
    CelebrityDetailLoader? loader,
    String? celebrityIdOverride,
    this.autoLoad = true,
  }) : _loader = loader ?? DoubanCelebrityService().fetchCelebrityDetail,
       _celebrityIdOverride = celebrityIdOverride;

  final CelebrityDetailLoader _loader;
  final String? _celebrityIdOverride;
  final bool autoLoad;
  final Logger _logger = Logger();
  int _requestToken = 0;

  late String celebrityId;
  String initialName = '';
  String initialAvatar = '';

  final Rx<DoubanCelebrityDetailEntity?> celebrity =
      Rx<DoubanCelebrityDetailEntity?>(null);
  final Rx<DoubanSectionState<DoubanCelebrityDetailEntity>> state =
      const DoubanSectionState<DoubanCelebrityDetailEntity>().obs;
  final RxBool isLoading = true.obs;
  final RxString errorMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    final args = Get.arguments;
    if (_celebrityIdOverride != null) {
      celebrityId = _celebrityIdOverride;
    } else if (args is Map) {
      celebrityId = args['celebrityId']?.toString() ?? '';
      initialName = args['celebrityName']?.toString() ?? '';
      initialAvatar = args['celebrityAvatar']?.toString() ?? '';
    } else if (args is String) {
      celebrityId = args;
    } else {
      celebrityId = '';
    }

    if (celebrityId.isEmpty || celebrityId == '0') {
      const failure = DoubanFailure(DoubanFailureType.parse, '影人ID无效');
      state.value = const DoubanSectionState(
        phase: DoubanSectionPhase.error,
        failure: failure,
      );
      errorMessage.value = failure.userMessage;
      isLoading.value = false;
      return;
    }

    if (autoLoad) {
      loadCelebrityDetail();
    } else {
      isLoading.value = false;
    }
  }

  Future<void> loadCelebrityDetail({bool forceRefresh = false}) async {
    final requestToken = ++_requestToken;
    isLoading.value = true;
    errorMessage.value = '';
    state.value = state.value.toLoading();
    try {
      _logger.i('开始加载影人详情: $celebrityId');
      final result = await _loader(celebrityId, forceRefresh: forceRefresh);
      if (!_isCurrent(requestToken)) return;

      state.value = DoubanSectionState.fromResult(
        result,
        isEmpty: (detail) => detail.name?.trim().isEmpty ?? true,
      );
      final detail = result.data;
      if (detail != null) {
        celebrity.value = detail;
        _logger.i('影人详情加载成功: ${detail.name}');
      } else {
        errorMessage.value = result.failure?.userMessage ?? '获取影人信息失败，请稍后重试';
        _logger.w('影人详情加载失败: ${result.failure?.type}');
      }
    } catch (error) {
      if (!_isCurrent(requestToken)) return;
      final failure = DoubanFailure(
        DoubanFailureType.network,
        error.toString(),
      );
      state.value = DoubanSectionState(
        phase: DoubanSectionPhase.error,
        data: celebrity.value,
        failure: failure,
      );
      errorMessage.value = failure.userMessage;
      _logger.e('加载影人详情异常: $error');
    } finally {
      if (_isCurrent(requestToken)) {
        isLoading.value = false;
      }
    }
  }

  @override
  Future<void> refresh() {
    return loadCelebrityDetail(forceRefresh: true);
  }

  void navigateToCelebrityDetail(String id, String name, {String? avatar}) {
    if (id.isEmpty || id == '0' || id == celebrityId) return;
    Get.toNamed(
      Routes.CELEBRITY_DETAIL,
      arguments: {
        'celebrityId': id,
        'celebrityName': name,
        'celebrityAvatar': avatar,
      },
    );
  }

  bool _isCurrent(int requestToken) {
    return !isClosed && requestToken == _requestToken;
  }

  @override
  void onClose() {
    _requestToken++;
    super.onClose();
  }
}
