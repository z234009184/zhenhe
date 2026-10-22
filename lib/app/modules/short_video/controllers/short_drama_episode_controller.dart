import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/data/short_drama_source_entity.dart';
import 'package:get/get.dart';

/// 短剧剧集控制器
/// 管理单个短剧的剧集列表
class ShortDramaEpisodeController extends GetxController {
  // 当前短剧
  late MovieDetailEntity drama;

  // 剧集列表
  final RxList<MovieEpisodeEntity> episodes = <MovieEpisodeEntity>[].obs;

  // 当前剧集索引
  final RxInt currentIndex = 0.obs;

  // 续播参数
  int startEpisodeIndex = 0;
  int startPosition = 0; // 秒

  @override
  void onInit() {
    super.onInit();

    // 从路由参数获取短剧数据
    final args = Get.arguments;
    if (args is ShortDramaPlaybackArgs) {
      drama = args.drama;
      episodes.value = drama.getEpisodeList();
      startEpisodeIndex = args.initialEpisodeIndex;
      startPosition = args.initialPosition;
    } else if (args is MovieDetailEntity) {
      // 直接传递 MovieDetailEntity（从短剧首页点击进入）
      drama = args;
      episodes.value = drama.getEpisodeList();
      startEpisodeIndex = 0;
      startPosition = 0;
    } else if (args is Map<String, dynamic> &&
        args['drama'] is MovieDetailEntity) {
      // 从历史记录点击进入，包含续播参数
      drama = args['drama'] as MovieDetailEntity;
      episodes.value = drama.getEpisodeList();
      startEpisodeIndex = args['startEpisodeIndex'] as int? ?? 0;
      startPosition = args['startPosition'] as int? ?? 0;

      // 确保索引在有效范围内
      if (startEpisodeIndex >= episodes.length) {
        startEpisodeIndex = 0;
      }
    } else {
      drama = MovieDetailEntity()..isShortDrama = true;
      episodes.clear();
    }

    // 设置初始索引
    currentIndex.value = episodes.isEmpty
        ? 0
        : startEpisodeIndex.clamp(0, episodes.length - 1);
  }

  /// 当剧集切换时调用
  void onPageChanged(int index) {
    currentIndex.value = index;
  }

  /// 获取当前剧集
  MovieEpisodeEntity? get currentEpisode {
    if (currentIndex.value < 0 || currentIndex.value >= episodes.length) {
      return null;
    }
    return episodes[currentIndex.value];
  }
}
