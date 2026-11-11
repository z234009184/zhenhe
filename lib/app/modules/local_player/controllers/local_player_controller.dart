import 'dart:async';

import 'package:get/get.dart';

import '../../../common/video_player/player_controller.dart';
import '../../../data/movie_detail_entity.dart';
import '../../../../app_session.dart';
import '../../../utils/toast_util.dart';
import '../models/local_play_item.dart';
import 'local_player_home_controller.dart';

/// 播放器工具页控制器：把本机文件或链接包装成最小影视实体交给现有播放器。
class LocalPlayerController extends GetxController {
  LocalPlayerController({PlayerController? player})
    : player = player ?? Get.find<PlayerController>();

  final PlayerController player;

  final Rxn<LocalPlayRequest> request = Rxn<LocalPlayRequest>();
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  int _generation = 0;

  @override
  void onInit() {
    super.onInit();
    final arguments = LocalPlayRequest.fromArguments(Get.arguments);
    if (arguments == null) {
      errorMessage.value = '缺少播放地址';
      return;
    }
    unawaited(start(arguments));
  }

  /// 启动播放；切换来源时旧任务通过 generation 失效。
  Future<void> start(LocalPlayRequest value) async {
    final generation = ++_generation;
    request.value = value;
    errorMessage.value = '';
    isLoading.value = true;
    try {
      final entity = MovieDetailEntity()
        ..vodName = value.title
        ..sourceName = '本地播放'
        ..episodeList = [
          MovieEpisodeEntity()
            ..name = value.title
            ..url = value.target,
        ];
      player.setDataSource(movieEntity: entity);
      if (generation != _generation) return;
      await player.playChange(
        index: 0,
        position: Duration(milliseconds: value.positionMs),
      );
    } catch (error) {
      if (generation == _generation) {
        errorMessage.value = '无法播放该文件或链接';
        ToastUtil.show(errorMessage.value);
        logger.w('播放器工具启动播放失败: ${error.runtimeType}');
      }
    } finally {
      if (generation == _generation) isLoading.value = false;
    }
  }

  /// 离开播放页时记录进度，只写本机最近播放。
  void rememberProgress() {
    final value = request.value;
    if (value == null) return;
    if (!Get.isRegistered<LocalPlayerHomeController>()) return;
    final position = player.historyPosition;
    if (position <= Duration.zero) return;
    Get.find<LocalPlayerHomeController>().rememberPlayback(value, position);
  }

  @override
  void onClose() {
    _generation++;
    rememberProgress();
    super.onClose();
  }
}
