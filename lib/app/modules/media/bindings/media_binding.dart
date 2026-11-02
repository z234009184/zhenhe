import 'package:get/get.dart';

import '../../../../app_session.dart';
import '../../../services/vip_service.dart';
import '../../music_player/bindings/music_player_binding.dart';
import '../../reading/bindings/reading_binding.dart';
import '../controllers/media_home_controller.dart';

class MediaBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<MediaHomeController>()) {
      Get.lazyPut<MediaHomeController>(() => MediaHomeController());
    }
    // 两个子模块的 Binding 内部逐项检查注册状态，保留现有实例。
    if (Get.find<MediaHomeController>().showMusic) {
      MusicPlayerBinding().dependencies();
    }
    ReadingBinding().dependencies();
    if (!Get.isRegistered<_MediaDependencyObserver>()) {
      Get.put(_MediaDependencyObserver());
    }
  }
}

/// 入口可能在会员状态刷新后才开放；依赖注册在状态回调中完成。
class _MediaDependencyObserver extends GetxController {
  Worker? _worker;

  @override
  void onInit() {
    super.onInit();
    _worker = everAll(
      [
        app.isVipUser,
        if (Get.isRegistered<VipService>())
          Get.find<VipService>().publicAccessState,
      ],
      (_) {
        if (Get.find<MediaHomeController>().showMusic) {
          MusicPlayerBinding().dependencies();
        }
      },
    );
  }

  @override
  void onClose() {
    _worker?.dispose();
    super.onClose();
  }
}
