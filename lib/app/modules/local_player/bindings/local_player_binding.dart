import 'package:get/get.dart';

import '../../../common/video_player/player_controller.dart';
import '../controllers/local_player_controller.dart';

class LocalPlayerBinding extends Bindings {
  @override
  void dependencies() {
    // 播放器内核与影视详情共用，已被注册时直接复用，避免出现第二个播放表面。
    if (!Get.isRegistered<PlayerController>()) {
      Get.put(PlayerController());
    }
    Get.lazyPut<LocalPlayerController>(() => LocalPlayerController());
  }
}
