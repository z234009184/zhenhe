import 'package:get/get.dart';

import '../../../services/short_drama_follow_service.dart';
import '../../../services/short_drama_repository.dart';

import '../controllers/short_drama_episode_controller.dart';

class ShortDramaEpisodeBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<ShortDramaRepository>()) {
      Get.lazyPut<ShortDramaRepository>(ShortDramaRepository.new, fenix: true);
    }
    if (!Get.isRegistered<ShortDramaFollowService>()) {
      Get.lazyPut<ShortDramaFollowService>(
        ShortDramaFollowService.new,
        fenix: true,
      );
    }
    Get.lazyPut<ShortDramaEpisodeController>(
      () => ShortDramaEpisodeController(),
    );
  }
}
