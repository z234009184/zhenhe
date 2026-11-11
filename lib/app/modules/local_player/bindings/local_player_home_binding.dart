import 'package:get/get.dart';

import '../controllers/local_player_home_controller.dart';

class LocalPlayerHomeBinding extends Bindings {
  @override
  void dependencies() {
    // 播放内核由播放页绑定按需创建，首页只负责最近播放列表。
    if (!Get.isRegistered<LocalPlayerHomeController>()) {
      Get.put(LocalPlayerHomeController());
    }
  }
}
